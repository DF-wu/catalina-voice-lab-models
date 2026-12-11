# syntax=docker/dockerfile:1
FROM debian:trixie-slim AS release
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl jq unzip \
    && rm -rf /var/lib/apt/lists/*

# BuildKit revalidates the release metadata even with the layer cache enabled.
ADD https://api.github.com/repos/nyosegawa/speech.cpp/releases/latest /release.json
RUN --mount=type=tmpfs,target=/tmp <<'EOF'
set -eu
asset=$(jq -ce '
    [.assets[] | select(.name | endswith("-linux-x64-vulkan.zip"))]
    | if length == 1 then .[0] else error("Expected one Linux x64 Vulkan asset") end
' /release.json)
url=$(printf '%s\n' "$asset" | jq -er '.browser_download_url | select(startswith("https://github.com/nyosegawa/speech.cpp/releases/download/"))')
digest=$(printf '%s\n' "$asset" | jq -er '.digest | select(test("^sha256:[a-f0-9]{64}$")) | ltrimstr("sha256:")')
curl --fail --silent --show-error --location --retry 3 --proto '=https' --proto-redir '=https' \
    --output /tmp/speech.zip "$url"
printf '%s  /tmp/speech.zip\n' "$digest" | sha256sum -c -
unzip -q /tmp/speech.zip -d /opt/speech
EOF

FROM debian:trixie-slim AS runtime
RUN apt-get update && apt-get install -y --no-install-recommends \
      age ca-certificates curl libgomp1 libvulkan1 nginx \
    && rm -rf /var/lib/apt/lists/*
COPY --from=release /opt/speech /opt/speech
COPY --chmod=0755 drama3-serve drama3-http /usr/local/bin/
COPY drama3-nginx.conf /etc/drama3-nginx.conf
ENV PATH="/opt/speech:${PATH}" SPEECH_MODEL_DIR=/data/drama3/catalog XDG_CACHE_HOME=/data/drama3/cache
RUN speech --version
ENTRYPOINT ["speech"]

FROM runtime AS rx570
RUN apt-get update && apt-get install -y --no-install-recommends mesa-vulkan-drivers \
    && rm -rf /var/lib/apt/lists/*

ENV VK_DRIVER_FILES=/usr/share/vulkan/icd.d/radeon_icd.json

FROM runtime AS nvidia
# CDI supplies the EGL vendor driver. Extract Debian's dispatch libraries
# without pulling in its Mesa EGL vendor dependency.
RUN --mount=type=tmpfs,target=/tmp <<'EOF'
set -eu
apt-get update
apt-get install -y --no-install-recommends libx11-6 libxext6
cd /tmp
apt-get download libegl1 libglvnd0
dpkg-deb --extract libegl1_*.deb /
dpkg-deb --extract libglvnd0_*.deb /
ldconfig
rm -rf /var/lib/apt/lists/*
EOF
