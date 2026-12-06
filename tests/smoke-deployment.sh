#!/usr/bin/env bash
set -euo pipefail

bundle_image=${1:?Usage: smoke-deployment.sh BUNDLE_IMAGE [CUDA_IMAGE]}
cuda_image=${2:-}
fixture=$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/catalina-ci.XXXXXXXX")
runtime_volume=${fixture##*/}-runtime
models_volume=${fixture##*/}-models
cleanup() {
  rm -rf -- "$fixture"
  docker volume rm "$runtime_volume" "$models_volume" >/dev/null
}
trap cleanup EXIT
docker volume create "$runtime_volume" >/dev/null
docker volume create "$models_volume" >/dev/null

mkdir -p "$fixture/bin" "$fixture/runtime/deploy"
cat >"$fixture/bin/gh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
[[ $GH_TOKEN == ci-fixture && $# == 9 && $1 == release && $2 == download &&
   $3 == fixture && $4 == --repo && $5 == example/fixture &&
   $6 == --pattern && $7 == catalina-runtime.tar.gz && $8 == --output ]]
cp /fixture/catalina-runtime.tar.gz "$9"
EOF
chmod +x "$fixture/bin/gh"

cat >"$fixture/runtime/deploy/seed-volume.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
secret=/run/secrets/github_token
if [[ ! -d /models/fixture ]]; then
  [[ $(<"$secret") == ci-fixture ]]
  mkdir -p /models/fixture/{assets,deps,upstream}
  printf '%s\n' fixture > /models/fixture/assets/check.txt
  # A bundle torchaudio that the Pascal image must not import.
  mkdir -p /models/fixture/deps/torchaudio
  printf '%s\n' 'raise ImportError("bundle torchaudio shadowed the image build")' > /models/fixture/deps/torchaudio/__init__.py
fi
rm -f -- "$secret"
EOF

cat >"$fixture/runtime/deploy/entrypoint.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
[[ $(id -u) == 1000 && $(id -g) == 1000 && $CATALINA_BACKEND == cuda ]]
[[ $(< /assets/check.txt) == fixture ]]
[[ -d /deps && -d /upstream && ! -e /run/secrets/github_token ]]
python - <<'PY'
import os

import torch

assert torch.version.cuda, "Expected a CUDA build of PyTorch"
assert torch.backends.cudnn.version(), "Expected a usable cuDNN library"
assert torch.tensor([2, 3], device="cpu").sum().item() == 5
if os.path.isdir("/opt/catalina/cuda126"):
    import torchaudio

    assert "sm_60" in torch._C._cuda_getArchFlags(), "Expected Pascal kernels"
    assert torchaudio.__file__.startswith("/opt/catalina/cuda126/"), torchaudio.__file__
    assert os.environ["CATALINA_PRECISION"] == "fp16"
    print(f"Pascal build: torchaudio {torchaudio.__version__}")
print(f"PyTorch {torch.__version__}, CUDA {torch.version.cuda}, cuDNN {torch.backends.cudnn.version()}")
PY
EOF

tar -C "$fixture" -czf "$fixture/catalina-runtime.tar.gz" runtime
sha=$(sha256sum "$fixture/catalina-runtime.tar.gz")
sha=${sha%% *}

seed() {
  docker run --rm --pull never --network none \
    --mount "type=bind,source=$fixture,target=/fixture,readonly" \
    --mount "type=volume,source=$runtime_volume,target=/runtime" \
    --mount "type=volume,source=$models_volume,target=/models" \
    --tmpfs /run/secrets:mode=0700 \
    -e "CATALINA_RUNTIME_SHA256=$1" -e CATALINA_RUNTIME_REPO=example/fixture \
    -e CATALINA_RUNTIME_TAG=fixture \
    --entrypoint /bin/bash "$bundle_image" -euc '
      export PATH="/fixture/bin:$PATH"
      if [[ $1 == with-token ]]; then
        printf "%s" ci-fixture > /run/secrets/github_token
      fi
      /usr/local/bin/seed-runtime.sh
      test ! -e /run/secrets/github_token
    ' ci "$2"
}

printf -v wrong_sha '%064d' 0
if rejection=$(seed "$wrong_sha" with-token 2>&1); then
  echo 'Initializer accepted a wrong runtime digest.' >&2
  exit 1
fi
if [[ $rejection != *'Catalina runtime archive SHA-256 mismatch.'* ]]; then
  printf '%s\n' "$rejection" >&2
  exit 1
fi
seed "$sha" with-token
seed "$sha" without-token
echo 'Initializer rejected a wrong digest, installed the fixture, and reused it without a token.'

if [[ -n $cuda_image ]]; then
  docker run --rm --pull never --network none --read-only --tmpfs /tmp \
    --cap-drop ALL --security-opt no-new-privileges \
    --mount "type=volume,source=$runtime_volume,target=/lab/runtime,volume-subpath=$sha,readonly,volume-nocopy" \
    --mount "type=volume,source=$models_volume,target=/bundle,volume-subpath=fixture,readonly,volume-nocopy" \
    "$cuda_image"
fi
