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

sudo apt update && sudo apt install -y git gh libarchive-tools xz-utils
UPX_ARCH=$(uname -m | sed "s/x86_64/amd64/;s/aarch64/arm64/")
curl -fsSL "https://github.com/upx/upx/releases/download/v4.2.4/upx-4.2.4-${UPX_ARCH}_linux.tar.xz" | sudo tar -xJ --strip-components=1 -C /usr/local/bin --wildcards "*/upx"

command -v docker >/dev/null 2>&1 || sudo apt install -y containerd.io || true

if [ -z "$VERSION" ]; then
    git clone --depth 1 --single-branch https://github.com/ggml-org/llama.cpp llama
else
    mkdir -p llama
    gh release download "$VERSION" -R ggml-org/llama.cpp --archive=zip -O - | bsdtar -xf - --strip-components=1 -C llama
fi
sudo docker run --rm -v "$PWD/llama:/src" -w /src alpine:latest sh -c '
  set -e
  apk add --no-cache build-base cmake linux-headers clang lld llvm

  ARCH_FLAGS=""; [ "$(uname -m)" = "x86_64" ] && ARCH_FLAGS="-mavx -mf16c -mno-avx2 -mno-fma -mno-bmi2"
  C_FLAGS="-Oz $ARCH_FLAGS -flto -mllvm -enable-machine-outliner -fno-plt -fno-semantic-interposition -fomit-frame-pointer -falign-functions=1 -falign-loops=1 -ffunction-sections -fdata-sections -fvisibility=hidden -fno-unwind-tables -fno-asynchronous-unwind-tables -fmerge-all-constants -fno-ident -fno-stack-protector"
  CXX_FLAGS="$C_FLAGS -fvisibility-inlines-hidden -DJSON_NOEXCEPTION -DCPPHTTPLIB_NO_EXCEPTIONS"
  LD_FLAGS="-fuse-ld=lld -flto -Wl,--lto-O3 -Wl,--lto-partitions=1 -Wl,-O2 -static -Wl,--icf=all -static-libgcc -static-libstdc++ -Wl,--gc-sections -Wl,--as-needed -Wl,--build-id=none -Wl,--hash-style=gnu -Wl,-z,norelro"

  if [ -f tools/server/public/index.html.gz.hpp ]; then printf "unsigned char index_html_gz[] = {0x1f,0x8b,0x08,0x00,0x00,0x00,0x00,0x00,0x00,0x03,0x03,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00};\nunsigned int index_html_gz_len = 20;\n" > tools/server/public/index.html.gz.hpp; fi
  if [ -d src/models ]; then find src/models -type f -name "*.cpp" ! -name "llama.cpp" ! -name "qwen*.cpp" ! -name "gemma*.cpp" ! -name "phi*.cpp" -exec sed -i -E "/^llm_build_[a-zA-Z0-9_]+::llm_build_[a-zA-Z0-9_]+/,/^\}/ { /^llm_build_/ { :loop; /\{/! { N; b loop; }; s/\{.*/{ __builtin_trap(); }/; b; }; d; }" {} \;; fi
  find common tools/server -type f -name "*.cpp" -exec sed -i -E "s/svr\.Post\(\"\/v1\/messages\"/if(0) svr.Post(\"\/v1\/messages\"/g" {} \;
  find common tools/server -type f -name "*.cpp" -exec sed -i -E "/^common_json server_chat_convert_(anthropic_to_oai|responses_to_chatcmpl)\(/,/^\}/ { /^common_json server_chat_convert_/ { :loop; /\{/! { N; b loop; }; s/\{.*/{ return {}; }/; b; }; d; }" {} \;
  if [ -f common/log.h ]; then sed -i -E "s/^#define LOG_INF\([^)]*\).*/#define LOG_INF(...) ((void)0)/; s/^#define LOG_DBG\([^)]*\).*/#define LOG_DBG(...) ((void)0)/" common/log.h; fi
  cmake -B build \
    -DCMAKE_C_COMPILER=clang \
    -DCMAKE_CXX_COMPILER=clang++ \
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
    -DLLAMA_BUILD_UI=OFF

  rm -rf ui/apps/chat/dist
  cmake --build build -j"$(nproc)" --target llama-server

  llvm-nm -C --print-size --size-sort --radix=d build/bin/llama-server | tail -n 30
  llvm-strip --strip-all \
    -R .comment \
    -R .note \
    -R .note.ABI-tag \
    -R .note.gnu.build-id \
    -R .gnu.version \
    build/bin/llama-server
'

cp llama/build/bin/llama-server "./$NAME"
sudo rm -rf llama/

upx --ultra-brute "$NAME" && upx -t "$NAME"

chmod 755 "$NAME"
(file "$NAME"; ldd "$NAME"; ls -lh "$NAME") || true
