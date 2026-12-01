FROM pytorch/pytorch@sha256:7b324d212a4450795b49edba9949b7cdc72429148a64e974334bfe5774d51385

RUN ln -s /bundle/assets /assets \
    && ln -s /bundle/deps /deps \
    && ln -s /bundle/upstream /upstream

ENV CATALINA_BACKEND=cuda \
    PYTHONPATH=/lab/runtime:/deps:/upstream:/upstream/GPT_SoVITS \
    CUBLAS_WORKSPACE_CONFIG=:4096:8

USER 1000:1000
EXPOSE 8000
ENTRYPOINT ["bash", "/lab/runtime/deploy/entrypoint.sh"]
