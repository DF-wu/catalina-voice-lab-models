FROM ghcr.io/df-wu/catalina-voice-lab-models@sha256:b43824022fd1c7a6438909535823e9328da4416eefd838d58a72641f44bfe968

USER root
RUN ln -s /bundle/assets /assets \
    && ln -s /bundle/deps /deps \
    && ln -s /bundle/graphs /graphs \
    && ln -s /bundle/upstream /upstream

ENV CATALINA_BACKEND=rx570 \
    PYTHONPATH=/lab/runtime:/upstream:/upstream/GPT_SoVITS \
    CUDA_VISIBLE_DEVICES="" \
    VK_DRIVER_FILES=/usr/share/vulkan/icd.d/radeon_icd.json

USER 1000:1000
EXPOSE 8000
ENTRYPOINT ["bash", "/lab/runtime/deploy/entrypoint.sh"]
