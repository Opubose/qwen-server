#!/usr/bin/env bash
set -e

REPO_ID="orcarouter/Qwen3.8-27B-Uncensored"
MODELS_DIR="/models"
SOURCE_DIR="$MODELS_DIR/Qwen3.8-27B-Uncensored-Source"

mkdir -p "$MODELS_DIR"

echo "=== [1/7] Checking / Downloading Model ($REPO_ID) ==="
if [ ! -d "$SOURCE_DIR" ] || [ -z "$(ls -A "$SOURCE_DIR" 2>/dev/null)" ]; then
    mkdir -p "$SOURCE_DIR"

    if [ -z "$HF_TOKEN" ]; then
        echo "[WARNING] HF_TOKEN env var is not set."
        echo "If this repository is gated, the download will fail."
    else
        echo "Using provided HF token for authorization..."
    fi

    echo "Downloading model weights from Hugging Face ($REPO_ID)..."
    export HF_XET_HIGH_PERFORMANCE=1

    TOKEN_ARG=()
    if [ -n "$HF_TOKEN" ]; then
        TOKEN_ARG=(--token "$HF_TOKEN")
    fi

    hf download "$REPO_ID" \
        "${TOKEN_ARG[@]}" \
        --local-dir "$SOURCE_DIR"

    echo "Download complete."
else
    echo "Source weights already exist in $SOURCE_DIR, skipping download."
fi

echo "=== [2/7] Converting mmproj to Q8_0 ==="
if [ ! -f "$MODELS_DIR/mmproj-Qwen3.8-27B-Q8_0.gguf" ]; then
    python /app/convert_hf_to_gguf.py "$SOURCE_DIR" \
        --mmproj \
        --outtype q8_0 \
        --outfile "$MODELS_DIR/mmproj-Qwen3.8-27B-Q8_0.gguf"
else
    echo "mmproj GGUF already exists, skipping."
fi

echo "=== [3/7] Converting Base Model to Intermediate BF16 GGUF ==="
if [ ! -f "$MODELS_DIR/Qwen3.8-27B-Uncensored-BF16.gguf" ]; then
    python /app/convert_hf_to_gguf.py "$SOURCE_DIR" \
        --outtype bf16 \
        --outfile "$MODELS_DIR/Qwen3.8-27B-Uncensored-BF16.gguf"
else
    echo "Intermediate BF16 exists, skipping conversion."
fi

echo "=== [4/7] Downloading Calibration Dataset ==="
if [ ! -f "$MODELS_DIR/calibration_data.txt" ]; then
    curl -L -o "$MODELS_DIR/calibration_data.txt" \
        https://huggingface.co/datasets/froggeric/imatrix/resolve/main/groups_merged.txt
else
    echo "Calibration data already exists, skipping."
fi

echo "=== [5/7] Computing Importance Matrix (imatrix) ==="
if [ ! -f "$MODELS_DIR/imatrix.dat" ]; then
    llama-imatrix \
        -m "$MODELS_DIR/Qwen3.8-27B-Uncensored-BF16.gguf" \
        -f "$MODELS_DIR/calibration_data.txt" \
        -o "$MODELS_DIR/imatrix.dat" \
        --chunks 128 \
        -ngl 14 \
        -t 16
else
    echo "imatrix.dat already exists, skipping."
fi

echo "=== [6/7] Quantizing Q3_K_L ==="
if [ ! -f "$MODELS_DIR/Qwen3.8-27B-Q3_K_L.gguf" ]; then
    llama-quantize \
        --imatrix "$MODELS_DIR/imatrix.dat" \
        --token-embedding-type Q8_0 \
        --output-tensor-type Q8_0 \
        "$MODELS_DIR/Qwen3.8-27B-Uncensored-BF16.gguf" \
        "$MODELS_DIR/Qwen3.8-27B-Q3_K_L.gguf" \
        Q3_K_L
else
    echo "Q3_K_L already exists, skipping."
fi

echo "=== [7/7] Quantizing UD-IQ3_XXS (with MTP block override) ==="
if [ ! -f "$MODELS_DIR/Qwen3.8-27B-UD-IQ3_XXS.gguf" ]; then
    llama-quantize \
        --imatrix "$MODELS_DIR/imatrix.dat" \
        --token-embedding-type Q8_0 \
        --output-tensor-type Q8_0 \
        --tensor-type 'blk\.64\..*=q4_K' \
        "$MODELS_DIR/Qwen3.8-27B-Uncensored-BF16.gguf" \
        "$MODELS_DIR/Qwen3.8-27B-UD-IQ3_XXS.gguf" \
        IQ3_XXS
else
    echo "UD-IQ3_XXS already exists, skipping."
fi

echo "=== Quantization Complete! ==="
