#!/usr/bin/env bash
# 仅在临时 Linux CPU 托管机运行；不依赖外部推理 API。
set -euo pipefail
dir="$RUNNER_TEMP/inference"
mkdir -p "$dir"
fetch() {
  curl --fail --silent --show-error --location --retry 2 --max-time 240 "$1" -o "$dir/$2"
  echo "$3  $dir/$2" | sha256sum -c -
}
fetch https://github.com/ggml-org/llama.cpp/releases/download/b13171/llama-b13171-bin-ubuntu-x64.tar.gz \
  llama.tar.gz 9dfd06783e12d2d03db426fa77497f380acea847b8b3ce1c24b9d6b11b401e9b
tar -xzf "$dir/llama.tar.gz" -C "$dir" --strip-components=1
fetch https://huggingface.co/Qwen/Qwen2.5-Coder-1.5B-Instruct-GGUF/resolve/f86cb2c1fa58255f8052cc32aeede1b7482d4361/qwen2.5-coder-1.5b-instruct-q4_k_m.gguf \
  model.gguf cc324af070c2ecbfd324a30884d2f951a7ff756aba85cb811a6ec436933bb046
export LD_LIBRARY_PATH="$dir"
python3 -B ci/generate.py "$dir" "$@"
