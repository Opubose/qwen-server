FROM nvidia/cuda:13.3.1-devel-ubuntu24.04 AS builder
ENV DEBIAN_FRONTEND=noninteractive

ARG CUDA_ARCH="120"

RUN apt update && apt install -y \
    git \
    cmake \
    build-essential \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /src
RUN git clone https://github.com/ggml-org/llama.cpp.git

WORKDIR /src/llama.cpp
RUN mkdir build && cd build && \
    cmake .. \
        -DGGML_CUDA=ON -DCMAKE_CUDA_ARCHITECTURES=${CUDA_ARCH} \
        -DCMAKE_EXE_LINKER_FLAGS=-Wl,--allow-shlib-undefined && \
    cmake --build . --config Release -j $(nproc)

FROM nvidia/cuda:13.3.1-runtime-ubuntu24.04
ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y \
    python3 \
    python3-pip \
    python3-venv \
    curl \
    bash \
    && rm -rf /var/lib/apt/lists/*

RUN python3 -m venv /opt/venv
ENV PATH="/opt/venv/bin:$PATH"
RUN pip install --no-cache-dir \
    huggingface-hub \
    gguf \
    torch \
    transformers \
    sentencepiece \
    accelerate

WORKDIR /app

COPY --from=builder /src/llama.cpp /app/llama.cpp

RUN ln -s /app/llama.cpp/convert_hf_to_gguf.py /app/convert_hf_to_gguf.py

COPY --from=builder /src/llama.cpp/build/bin/llama-quantize /usr/local/bin/llama-quantize
COPY --from=builder /src/llama.cpp/build/bin/llama-imatrix /usr/local/bin/llama-imatrix
COPY --from=builder /src/llama.cpp/build/bin/llama-server /usr/local/bin/llama-server
COPY --from=builder /src/llama.cpp/build/bin/*.so /usr/local/lib/
RUN ldconfig

ENTRYPOINT ["llama-server"]
