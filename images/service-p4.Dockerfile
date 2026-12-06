# Tesla P4 and other Pascal GPUs (compute capability 6.x). PyTorch's CUDA 12.8 builds start
# at sm_70, so this image uses the CUDA 12.6 build of the same PyTorch 2.9.1 release.
FROM pytorch/pytorch@sha256:28fb54912f51b59d80f696da9e551ac1da601ce761195f5ff8dd59dccdcd1516

# The model bundle's torchaudio is built for CUDA 12.8. Put this image's CUDA 12.6 build first.
RUN ln -s /bundle/assets /assets \
    && ln -s /bundle/deps /deps \
    && ln -s /bundle/upstream /upstream \
    && mkdir -p /opt/catalina/cuda126 \
    && ln -s /opt/conda/lib/python3.11/site-packages/torchaudio \
        /opt/conda/lib/python3.11/site-packages/torchaudio-2.9.1+cu126.dist-info /opt/catalina/cuda126/

# FP16 halves GPU memory so the service fits on an 8 GB card beside other work.
ENV CATALINA_BACKEND=cuda \
    CATALINA_PRECISION=fp16 \
    PYTHONPATH=/lab/runtime:/opt/catalina/cuda126:/deps:/upstream:/upstream/GPT_SoVITS \
    CUBLAS_WORKSPACE_CONFIG=:4096:8

USER 1000:1000
EXPOSE 8000
ENTRYPOINT ["bash", "/lab/runtime/deploy/entrypoint.sh"]
