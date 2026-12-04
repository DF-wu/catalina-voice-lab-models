#!/usr/bin/env bash
set -euo pipefail

image=${1:?Usage: smoke-key-deploy.sh BUNDLE_IMAGE}
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)

docker run --rm -i --pull never --network none \
  --mount "type=bind,source=$root/deploy/seed-runtime.sh,target=/bootstrap/seed-runtime.sh,readonly" \
  --tmpfs /runtime --tmpfs /models --tmpfs /run/secrets:mode=0700 \
  --entrypoint bash "$image" -s <<'RUN'
set -euo pipefail

work=$(mktemp -d)
mkdir -p "$work/bin" "$work/runtime/deploy"
export PATH="$work/bin:$PATH" FIXTURE_ROOT="$work"
export CATALINA_RUNTIME_URL=https://example.invalid/catalina-runtime.tar.gz.age
secret=/run/secrets/model_key

cat >"$work/bin/curl" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
[[ ${FIXTURE_ALLOW_DOWNLOAD:-0} == 1 && ! -v GH_TOKEN && ! -v GITHUB_TOKEN ]]
[[ ${*: -1} == "$CATALINA_RUNTIME_URL" ]]
while (( $# )); do
  if [[ $1 == --output ]]; then
    cp "$FIXTURE_ROOT/runtime.age" "$2"
    exit 0
  fi
  shift
done
exit 1
EOF

cat >"$work/bin/gh" <<'EOF'
#!/usr/bin/env bash
echo 'Unexpected GitHub CLI call' >&2
exit 1
EOF
chmod +x "$work/bin/curl" "$work/bin/gh"

cat >"$work/runtime/deploy/fetch-bundle.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
[[ ! -v GH_TOKEN && ! -v GITHUB_TOKEN && $CATALINA_SHARE_BUNDLE == 1 ]]
payload=$(age --decrypt --identity "$CATALINA_MODEL_IDENTITY_FILE" "$FIXTURE_ROOT/model.age")
mkdir -p "$1/assets"
printf '%s\n' "$payload" > "$1/assets/model.txt"
cd "$1"
sha256sum assets/model.txt > manifest.sha256
EOF

printf '%s\n' '#!/usr/bin/env bash' > "$work/runtime/deploy/entrypoint.sh"
age-keygen -o "$work/identity" 2>/dev/null
age-keygen -o "$work/wrong-identity" 2>/dev/null
recipient=$(age-keygen -y "$work/identity")
tar -C "$work" -czf - runtime | age -r "$recipient" > "$work/runtime.age"
printf '%s\n' 'verified model' | age -r "$recipient" > "$work/model.age"
sha=$(sha256sum "$work/runtime.age")
sha=${sha%% *}

seed() {
  CATALINA_RUNTIME_SHA256=$1 bash /bootstrap/seed-runtime.sh
}

expect_failure() {
  local expected=$1
  local digest=$2
  if output=$(seed "$digest" 2>&1); then
    echo "Initializer accepted invalid input: $expected" >&2
    exit 1
  fi
  if [[ $output != *"$expected"* ]]; then
    printf '%s\n' "$output" >&2
    exit 1
  fi
  [[ ! -e /runtime/$digest && ! -e /models/tts-v1 ]]
  [[ ! -e $secret ]]
  test -z "$(find /runtime -maxdepth 1 -name '.catalina-runtime.*' -print -quit)"
}

expect_failure 'CATALINA_MODEL_KEY' "$sha"
export FIXTURE_ALLOW_DOWNLOAD=1
printf '%s' 'fixture-malformed-identity' > "$secret"
expect_failure 'not a valid native age identity' "$sha"
[[ $output != *'fixture-malformed-identity'* ]]
cp "$work/wrong-identity" "$secret"
expect_failure 'Could not decrypt' "$sha"
# Compose writes the environment value as-is, including single-line values.
identity_line=$(sed -n '/^AGE-SECRET-KEY-1/p' "$work/identity")
printf '%s' "$identity_line" > "$secret"
expect_failure 'must be 64 lowercase hex digits' invalid
printf '%s' "$identity_line" > "$secret"
printf -v wrong_sha '%064d' 0
expect_failure 'SHA-256 mismatch' "$wrong_sha"
printf '%s' "$identity_line" > "$secret"
seed "$sha"
[[ -f /runtime/$sha/deploy/entrypoint.sh ]]
[[ $(< /models/tts-v1/assets/model.txt) == 'verified model' ]]
[[ ! -e $secret ]]
(cd /models/tts-v1 && sha256sum --check --strict manifest.sha256)

unset FIXTURE_ALLOW_DOWNLOAD
seed "$sha"

# A missing model volume can be provisioned from the cached runtime.
rm -r -- /models/tts-v1
cp "$work/identity" "$secret"
seed "$sha"
[[ $(< /models/tts-v1/assets/model.txt) == 'verified model' ]]
echo 'Key-only initializer rejects invalid inputs, installs both assets, and reuses verified volumes.'
RUN
