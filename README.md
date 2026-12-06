# Catalina Voice Lab Models

Public Docker images and CI for Catalina Voice Lab deployments. Application source and the current model decryption key are distributed through private GitHub Releases.

## M1 deployment

Start with the M1.1 deployment guide. It covers obtaining the private key, starting the service, choosing a voice model, and making a test speech request. The Linux host pulls the images and encrypted files anonymously and uses one `CATALINA_MODEL_KEY`. [Deployment guide](https://github.com/DF-wu/catalina-voice-lab-models/tree/M1#milestone-one-m1) · [M1 releases](https://github.com/DF-wu/catalina-voice-lab-models/releases) · [Private key document](https://github.com/DF-wu/catalina-voice-lab/releases/download/tts-v1-keys/M1-DEPLOYMENT-KEY.md)

The rest of this page covers container images, GitHub Actions, and manual model restoration.

Version names, branches, and release steps are described in [RELEASING.md](RELEASING.md).

## Deployment images

The deployment images target `linux/amd64` and support anonymous pulls from GHCR.

| Tag | Role |
| --- | --- |
| `service-bundle` | One-shot initialization of the runtime and model volumes |
| `service-cuda` | NVIDIA CUDA TTS service for Turing and newer GPUs (RTX 20 series and later) |
| `service-p4` | NVIDIA CUDA TTS service for Pascal GPUs such as the Tesla P4, running FP16 by default |
| `service-rx570` | AMD RX 570 Vulkan TTS service |

```sh
docker pull ghcr.io/df-wu/catalina-voice-lab-models:service-bundle
docker pull ghcr.io/df-wu/catalina-voice-lab-models:service-cuda
docker pull ghcr.io/df-wu/catalina-voice-lab-models:service-p4
docker pull ghcr.io/df-wu/catalina-voice-lab-models:service-rx570
```

M1 deployments pull the release-line tags `service-bundle-M1`, `service-cuda-M1`, `service-p4-M1`, and `service-rx570-M1`, which follow the latest M1 patch. The tags above follow `master`. [Image tags](RELEASING.md#image-tags) · [M1 deployment](#m1-deployment)

## Build and verify

GitHub Actions builds all six Linux amd64 images when a pull request changes `images/`, `tests/`, or `.github/workflows/`. Pull requests and manual runs on other branches have read-only repository access. A qualifying push to `master` or a manual run on `master` gives the publishing job `packages: write`. Each job publishes its locally built image as `<tag>-<commit>` and then advances `<tag>`. [Workflow](.github/workflows/images.yaml) · [GHCR package](https://github.com/users/DF-wu/packages/container/package/catalina-voice-lab-models)

| Image | CI verification |
| --- | --- |
| `service-bundle` | Rejects an incorrect runtime checksum, installs a synthetic runtime and model fixture, then reuses the prepared volumes without a token. |
| `service-cuda` | Starts the normal entrypoint with initialized volumes mounted read-only, loads CUDA-enabled PyTorch and cuDNN, and runs a CPU tensor operation. |
| `service-p4` | Runs the same check, confirms the PyTorch build includes Pascal (`sm_60`) kernels, and confirms that its CUDA 12.6 torchaudio takes precedence over the bundled CUDA 12.8 build. |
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

## Existing M1 model release

The approved Catalina and Claudia M1 weights are distributed in eight encrypted `tts-v1.1` parts. For manual restoration, download the parts and SHA-256 list from that release, verify them, concatenate them in filename order, and decrypt with the identity available to authorized operators. [M1 release](https://github.com/DF-wu/catalina-voice-lab-models/releases/tag/tts-voices-m1) · [Encrypted download and SHA-256 checksums](https://github.com/DF-wu/catalina-voice-lab-models/releases/tag/tts-v1.1)
