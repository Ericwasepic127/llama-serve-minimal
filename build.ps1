param(
    [string]$Version = ""
)

$ErrorActionPreference = 'Stop'

$NAME = 'llama-server-win.exe'

winget install --id Git.Git -e --source winget --accept-package-agreements --accept-source-agreements --silent
winget install --id Kitware.CMake -e --source winget --accept-package-agreements --accept-source-agreements --silent
winget install --id LLVM.LLVM -e --source winget --accept-package-agreements --accept-source-agreements --silent

$env:Path = [System.Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [System.Environment]::GetEnvironmentVariable('Path','User')

if ([string]::IsNullOrWhiteSpace($Version)) {
    git clone --depth 1 --single-branch https://github.com/ggml-org/llama.cpp llama
} else {
    $zip = Join-Path $PWD "llama.zip"
    Invoke-WebRequest -Uri "https://api.github.com/repos/ggml-org/llama.cpp/zipball/$Version" -OutFile $zip
    Expand-Archive -Path $zip -DestinationPath "llama-tmp" -Force
    $inner = Get-ChildItem "llama-tmp" -Directory | Select-Object -First 1
    Move-Item $inner.FullName "llama"
    Remove-Item $zip -Force
    Remove-Item "llama-tmp" -Recurse -Force
}

Set-Location llama

cmake -B build -A x64 `
  -DCMAKE_BUILD_TYPE=MinSizeRel `
  -DBUILD_SHARED_LIBS=OFF `
  -DGGML_NATIVE=OFF `
  -DGGML_LTO=ON `
  -DLLAMA_BUILD_SERVER=ON `
  -DLLAMA_BUILD_APP=OFF `
  -DLLAMA_BUILD_TOOLS=ON `
  -DLLAMA_BUILD_EXAMPLES=OFF `
  -DLLAMA_BUILD_TESTS=OFF `
  -DLLAMA_BUILD_UI=OFF `
  -DLLAMA_USE_PREBUILT_UI=OFF `
  -DLLAMA_OPENSSL=OFF `
  -DLLAMA_LLGUIDANCE=OFF `
  -DGGML_STATIC=ON `
  -DGGML_OPENMP=OFF `
  -DLLAMA_CURL=OFF `
  -DGGML_BACKEND_DL=OFF `
  -DGGML_CCACHE=OFF `
  -DGGML_RPC=OFF `
  -DGGML_LLAMAFILE=OFF `
  -DGGML_BLAS=OFF `
  -DGGML_CUDA=OFF `
  -DGGML_VULKAN=OFF `
  -DGGML_OPENCL=OFF `
  -DGGML_SYCL=OFF `
  -DGGML_HIP=OFF `
  -DGGML_WEBGPU=OFF `
  -DGGML_OPENVINO=OFF `
  -DLLAMA_USE_SYSTEM_GGML=OFF `
  -DLLAMA_BUILD_BORINGSSL=OFF

cmake --build build --config MinSizeRel --target llama-server -j $env:NUMBER_OF_PROCESSORS

$exe = Get-ChildItem -Path build -Recurse -Filter 'llama-server.exe' | Select-Object -First 1
if (-not $exe) { throw 'llama-server.exe not found' }

Copy-Item $exe.FullName "..\$NAME" -Force
Set-Location ..

$NAME | ForEach-Object { Get-Item $_ | Select-Object Name, Length }
