FROM nvidia/cuda:13.3.1-devel-ubuntu24.04 AS builder
ENV DEBIAN_FRONTEND=noninteractive

ARG CUDA_ARCH="120"
ARG LLAMA_CPP_TAG="b10615"

RUN apt-get update && apt-get install -y \
    git \
    cmake \
    build-essential \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /src
RUN git clone --branch ${LLAMA_CPP_TAG} --depth 1 https://github.com/ggml-org/llama.cpp.git

WORKDIR /src/llama.cpp
RUN mkdir build && cd build && \
    cmake .. \
        -DGGML_CUDA=ON -DCMAKE_CUDA_ARCHITECTURES=${CUDA_ARCH} \
        -DCMAKE_EXE_LINKER_FLAGS=-Wl,--allow-shlib-undefined && \
    cmake --build . --config Release -j $(nproc)

FROM nvidia/cuda:13.3.1-runtime-ubuntu24.04
ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y \
    curl \
    bash \
    libgomp1 \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

COPY --from=builder /src/llama.cpp/build/bin/llama-server /usr/local/bin/llama-server
COPY --from=builder /src/llama.cpp/build/bin/*.so /usr/local/lib/

RUN ldconfig

ENTRYPOINT ["llama-server"]
