#!/usr/bin/env bash
set -euo pipefail

if [ -f .env ]; then
    source .env
else
    echo "Error: .env not found. Please create one from .env.example."
    exit 1
fi

for variable in MODELS_PATH REPO_ID MODELS_TO_DOWNLOAD; do
    if [ -z "${!variable:-}" ]; then
        echo "Error: $variable must be set in .env."
        exit 1
    fi
done

if ! command -v hf >/dev/null 2>&1; then
    echo "Error: Hugging Face CLI ('hf') is not installed."
    exit 1
fi

mkdir -p "$MODELS_PATH"

if [ -z "${HF_TOKEN:-}" ]; then
    echo "HF_TOKEN is not set."
else
    echo "Using provided HF token for authorization..."
fi

export HF_XET_HIGH_PERFORMANCE=1
TOKEN_ARG=()
if [ -n "${HF_TOKEN:-}" ]; then
    TOKEN_ARG=(--token "$HF_TOKEN")
fi

download_if_missing() {
    local filename="$1"
    if [ -f "$MODELS_PATH/$filename" ]; then
        echo "$filename already exists, skipping."
    else
        echo "Downloading $filename from $REPO_ID..."
        hf download "$REPO_ID" "$filename" \
            "${TOKEN_ARG[@]}" \
            --local-dir "$MODELS_PATH"
    fi
}

IFS=' ' read -r -a model_array <<< "$MODELS_TO_DOWNLOAD"

echo "=== Starting Downloads ==="
for file in "${model_array[@]}"; do
    download_if_missing "$file"
done

echo "=== Downloads complete ==="
