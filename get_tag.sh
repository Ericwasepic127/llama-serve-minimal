#!/bin/sh
sudo apt update && sudo apt install jq curl -y
echo $(curl -fsSL "https://api.github.com/repos/ggml-org/llama.cpp/releases/latest" | jq -r .tag_name)
