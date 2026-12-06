#!/usr/bin/env bash
# Tests an image's first start without GPUs, network, or real weights:
#   bash tests/smoke.sh IMAGE
# Builds an encrypted fixture release with a throwaway age identity, then checks that
# catalina-start rejects a missing key, a wrong key, and a corrupt part; installs the release
# and reuses it without the key or the downloads; and runs a mounted development runtime.
# The fixture runtime checks the image's Python environment for its backend (check.py).
set -euo pipefail

image=${1:?Usage: smoke.sh IMAGE}
tests=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
work=$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/catalina-smoke.XXXXXXXX")
chmod 755 "$work"
volume=${work##*/}
cleanup() {
  docker volume rm --force "$volume" >/dev/null 2>&1 || true
  rm -rf -- "$work"
}
trap cleanup EXIT

# Plaintext fixture: a base bundle whose assets the voices archive replaces, and a runtime.
src=$work/src
mkdir -p "$src/base/bundle/assets/kanna" "$src/base/bundle/deps/torchaudio" \
  "$src/base/bundle/upstream/nltk_data" "$src/base/bundle/graphs" \
  "$src/voices/assets/kanna" "$src/runtime/runtime/deploy" "$work/out"
printf '{"gpt_weights": "old.ckpt"}\n' >"$src/base/bundle/assets/kanna/voice.json"
# A bundle torchaudio that the Pascal image must not import.
printf 'raise ImportError("the bundle torchaudio shadowed the image build")\n' \
  >"$src/base/bundle/deps/torchaudio/__init__.py"
(cd "$src/base/bundle" && find . -type f -exec sha256sum {} + >../manifest.sha256 && mv ../manifest.sha256 .)
printf '{"gpt_weights": "voices.ckpt"}\n' >"$src/voices/assets/kanna/voice.json"
(cd "$src/voices" && sha256sum assets/kanna/voice.json >manifest.sha256)
cp "$tests/check.py" "$src/runtime/runtime/check.py"
cat >"$src/runtime/runtime/deploy/entrypoint.sh" <<'EOF'
#!/usr/bin/env bash
exec python /lab/runtime/check.py "$@"
EOF

# Encrypt with the image's own age: the base archive in two parts, the others in one.
docker run --rm --network none --user "$(id -u):$(id -g)" -v "$work:/w" -w /w --entrypoint bash "$image" -euc '
  age-keygen -o key 2>/dev/null
  age-keygen -o wrong-key 2>/dev/null
  recipient=$(age-keygen -y key)
  tar -C src/base -c bundle | zstd -q | age -r "$recipient" >out/base.age
  split -n 2 -d -a 2 out/base.age out/base.age.part-
  rm out/base.age
  tar -C src/runtime -cz runtime | age -r "$recipient" >out/runtime.age
  tar -C src/voices -cz manifest.sha256 assets | age -r "$recipient" >out/voices.age
'

lock() {
  local file
  echo 'release FIXTURE'
  echo 'archive base tar.zst'
  for file in "$work"/out/base.age.part-*; do
    printf 'part %s file:///fixture/%s\n' "$(sha256sum <"$file" | cut -c1-64)" "${file##*/}"
  done
  echo 'archive runtime tar.gz'
  printf 'part %s file:///fixture/runtime.age\n' "$(sha256sum <"$work/out/runtime.age" | cut -c1-64)"
  echo 'archive voices tar.gz'
  printf 'part %s file:///fixture/voices.age\n' "$(sha256sum <"$work/out/voices.age" | cut -c1-64)"
  echo 'install base/bundle bundle'
  echo 'install voices/assets bundle/assets'
  echo 'install runtime/runtime runtime'
}
lock >"$work/release.lock"
sed 's/^part [0-9a-f]\{64\} \(.*runtime.age\)$/part '"$(printf '%064d' 0)"' \1/' \
  "$work/release.lock" >"$work/corrupt.lock"

# Runs the image the way the Compose recipes do: read-only, no capabilities, uid 1000.
start() {
  local lock_file=$1 lock_args=()
  shift
  # "baked" uses the release lock built into the image.
  if [[ $lock_file != baked ]]; then
    lock_args=(-v "$work/$lock_file:/etc/catalina/test.lock:ro" -e CATALINA_RELEASE_LOCK=/etc/catalina/test.lock)
  fi
  docker run --rm --pull never --network none --read-only --cap-drop ALL \
    --security-opt no-new-privileges --tmpfs /tmp:size=256m -v "$volume:/data" \
    "${lock_args[@]}" -e CATALINA_MODEL=kanna "$@" "$image"
}
expect_failure() {
  local message=$1 output
  shift
  if output=$(start "$@" 2>&1); then
    printf '%s\n' "$output" >&2
    echo "FAIL: expected an error containing: $message" >&2
    exit 1
  fi
  if [[ $output != *"$message"* ]]; then
    printf '%s\n' "$output" >&2
    echo "FAIL: expected an error containing: $message" >&2
    exit 1
  fi
  echo "ok - rejected: $message"
}
key=$(grep '^AGE-SECRET-KEY-' "$work/key")
wrong_key=$(grep '^AGE-SECRET-KEY-' "$work/wrong-key")
fixture=(-v "$work/out:/fixture:ro")

docker volume create "$volume" >/dev/null
# The image's own lock parses and asks for the key before downloading anything.
expect_failure 'is not installed in /data yet. Set CATALINA_MODEL_KEY' baked
expect_failure 'Set CATALINA_MODEL_KEY' release.lock "${fixture[@]}"
expect_failure 'is not an age identity' release.lock "${fixture[@]}" -e CATALINA_MODEL_KEY=not-a-key
expect_failure 'Could not decrypt archive base' release.lock "${fixture[@]}" -e "CATALINA_MODEL_KEY=$wrong_key"
expect_failure 'SHA-256 mismatch' corrupt.lock "${fixture[@]}" -e "CATALINA_MODEL_KEY=$key"

output=$(start release.lock "${fixture[@]}" -e "CATALINA_MODEL_KEY=$key" 2>&1) || {
  printf '%s\n' "$output" >&2
  exit 1
}
[[ $output == *'check: ok'* ]] || { printf '%s\n' "$output" >&2; exit 1; }
echo 'ok - installed the release with the key'

# No key and no fixture mount: the installed release must be reused as is, and files left by an
# interrupted start are removed.
docker run --rm --network none -v "$volume:/data" --entrypoint bash "$image" -c \
  'mkdir -p /data/downloads /data/archives/old-000000000000 && touch /data/downloads/leftover'
output=$(start release.lock 2>&1) || { printf '%s\n' "$output" >&2; exit 1; }
[[ $output == *'check: ok'* && $output != *Installing* ]] || { printf '%s\n' "$output" >&2; exit 1; }
docker run --rm --network none -v "$volume:/data" --entrypoint bash "$image" -c \
  'test ! -e /data/downloads && test ! -e /data/archives/old-000000000000' ||
  { echo 'FAIL: leftover files were kept' >&2; exit 1; }
echo 'ok - reused the installed release without the key or downloads, and removed leftovers'

# A patch that changes only the runtime installs that archive alone: the base and voices parts
# are not mounted, so they must come from the volume. Without the key the patch is refused.
mkdir -p "$work/patch"
docker run --rm --network none --user "$(id -u):$(id -g)" -v "$work:/w" -w /w --entrypoint bash "$image" -euc '
  printf "# patch\n" >>src/runtime/runtime/check.py
  tar -C src/runtime -cz runtime | age -r "$(age-keygen -y key)" >patch/runtime.age
'
runtime_sha=$(sha256sum <"$work/patch/runtime.age" | cut -c1-64)
sed -e 's/^release FIXTURE$/release FIXTURE-PATCH/' \
  -e 's|^part [0-9a-f]\{64\} file:///fixture/runtime.age$|part '"$runtime_sha"' file:///fixture/runtime.age|' \
  "$work/release.lock" >"$work/patch.lock"
expect_failure 'Release FIXTURE-PATCH is not installed' patch.lock -v "$work/patch:/fixture:ro"
output=$(start patch.lock -v "$work/patch:/fixture:ro" -e "CATALINA_MODEL_KEY=$key" 2>&1) ||
  { printf '%s\n' "$output" >&2; exit 1; }
[[ $output == *'check: ok'* && $output == *'Installing release FIXTURE-PATCH into /data: runtime.'* ]] ||
  { printf '%s\n' "$output" >&2; exit 1; }
echo 'ok - installed a runtime patch from the volume and one new archive'

# A development checkout and bundle, mounted read-only, need neither the key nor the volume.
docker volume rm "$volume" >/dev/null
docker volume create "$volume" >/dev/null
output=$(start release.lock -v "$src/runtime/runtime:/dev-runtime:ro" -v "$src/base/bundle:/dev-bundle:ro" \
  -e CATALINA_RUNTIME_DIR=/dev-runtime -e CATALINA_BUNDLE_DIR=/dev-bundle -e CHECK_ASSETS=old.ckpt 2>&1) ||
  { printf '%s\n' "$output" >&2; exit 1; }
[[ $output == *'check: ok'* && $output != *Installing* ]] || { printf '%s\n' "$output" >&2; exit 1; }
echo 'ok - ran a mounted development runtime and bundle'
