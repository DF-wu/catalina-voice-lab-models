#!/usr/bin/env bash
set -euo pipefail

unset GH_TOKEN GITHUB_TOKEN CATALINA_MODEL_KEY
identity=/run/secrets/model_key
sha=${CATALINA_RUNTIME_SHA256:?Set CATALINA_RUNTIME_SHA256 to the encrypted runtime SHA-256}
if [[ ! $sha =~ ^[0-9a-f]{64}$ ]]; then
  echo 'CATALINA_RUNTIME_SHA256 must be 64 lowercase hex digits.' >&2
  exit 2
fi

runtime=/runtime/$sha
models=/models/tts-v1
stage=''
cleanup() {
  if [[ -n $stage ]]; then
    rm -rf -- "$stage"
  fi
}
trap 'cleanup; rm -f -- "$identity"' EXIT

require_identity() {
  if [[ ! -s $identity ]]; then
    echo 'Set CATALINA_MODEL_KEY to the age identity for a new runtime or model volume.' >&2
    exit 2
  fi
  if ! age-keygen -y "$identity" >/dev/null 2>&1; then
    echo 'CATALINA_MODEL_KEY is not a valid native age identity.' >&2
    exit 2
  fi
}

exec 8>/runtime/.lock
flock 8
if [[ ! -d $runtime ]]; then
  require_identity
  url=${CATALINA_RUNTIME_URL:?Set CATALINA_RUNTIME_URL to the public encrypted runtime asset URL}
  # A killed initialization can leave a staging directory behind.
  rm -rf -- /runtime/.catalina-runtime.*
  stage=$(mktemp -d /runtime/.catalina-runtime.XXXXXXXX)
  archive=$stage/runtime.age
  curl --disable --proto '=https' --proto-redir '=https' --fail --silent --show-error \
    --location --retry 3 --output "$archive" -- "$url"
  if ! printf '%s  %s\n' "$sha" "$archive" | sha256sum --check --status; then
    echo 'Encrypted runtime SHA-256 mismatch.' >&2
    exit 1
  fi
  if ! age --decrypt --identity "$identity" "$archive" 2>/dev/null |
      tar --extract --gzip --no-same-owner --no-same-permissions --file - --directory "$stage"; then
    echo 'Could not decrypt or extract the runtime with CATALINA_MODEL_KEY.' >&2
    exit 1
  fi
  if [[ ! -f $stage/runtime/deploy/entrypoint.sh || ! -f $stage/runtime/deploy/fetch-bundle.sh ]]; then
    echo 'The verified runtime archive is missing its deployment scripts.' >&2
    exit 1
  fi
  mv -T -- "$stage/runtime" "$runtime"
  cleanup
  stage=''
fi
exec 8>&-

exec 9>/models/.lock
flock 9
if [[ -f $models/manifest.sha256 ]]; then
  echo 'Using verified tts-v1 bundle from the Docker volume.'
  exit 0
fi
require_identity
rm -rf -- /models/.catalina-download.*
CATALINA_SHARE_BUNDLE=1 CATALINA_MODEL_IDENTITY_FILE="$identity" \
  bash "$runtime/deploy/fetch-bundle.sh" "$models"
