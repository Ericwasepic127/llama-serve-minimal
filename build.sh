#!/bin/sh
set -e

VERSION="$1"

case "$(uname -m)" in
    (arm64|aarch64) ARCH=arm ;;
    (amd64|x86_64)  ARCH=x86  ;;
    (*) echo "Arch not supported"; exit 2
esac

NAME="llama-server-$ARCH"
if [ -n "$LLAMA_BUILD_OUT" ]; then
    NAME="$LLAMA_BUILD_OUT"
fi

sudo apt update && sudo apt install -y git gh libarchive-tools upx-ucl

command -v docker >/dev/null 2>&1 || sudo apt install -y containerd.io || true

if [ -z "$VERSION" ]; then
    git clone --depth 1 --single-branch https://github.com/ggml-org/llama.cpp llama
else
    mkdir -p llama
    gh release download "$VERSION" -R ggml-org/llama.cpp --archive=zip -O - | bsdtar -xf - --strip-components=1 -C llama
fi
sudo docker run --rm -v "$PWD/llama:/src" -w /src alpine:latest sh -c '
  set -e
  apk add --no-cache build-base cmake linux-headers

  C_FLAGS="-Os -ffunction-sections -fdata-sections -fvisibility=hidden -fno-unwind-tables -fno-asynchronous-unwind-tables -fmerge-all-constants -fno-ident -fno-stack-protector"
  CXX_FLAGS="$C_FLAGS -fvisibility-inlines-hidden"
  LD_FLAGS="-static -static-libgcc -static-libstdc++ -Wl,--gc-sections -Wl,--as-needed -Wl,-s -Wl,--build-id=none -Wl,--hash-style=gnu -Wl,-z,norelro"

  cmake -B build \
    -DCMAKE_BUILD_TYPE=MinSizeRel \
    -DBUILD_SHARED_LIBS=OFF \
    -DGGML_STATIC=ON \
    -DGGML_NATIVE=OFF \
    -DGGML_LTO=ON \
    -DGGML_CPU_ALL_VARIANTS=OFF \
    -DGGML_OPENMP=OFF \
    -DGGML_CCACHE=OFF \
    -DGGML_RPC=OFF \
    -DGGML_LLAMAFILE=OFF \
    -DGGML_BLAS=OFF \
    -DGGML_CUDA=OFF \
    -DGGML_VULKAN=OFF \
    -DGGML_OPENCL=OFF \
    -DGGML_SYCL=OFF \
    -DGGML_HIP=OFF \
    -DGGML_WEBGPU=OFF \
    -DGGML_OPENVINO=OFF \
    -DLLAMA_BUILD_SERVER=ON \
    -DLLAMA_BUILD_APP=OFF \
    -DLLAMA_BUILD_TOOLS=ON \
    -DLLAMA_BUILD_EXAMPLES=OFF \
    -DLLAMA_BUILD_TESTS=OFF \
    -DLLAMA_BUILD_UI=OFF \
    -DLLAMA_USE_PREBUILT_UI=OFF \
    -DLLAMA_OPENSSL=OFF \
    -DLLAMA_LLGUIDANCE=OFF \
    -DLLAMA_CURL=OFF \
    -DLLAMA_USE_SYSTEM_GGML=OFF \
    -DLLAMA_BUILD_BORINGSSL=OFF \
    -DCMAKE_C_FLAGS="$C_FLAGS" \
    -DCMAKE_CXX_FLAGS="$CXX_FLAGS" \
    -DCMAKE_EXE_LINKER_FLAGS="$LD_FLAGS" \
    -DGGML_AVX=ON \
    -DGGML_F16C=ON \
    -DGGML_AVX2=OFF \
    -DGGML_AVX512=OFF \
    -DGGML_FMA=OFF \
    -DGGML_BMI2=OFF \
    -DLLAMA_BUILD_WEBUI=OFF

  rm -rf ui/apps/chat/dist
  cmake --build build -j"$(nproc)" --target llama-server

  strip --strip-all \
    -R .comment \
    -R .note \
    -R .note.ABI-tag \
    -R .note.gnu.build-id \
    -R .gnu.version \
    build/bin/llama-server
'

cp llama/build/bin/llama-server "./$NAME"
sudo rm -rf llama/

upx --best --ultra-brute "$NAME"

chmod 755 "$NAME"
(file "$NAME"; ldd "$NAME"; ls -lh "$NAME") || true
