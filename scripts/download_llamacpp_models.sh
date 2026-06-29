#!/bin/bash

local_dir="/workdir/models"

#hf download hugging-quants/Llama-3.2-1B-Instruct-Q4_K_M-GGUF --local-dir "$local_dir"

#hf download bartowski/Qwen2.5-3B-Instruct-GGUF Qwen2.5-3B-Instruct-Q4_K_M.gguf --local-dir "$local_dir"

hf download bartowski/Qwen2.5-7B-Instruct-GGUF Qwen2.5-7B-Instruct-Q4_K_M.gguf --local-dir /workdir/models