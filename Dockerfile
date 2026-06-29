FROM ubuntu:22.04

ENV DEBIAN_FRONTEND=noninteractive

# Core build tools + runtime libs (libgl1/libglib2.0-0 are for opencv,
# pulled in transitively by symbolicai)
RUN apt-get update -y && \
    apt-get install -y \
    curl \
    git \
    bash \
    nano \
    wget \
    unzip \
    cmake \
    make \
    build-essential \
    clang \
    clang-format \
    gdb \
    valgrind \
    libgl1 \
    libglib2.0-0 \
    linux-tools-generic \
    cpuid \
    libtbb-dev \
    libomp-dev \
    htop \
    python3 \
    python3-pip && \
    apt-get autoremove -y && \
    apt-get clean -y && \
    rm -rf /var/lib/apt/lists/*

# Plotting/benchmark deps
RUN pip3 install matplotlib pandas numpy

# Native llama.cpp build (used for standalone benchmarks, NOT by symserver).
# Note: current llama.cpp uses GGML_* flag names, not the old LLAMA_* ones.
RUN git clone https://github.com/ggerganov/llama.cpp /opt/llama.cpp && \
    cd /opt/llama.cpp && \
    cmake -B build \
        -DGGML_OPENMP=ON \
        -DGGML_AVX2=ON \
        -DGGML_AVX512=OFF \
        -DGGML_NATIVE=ON \
    && cmake --build build --config Release -j$(nproc)

# FastFlow (header only)
RUN git clone https://github.com/fastflow/fastflow /opt/fastflow

WORKDIR /workdir

RUN pip3 install -U "huggingface_hub"

# ninja is required by llama-cpp-python's scikit-build-core backend
RUN pip3 install ninja

# Build llama-cpp-python from source WITH AVX2/OpenMP (this is the binary
# symserver actually uses). The [server] extra adds uvicorn/fastapi without
# rebuilding the already-compiled wheel.
RUN CMAKE_ARGS="-DGGML_AVX2=ON -DGGML_OPENMP=ON" \
    pip3 install "llama-cpp-python[server]" --no-cache-dir

# SymbolicAI. Install headless OpenCV FIRST so the [llama_cpp] extra's
# transitive opencv-python (which needs libGL/GUI libs) is already satisfied
# and never pulled in.
RUN pip3 install opencv-python-headless
RUN pip3 install "symbolicai[llama_cpp]"

# Belt-and-suspenders: if symbolicai still pulled full opencv, force headless.
RUN pip3 uninstall -y opencv-python opencv-contrib-python 2>/dev/null || true && \
    pip3 install --force-reinstall opencv-python-headless