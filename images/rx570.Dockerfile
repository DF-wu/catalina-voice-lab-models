FROM python@sha256:7032841967d07aa3353905945dc186901c89b6b319c61425f4439f677a4a8a34

RUN apt-get update && apt-get install -y --no-install-recommends \
    ffmpeg libsndfile1 libvulkan1 mesa-vulkan-drivers \
    && rm -rf /var/lib/apt/lists/*
RUN python -m pip install --no-cache-dir --index-url https://download.pytorch.org/whl/cpu \
    torch==2.7.1+cpu torchaudio==2.7.1+cpu
RUN python -m pip install --no-cache-dir numpy==1.26.4 scipy==1.15.3 soundfile==0.13.1 \
    onnx==1.18.0 onnxruntime==1.32.0 onnxruntime-ep-webgpu==0.6.0

USER 1000:1000
