#!/bin/sh
set -e

VERSION="$1"

case "$(uname -m)" in
    (arm64|aarch64) ARCH=arm ;;
    (amd64|x86_64)  ARCH=x86  ;;
    (*) echo "Arch not supported"; exit 2
esac

NAME="llama-server-$ARCH"

sudo apt update && sudo apt install -y build-essential cmake git

rm -rf ./llama/ || true
if [ -z "$VERSION" ]; then
    git clone --depth 1 --single-branch https://github.com/ggml-org/llama.cpp llama
else
    mkdir llama
    curl --progress-bar -fSL --compressed "https://api.github.com/repos/ggml-org/llama.cpp/zipball/$VERSION" | python3 -c "import sys, zipfile, io; zipfile.ZipFile(io.BytesIO(sys.stdin.buffer.read())).extractall('./llama/')"
fi

cat llama/CMakeLists.txt
cd llama

if [ "$ARCH" = "arm" ]; then
    CMD='cmake -B build -DCMAKE_BUILD_TYPE=MinSizeRel -DBUILD_SHARED_LIBS=OFF -DGGML_NATIVE=OFF -DGGML_LTO=ON -DLLAMA_BUILD_SERVER=ON -DLLAMA_BUILD_APP=OFF -DLLAMA_BUILD_TOOLS=ON -DLLAMA_BUILD_EXAMPLES=OFF -DLLAMA_BUILD_TESTS=OFF -DLLAMA_BUILD_UI=OFF -DLLAMA_USE_PREBUILT_UI=OFF -DLLAMA_OPENSSL=OFF -DLLAMA_LLGUIDANCE=OFF -DGGML_STATIC=ON -DGGML_OPENMP=OFF -DLLAMA_CURL=OFF  -DGGML_CPU_ALL_VARIANTS=OFF -DGGML_BACKEND_DL=OFF -DGGML_CCACHE=OFF -DGGML_RPC=OFF -DGGML_LLAMAFILE=OFF -DGGML_BLAS=OFF -DGGML_CUDA=OFF -DGGML_VULKAN=OFF -DGGML_OPENCL=OFF -DGGML_SYCL=OFF -DGGML_HIP=OFF -DGGML_WEBGPU=OFF -DGGML_OPENVINO=OFF -DLLAMA_USE_SYSTEM_GGML=OFF -DLLAMA_BUILD_BORINGSSL=OFF -DCMAKE_C_FLAGS="-ffunction-sections -fdata-sections -fvisibility=hidden" -DCMAKE_CXX_FLAGS="-ffunction-sections -fdata-sections -fvisibility=hidden -fvisibility-inlines-hidden" -DCMAKE_EXE_LINKER_FLAGS="-static-libgcc -static-libstdc++ -Wl,--gc-sections -Wl,--as-needed -s"'
else
    if [ "$ARCH" = "x86" ]; then
        CMD='cmake -B build -DCMAKE_BUILD_TYPE=MinSizeRel -DBUILD_SHARED_LIBS=OFF -DGGML_NATIVE=OFF -DGGML_LTO=ON -DLLAMA_BUILD_SERVER=ON -DLLAMA_BUILD_APP=OFF -DLLAMA_BUILD_TOOLS=ON -DLLAMA_BUILD_EXAMPLES=OFF -DLLAMA_BUILD_TESTS=OFF -DLLAMA_BUILD_UI=OFF -DLLAMA_USE_PREBUILT_UI=OFF -DLLAMA_OPENSSL=OFF -DLLAMA_LLGUIDANCE=OFF -DGGML_STATIC=ON -DGGML_OPENMP=OFF -DLLAMA_CURL=OFF -DGGML_BACKEND_DL=OFF -DGGML_CCACHE=OFF -DGGML_RPC=OFF -DGGML_LLAMAFILE=OFF -DGGML_BLAS=OFF -DGGML_CUDA=OFF -DGGML_VULKAN=OFF -DGGML_OPENCL=OFF -DGGML_SYCL=OFF -DGGML_HIP=OFF -DGGML_WEBGPU=OFF -DGGML_OPENVINO=OFF -DLLAMA_USE_SYSTEM_GGML=OFF -DLLAMA_BUILD_BORINGSSL=OFF -DCMAKE_C_FLAGS="-ffunction-sections -fdata-sections -fvisibility=hidden" -DCMAKE_CXX_FLAGS="-ffunction-sections -fdata-sections -fvisibility=hidden -fvisibility-inlines-hidden" -DCMAKE_EXE_LINKER_FLAGS="-static-libgcc -static-libstdc++ -Wl,--gc-sections -Wl,--as-needed -s"'
    fi
fi

eval "$CMD"
rm -rf ui/apps/chat/dist

cmake --build build -j$(nproc) --target llama-server
strip --strip-all build/bin/llama-server
cp build/bin/llama-server "../$NAME"

cd ..
rm -rf llama/
chmod 755 $NAME
(ldd $NAME; ls -lh $NAME) || true
