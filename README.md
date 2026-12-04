# Catalina Voice Lab Models

Public Docker images and CI for Catalina Voice Lab deployments. Application source and the current model decryption key are distributed through private GitHub Releases.

## Milestone One (M1)

`M1.1` uses one `age` identity to decrypt both the runtime and the M1 voice models. The Compose file, GPU images, encrypted runtime and eight encrypted model parts are available for anonymous download. An authorized operator fetches `tts-v1.agekey` once from the private key release and keeps it in their secret store. [M1.1 release](https://github.com/DF-wu/catalina-voice-lab-models/releases/tag/M1.1) · [Private key release](https://github.com/DF-wu/catalina-voice-lab/releases/tag/tts-v1-keys)

```bash
git clone --branch M1.1 --depth 1 https://github.com/DF-wu/catalina-voice-lab-models.git
cd catalina-voice-lab-models/deploy
read -rsp 'M1 age identity: ' CATALINA_MODEL_KEY
printf '\n'
export CATALINA_MODEL_KEY
docker compose up --wait rtx3080
unset CATALINA_MODEL_KEY
```

Paste the `AGE-SECRET-KEY-…` line from the identity. Compose passes it as a secret to the one-shot initializer. Keep the environment value empty when recreating the same deployment from verified volumes (`CATALINA_MODEL_KEY= docker compose up --wait rtx3080`). A fresh volume requires the identity again. The local volumes store the decrypted runtime and weights so the service can read them.

The default model is `kanna`. Set `CATALINA_MODEL=natsume` to deploy Natsume. Each deployment loads one model at startup and serves it at `http://127.0.0.1:8000/v1/audio/speech`. Use `voice: alloy` or omit `voice`. Use separate Compose project names and ports for two deployments.

The example uses the NVIDIA Container Toolkit. On Evergarden, add `-f compose.yaml -f evergarden.override.yaml` before `up`. For an RX 570, set `CATALINA_RX570_RENDER` to its render node and `CATALINA_RX570_GID` to that device's group ID, then run `docker compose up --wait rx570`. [Compose configuration](deploy/compose.yaml)

For the original `M1.0` token-based deployment, use these pins with the private project's Compose revision documented in that release. [M1.0 release](https://github.com/DF-wu/catalina-voice-lab-models/releases/tag/M1.0)

| Compose variable | `M1.0` value |
| --- | --- |
| `CATALINA_BUNDLE_IMAGE` | `ghcr.io/df-wu/catalina-voice-lab-models@sha256:6502ec65734c729f0a55f016dc8531561d678168205b2b5c0f3b76a186c85d67` |
| `CATALINA_RUNTIME_TAG` | `tts-runtime-c413d52b7ec5ab5def40b8c773fb43b62068e0f3` |
| `CATALINA_RUNTIME_SHA256` | `e7c98f2d8b4dcac6878fa1bd3d136ec056faed6130043adbda8cd98483b8a4c9` |

Open M1 fixes against the `M1` branch. For an initializer update, put its tested GHCR digest in `releases/M1.digest`. After merge, GitHub Actions copies that manifest to `:M1` and verifies the digest. Publish the next patch release (`M1.1`, `M1.2`, …) from the merged commit and record its image, model and runtime pins. To restore an earlier patch, use the pins from its release. [M1 maintenance branch](https://github.com/DF-wu/catalina-voice-lab-models/tree/M1) · [Tag publishing workflow](.github/workflows/promote-m1.yaml)

## Deployment images

The deployment images target `linux/amd64` and support anonymous pulls from GHCR.

| Tag | Role |
| --- | --- |
| `service-bundle` | One-shot initialization of the runtime and model volumes |
| `service-cuda` | NVIDIA CUDA TTS service |
| `service-rx570` | AMD RX 570 Vulkan TTS service |

```sh
docker pull ghcr.io/df-wu/catalina-voice-lab-models:service-bundle
docker pull ghcr.io/df-wu/catalina-voice-lab-models:service-cuda
docker pull ghcr.io/df-wu/catalina-voice-lab-models:service-rx570
```

Use the M1.1 Compose configuration above to start the service with the public images and the deployment identity. [Compose configuration](deploy/compose.yaml)

## Build and verify

GitHub Actions builds all five Linux amd64 images when a pull request changes `images/`, `tests/`, or `.github/workflows/`. Pull requests and manual runs on other branches have read-only repository access. A qualifying push to `master` or a manual run on `master` gives the publishing job `packages: write`. Each job publishes its locally built image as `<tag>-<commit>` and then advances `<tag>`. [Workflow](.github/workflows/images.yaml) · [GHCR package](https://github.com/users/DF-wu/packages/container/package/catalina-voice-lab-models)

| Image | CI verification |
| --- | --- |
| `service-bundle` | Rejects an incorrect runtime checksum, installs a synthetic runtime and model fixture, then reuses the prepared volumes without a token. |
| `service-cuda` | Starts the normal entrypoint with initialized volumes mounted read-only, loads CUDA-enabled PyTorch and cuDNN, and runs a CPU tensor operation. |
| `bundle`, `rx570`, `service-rx570` | Builds the image. |

The fixture containers run with networking disabled and use generated test data. GPU kernels and voice synthesis require a separate GPU test. [Smoke test](tests/smoke-deployment.sh) · [GitHub-hosted runner specifications](https://docs.github.com/en/actions/reference/runners/github-hosted-runners#standard-runners-for-public-repositories)

From this repository's checkout, run the workflow for a pushed branch. Set `branch` to your test branch to verify it, or to `master` to publish. The command returns the run URL. [GitHub CLI manual](https://cli.github.com/manual/gh_workflow_run)

```sh
branch=your-test-branch
gh workflow run images.yaml --ref "$branch"
```

To run the CUDA smoke test locally, use a Linux amd64 host with Docker CLI and Engine 26 or later. Build the two service images and pass their local tags to the script. The script removes its temporary volumes on exit. [Docker volume subpath support](https://docs.docker.com/engine/release-notes/26.0/#new)

```sh
docker buildx build --load --platform linux/amd64 -f images/service-bundle.Dockerfile -t catalina-ci:bundle images
docker buildx build --load --platform linux/amd64 -f images/service-cuda.Dockerfile -t catalina-ci:cuda images
bash tests/smoke-deployment.sh catalina-ci:bundle catalina-ci:cuda
```

## Dependency images

The `bundle` and `rx570` tags provide the download tools and the RX 570 runtime dependencies.

```sh
docker pull ghcr.io/df-wu/catalina-voice-lab-models:bundle
docker pull ghcr.io/df-wu/catalina-voice-lab-models:rx570
```

If you change `bundle.Dockerfile` or `rx570.Dockerfile`, publish that base first. Inspect its commit tag with `docker buildx imagetools inspect`, then update the matching service Dockerfile's `FROM` digest and run CI again. The CUDA service uses a pinned upstream PyTorch base.

## Manual model restoration

The approved Catalina and Claudia M1 weights are distributed in eight encrypted `tts-v1.1` parts. For manual restoration, download the parts and SHA-256 list from that release, verify them, concatenate them in filename order, and decrypt with the identity available to authorized operators. [M1 release](https://github.com/DF-wu/catalina-voice-lab-models/releases/tag/tts-voices-m1) · [Encrypted download and SHA-256 checksums](https://github.com/DF-wu/catalina-voice-lab-models/releases/tag/tts-v1.1)
