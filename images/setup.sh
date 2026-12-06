#!/usr/bin/env bash
# Shared build step of every Catalina TTS image: the tools catalina-start needs and the fixed
# paths the service runtime expects. catalina-start points /tmp/catalina/{bundle,runtime} at the
# installed release when the container starts.
set -euo pipefail

apt-get update
apt-get install -y --no-install-recommends age ca-certificates curl zstd "$@"
rm -rf /var/lib/apt/lists/*

mkdir -p /lab /data
chown 1000:1000 /data
ln -s /tmp/catalina/bundle /bundle
ln -s /tmp/catalina/runtime /lab/runtime
ln -s /tmp/catalina/work /work
ln -s /bundle/assets /assets
ln -s /bundle/deps /deps
ln -s /bundle/graphs /graphs
ln -s /bundle/upstream /upstream
