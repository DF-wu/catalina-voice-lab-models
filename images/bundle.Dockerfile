FROM debian:trixie-slim

RUN apt-get update && apt-get install -y --no-install-recommends \
    age ca-certificates curl gh util-linux zstd \
    && rm -rf /var/lib/apt/lists/*
