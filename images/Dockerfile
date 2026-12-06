# syntax=docker/dockerfile:1.7
# Catalina TTS service images, one target per GPU family. Build from the repository root:
#   docker buildx build -f images/Dockerfile --target cuda --build-arg RELEASE=M2 .
# An image holds the runtime environment and the release lock only. The private service
# runtime and the voices stay encrypted until catalina-start installs them on first start.
# Base images are pinned by digest so that rebuilding a release tag is reproducible.

ARG RELEASE

FROM scratch AS release
ARG RELEASE
COPY --chmod=755 images/catalina-start /usr/local/bin/catalina-start
COPY releases/${RELEASE}.lock /etc/catalina/release.lock

# NVIDIA Turing and newer (RTX 20 series and later): PyTorch 2.9.1 for CUDA 12.8.
FROM pytorch/pytorch@sha256:7b324d212a4450795b49edba9949b7cdc72429148a64e974334bfe5774d51385 AS cuda
ARG RELEASE
RUN --mount=type=bind,source=images/setup.sh,target=/setup.sh bash /setup.sh
COPY --from=release / /
ENV CATALINA_BACKEND=cuda \
    PYTHONPATH=/lab/runtime:/deps:/upstream:/upstream/GPT_SoVITS \
    CUBLAS_WORKSPACE_CONFIG=:4096:8
LABEL org.opencontainers.image.source=https://github.com/DF-wu/catalina-voice-lab-models \
      org.opencontainers.image.title="Catalina TTS (NVIDIA CUDA)" \
      org.opencontainers.image.version=${RELEASE}
USER 1000:1000
EXPOSE 8000
HEALTHCHECK --interval=30s --timeout=5s --start-period=30m --start-interval=5s --retries=3 \
  CMD ["python", "-c", "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/health', timeout=3).close()"]
ENTRYPOINT ["catalina-start"]

# Tesla P4 and other Pascal GPUs (compute capability 6.x). PyTorch's CUDA 12.8 builds start at
# sm_70, so this target uses the CUDA 12.6 build of PyTorch 2.9.1. The bundle's torchaudio is
# built for CUDA 12.8, so the image's CUDA 12.6 torchaudio comes first on PYTHONPATH.
# FP16 needs about 2.3-2.5 GiB of GPU memory; CUDA graphs are much slower on the P4.
FROM pytorch/pytorch@sha256:28fb54912f51b59d80f696da9e551ac1da601ce761195f5ff8dd59dccdcd1516 AS p4
ARG RELEASE
RUN --mount=type=bind,source=images/setup.sh,target=/setup.sh bash /setup.sh \
    && mkdir -p /opt/catalina/cuda126 \
    && ln -s /opt/conda/lib/python3.11/site-packages/torchaudio \
        /opt/conda/lib/python3.11/site-packages/torchaudio-2.9.1+cu126.dist-info /opt/catalina/cuda126/
COPY --from=release / /
ENV CATALINA_BACKEND=cuda \
    CATALINA_PRECISION=fp16 \
    CATALINA_CUDA_GRAPH=0 \
    PYTHONPATH=/lab/runtime:/opt/catalina/cuda126:/deps:/upstream:/upstream/GPT_SoVITS \
    CUBLAS_WORKSPACE_CONFIG=:4096:8
LABEL org.opencontainers.image.source=https://github.com/DF-wu/catalina-voice-lab-models \
      org.opencontainers.image.title="Catalina TTS (NVIDIA Pascal)" \
      org.opencontainers.image.version=${RELEASE}
USER 1000:1000
EXPOSE 8000
HEALTHCHECK --interval=30s --timeout=5s --start-period=30m --start-interval=5s --retries=3 \
  CMD ["python", "-c", "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/health', timeout=3).close()"]
ENTRYPOINT ["catalina-start"]

# AMD RX 570: the CPU runs the GPT and Vulkan decodes the waveform.
FROM python@sha256:7032841967d07aa3353905945dc186901c89b6b319c61425f4439f677a4a8a34 AS rx570
ARG RELEASE
RUN --mount=type=bind,source=images/setup.sh,target=/setup.sh \
    bash /setup.sh ffmpeg libsndfile1 libvulkan1 mesa-vulkan-drivers
RUN python -m pip install --no-cache-dir --index-url https://download.pytorch.org/whl/cpu \
      torch==2.7.1+cpu torchaudio==2.7.1+cpu \
    && python -m pip install --no-cache-dir numpy==1.26.4 scipy==1.15.3 soundfile==0.13.1 \
      onnx==1.18.0 onnxruntime==1.32.0 onnxruntime-ep-webgpu==0.6.0
COPY --from=release / /
ENV CATALINA_BACKEND=rx570 \
    PYTHONPATH=/lab/runtime:/upstream:/upstream/GPT_SoVITS \
    CUDA_VISIBLE_DEVICES="" \
    OMP_NUM_THREADS=8 \
    VK_DRIVER_FILES=/usr/share/vulkan/icd.d/radeon_icd.json
LABEL org.opencontainers.image.source=https://github.com/DF-wu/catalina-voice-lab-models \
      org.opencontainers.image.title="Catalina TTS (AMD RX 570)" \
      org.opencontainers.image.version=${RELEASE}
USER 1000:1000
EXPOSE 8000
HEALTHCHECK --interval=30s --timeout=5s --start-period=30m --start-interval=5s --retries=3 \
  CMD ["python", "-c", "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/health', timeout=3).close()"]
ENTRYPOINT ["catalina-start"]
