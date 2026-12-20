#!/bin/sh
echo $(curl -fsSL "https://api.github.com/repos/ggml-org/llama.cpp/releases/latest" | jq -r .tag_name)
