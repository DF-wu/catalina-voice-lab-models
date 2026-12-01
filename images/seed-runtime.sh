#!/usr/bin/env bash
set -euo pipefail

secret=/run/secrets/github_token
stage=''
cleanup() {
  rm -f -- "$secret"
  if [[ -n $stage ]]; then
    rm -rf -- "$stage"
  fi
}
trap cleanup EXIT

sha=${CATALINA_RUNTIME_SHA256:?Set CATALINA_RUNTIME_SHA256 to the release asset SHA-256}
if [[ ! $sha =~ ^[0-9a-f]{64}$ ]]; then
  echo 'CATALINA_RUNTIME_SHA256 must be 64 lowercase hex digits.' >&2
  exit 2
fi

destination=/runtime/$sha
exec 8>/runtime/.lock
flock 8
# A killed initializer can leave a staging directory behind.
rm -rf -- /runtime/.catalina-runtime.*
if [[ ! -d $destination ]]; then
  if [[ ! -s $secret ]]; then
    echo 'A new runtime volume requires the github_token secret to download the release asset.' >&2
    exit 2
  fi

  umask 022
  stage=$(mktemp -d /runtime/.catalina-runtime.XXXXXXXX)
  archive=$stage/catalina-runtime.tar.gz
  GH_TOKEN=$(<"$secret") gh release download "${CATALINA_RUNTIME_TAG:?Set CATALINA_RUNTIME_TAG}" \
    --repo "${CATALINA_RUNTIME_REPO:?Set CATALINA_RUNTIME_REPO}" \
    --pattern catalina-runtime.tar.gz --output "$archive"
  printf '%s  %s\n' "$sha" "$archive" | sha256sum --check --status || {
    echo 'Catalina runtime archive SHA-256 mismatch.' >&2
    exit 1
  }

  tar --extract --gzip --no-same-owner --no-same-permissions --file "$archive" --directory "$stage"
  if [[ ! -f $stage/runtime/deploy/entrypoint.sh || ! -f $stage/runtime/deploy/seed-volume.sh ]]; then
    echo 'The verified runtime archive is missing its deployment scripts.' >&2
    exit 1
  fi
  mv -T -- "$stage/runtime" "$destination"
  rm -rf -- "$stage"
fi
exec 8>&-

# The model seeder takes ownership of the token file and removes it after reading.
trap - EXIT
exec bash "$destination/deploy/seed-volume.sh"
