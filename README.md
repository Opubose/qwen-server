# Qwen 3.8 Server

Run a GPU-accelerated Qwen 3.8 GGUF model with llama.cpp, Open WebUI, and SearXNG using Docker Compose.

## Requirements

- NVIDIA GPU with a supported CUDA compute capability
- Docker with NVIDIA Container Toolkit (or Podman with NVIDIA GPU support)
- Hugging Face CLI for model downloads: `pipx install huggingface-hub`

## Setup

1. Copy the template: `cp .env.example .env`.
2. Set `MODELS_PATH` to an absolute host directory and set `NVIDIA_COMPUTE_CAP` for the GPU. Run `nvidia-smi --query-gpu=compute_cap --format=csv,noheader` to find it.
3. Generate and set a unique `SEARXNG_SECRET`, for example: `openssl rand -hex 32`.
4. Set `HF_TOKEN` if the model repository requires authentication.
5. Download the configured model files: `./get_models.sh`.

The `.env` file is ignored by Git and must not be committed.

## Run

Start one model profile together with Open WebUI and SearXNG:

```bash
docker compose --profile q3-xxs up --build -d
```

Use the larger Q3_K_L quantization instead:

```bash
docker compose --profile q3-l up --build -d
```

Open WebUI is available at `http://localhost:4400` by default. Change the exposed ports in `.env` if needed. Stop the stack with `docker compose down`.

## Notes

- The Q3 profiles are alternatives. Do not enable both at once because both expose the same LLM port and network alias.
- `MODELS_TO_DOWNLOAD` and the `*_FILE` values can be changed together to use a different compatible GGUF model set.
- Model files remain in `MODELS_PATH`; they are never stored in the repository.
