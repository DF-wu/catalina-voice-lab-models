# Catalina TTS

Catalina TTS serves the Catalina (`kanna`) and Claudia (`natsume`) voices in Taiwanese Mandarin, English, and Japanese through an OpenAI-compatible speech API. This public repository hosts Docker images, Compose recipes, and age-encrypted voices for Drama3 and the archived GPT-SoVITS v2ProPlus line.

**M2.0** is the last deployment release for this line. Its images can still run existing stacks and rollbacks. The Drama3 preview uses the published speech.cpp images below. GSV v5 is available as a private pre-release. [Deployment releases](https://github.com/DF-wu/catalina-voice-lab-models/releases) · [Release process](RELEASING.md) · [DF Voice Lab](https://github.com/DF-wu/df-voice-lab)

## Deploy Drama3

Use [the standalone Drama3 Compose file](deploy/drama3.compose.yaml) on a Linux x86-64 Docker host. In the stack environment, set `CATALINA_MODEL_KEY` to the existing Catalina age identity. Start with `docker compose -f drama3.compose.yaml up -d`. Compose pulls the GPU-specific image from GHCR. On first start the service downloads and verifies the public 20.8 GB Drama3 model and installs both encrypted voice presets in the `drama3-data` volume. Reserve at least 30 GB of disk and 32 GiB of RAM. [Existing identity (private)](https://github.com/DF-wu/df-voice-lab/releases/download/tts-v1-keys/M1-DEPLOYMENT-KEY.md)

NVIDIA uses the default variant. The NVIDIA Container Toolkit must supply a CDI spec with Vulkan support. Set `CATALINA_GPU_DEVICE` to a name from `nvidia-ctk cdi list` to select a different GPU. For RX 570, set `CATALINA_DRAMA3_VARIANT=rx570` and set `CATALINA_GPU_DEVICE=/dev/dri/renderD128` or the correct render node from `/dev/dri/by-path`.

Set `CATALINA_MODEL_ID` to a catalog name or `NAME:TYPE`, such as `qwen3-tts-0.6b:q4_k`, and redeploy to switch models. The default is `drama-3:q4_k`. speech.cpp resolves the selected model and downloads it to the persistent volume on first use. The Catalina and Claudia presets and the age key apply to the Drama3 family. For other models, use their own options and voices from `GET /v1/models`. Run `docker compose -f drama3.compose.yaml run --rm --no-deps --entrypoint speech catalina-tts models` to list the image's catalog. [speech.cpp catalog CLI](https://github.com/nyosegawa/speech.cpp/blob/HEAD/docs/cli.md#speech-models)

The Speech API listens at `http://<docker-host>:8000/v1` and supports WAV, PCM, and SSE, with `kanna` and `natsume` available in one process. Compose publishes the host port directly. Set `CATALINA_TTS_PORT` to change it or `CATALINA_TTS_BIND` to bind to a specific interface. An existing reverse proxy can use this published port as its upstream. The Compose recipe allows all browser origins through speech.cpp's CORS setting. speech.cpp serves its native page only in loopback mode. [Stack settings and API examples](https://github.com/DF-wu/myServices/tree/master/catalina-tts) · [speech.cpp access rules](https://github.com/nyosegawa/speech.cpp/blob/HEAD/docs/server.md#access)

The [Drama3 workflow](.github/workflows/drama3.yaml) builds and checks both variants, then publishes `drama3-nvidia` and `drama3-rx570` to GHCR from `master`. A weekly build and manual runs pick up the latest stable speech.cpp release.

## Deploy

You need a Linux x86-64 host with Docker Engine 28 or later and the Compose plugin, about 15 GiB of free disk space, and the age identity: the line that starts with `AGE-SECRET-KEY-` in the private key document. [Private key document](https://github.com/DF-wu/df-voice-lab/releases/download/tts-v1-keys/M1-DEPLOYMENT-KEY.md)

1. Pick the recipe for your GPU.

   | GPU | Recipe | Image |
   | --- | --- | --- |
   | NVIDIA RTX 20 series and newer | [`deploy/compose.yaml`](deploy/compose.yaml) | `M2-cuda` |
   | NVIDIA Tesla P4 and other Pascal cards | [`deploy/compose.p4.yaml`](deploy/compose.p4.yaml) | `M2-p4` |
   | AMD RX 570 | [`deploy/compose.rx570.yaml`](deploy/compose.rx570.yaml) | `M2-rx570` |

   NVIDIA recipes need the NVIDIA Container Toolkit. [Install the toolkit](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/latest/install-guide.html)

2. Set `CATALINA_MODEL_KEY` to the age identity, and `CATALINA_MODEL` to `kanna` (the default) or `natsume`. In Portainer, Arcane, or a similar manager, add them to the stack's environment. On the command line, copy [`deploy/.env.example`](deploy/.env.example) to `.env` next to the recipe and fill it in.

3. Start the stack.

   ```bash
   docker compose -f compose.yaml up -d
   ```

On the first start the container downloads the encrypted release (about 4.6 GiB), checks it, decrypts it with the key, and installs it in the `data` volume. This takes two to five minutes; the container becomes healthy when the voice is loaded. Later starts reuse the volume and take about 20 seconds. Keep `CATALINA_MODEL_KEY` in the stack environment: a patch release that brings a new encrypted archive, such as a runtime fix, needs it to install that archive. Without the key, an installed release keeps starting, but a deployment that pulls such a patch fails until the key is supplied.

## Use the API

The OpenAI Base URL is `http://127.0.0.1:8000/v1` on the host, or `http://catalina-tts:8000/v1` from a container in the same Compose project. Any API key value works. The recipes publish the port on loopback only, because the API has no authentication. Docker Engine releases before 28.0 let hosts on the same network segment reach loopback-published ports, and hosts that run firewalld need 28.3.3 or later. [Docker 28.0 release notes](https://docs.docker.com/engine/release-notes/28/#2800)

```bash
curl --fail http://127.0.0.1:8000/health
curl --fail http://127.0.0.1:8000/v1/audio/speech \
  -H 'Content-Type: application/json' \
  --data '{"model":"tts-1","input":"你到捷運站了喔？我在窗邊等你。","locale":"zh-TW","response_format":"wav"}' \
  --output speech.wav
```

| Field | Values |
| --- | --- |
| `model` | `tts-1`, `tts-1-hd`, or `catalina-tts`; all use the deployed voice |
| `voice` | Omit it, or send `alloy` (see `CATALINA_API_VOICE`) |
| `locale` | `zh-TW`, `en`, or `ja`. Detected from the text if omitted; set `ja` for Japanese written only in kanji |
| `response_format` | `wav` (32 kHz mono, the default) or `mp3` |
| `speed` | 0.25–4.0, default 1.0, applied on top of the voice's own tempo |

The service synthesizes one request at a time and answers HTTP 503 while busy; retry after a moment.

## Settings

| Variable | Default | Purpose |
| --- | --- | --- |
| `CATALINA_MODEL_KEY` | empty | The age identity. Used only while installing an archive that is not in the volume yet |
| `CATALINA_MODEL` | `kanna` | `kanna` for Catalina, `natsume` for Claudia. The voice stays loaded until the container stops |
| `CATALINA_TTS_PORT` | `8000` | Host port |
| `CATALINA_NVIDIA_DEVICE` | `0` | NVIDIA GPU index or UUID from `nvidia-smi -L` |
| `CATALINA_PRECISION` | `fp16` (P4) | P4 recipe only. `fp16` needs 2.3–2.5 GiB of GPU memory; on an otherwise idle card, `fp32` is about 10% faster and needs 4.3–4.7 GiB |
| `CATALINA_RX570_RENDER` | `/dev/dri/renderD128` | RX 570 render node; find it under `/dev/dri/by-path` |
| `CATALINA_RX570_GID` | required | RX 570 recipe only: the node's group ID from `stat -Lc %g /dev/dri/renderD128` |

Two more variables can be added to the recipe's `environment` when needed: `CATALINA_VOICE_CONFIG` selects a speed preset (`voice.json` by default, `relaxed.json` at 0.96×, or `brisk.json` at 1.10×), and `CATALINA_API_VOICE` renames the accepted `voice` value from `alloy` to match an existing client.

To serve both voices, deploy two stacks with different names and ports. Each stack has its own volume.

The Tesla P4 is passively cooled and slows down above about 88 °C, so keep the chassis fans responsive to its temperature.

## Upgrade and roll back

`M2-<gpu>` follows the latest patch of M2, and the recipes pull on every deployment, so patch releases arrive when you redeploy. A patch never changes the voices. Archives already in the volume are reused, so a patch only downloads and decrypts what it changes, usually the small runtime archive, with the key from the stack environment.

A new voice version changes the tag, for example from `M2-cuda` to `M3-cuda`. The container installs the new release and then deletes the old release and the archives it no longer needs from the volume.

To stay on one patch or roll back to it, use its fixed tag, such as `M2.0-cuda`. Rolling back to an earlier voice version downloads its archives again.

## How it works

```mermaid
flowchart LR
  R[GitHub Releases<br>age-encrypted archives] -->|first start: download,<br>check SHA-256, decrypt| V[(data volume<br>/data/archives, /data/releases)]
  I[Image M2-gpu<br>runtime environment<br>+ releases/M2.lock] --> C[catalina-start]
  K[CATALINA_MODEL_KEY] --> C
  C --> V
  V --> S[TTS service :8000]
```

Each image contains a GPU runtime environment and the release lock, [`releases/M2.lock`](releases/M2.lock), which lists the encrypted archives with their SHA-256. On start, [`catalina-start`](images/catalina-start) installs the release if the volume does not have it yet: it decrypts each archive that is missing into `/data/archives/`, assembles the release from hard links to them, removes the key from the environment, and starts the service with the installed runtime and voices.

The key never reaches the service process, but it is visible in the container configuration to anyone with access to Docker. Anyone with access to Docker or to the volume can read the decrypted voices, so give API consumers network access only.

## Troubleshooting

Read the container log first: `docker compose logs catalina-tts`. Messages from the installer start with `catalina-start:`.

| Message or symptom | Fix |
| --- | --- |
| `Release M2 is not installed … Set CATALINA_MODEL_KEY` | Set the key in the stack environment and redeploy |
| `is not an age identity` | Use the single line that starts with `AGE-SECRET-KEY-` |
| `Could not decrypt archive` | The key does not belong to this release |
| `Could not download` or `SHA-256 mismatch` | Check that the host can download GitHub release assets, then restart. Verified parts are kept, so only missing parts are downloaded again |
| `Mount a writable volume at /data` | A bind-mounted directory must be writable by uid 1000 |
| `The configured CUDA device is unavailable` | Check the NVIDIA Container Toolkit and `CATALINA_NVIDIA_DEVICE` |
| RX 570 errors about Vulkan or the PCI device | Check `CATALINA_RX570_RENDER` and `CATALINA_RX570_GID` |

To reinstall from scratch, remove the stack with its volume (`docker compose down --volumes`) and start it again with the key.

## Images

All images are `linux/amd64` and can be pulled anonymously from `ghcr.io/df-wu/catalina-voice-lab-models`.

| Tag | Content | Moves |
| --- | --- | --- |
| `M2-cuda`, `M2-p4`, `M2-rx570` | Latest patch of M2. Deployments use these | With each M2 patch release |
| `M2.0-cuda`, … | One patch release | Never |
| `edge-cuda`, `edge-p4`, `edge-rx570` | The `master` branch with its newest release lock, for development | With each change on `master` |

| Image | Base |
| --- | --- |
| `cuda` | PyTorch 2.9.1, CUDA 12.8, cuDNN 9 |
| `p4` | PyTorch 2.9.1, CUDA 12.6 (includes Pascal `sm_60` kernels); FP16 and no CUDA graphs by default |
| `rx570` | Python with CPU PyTorch 2.7.1, ONNX Runtime, and the Mesa RADV Vulkan driver |

The `service-*-M1` and older tags belong to the M1 deployments and are no longer updated. To move an M1 stack to M2, replace its Compose file with the recipe above, supply the key once, and then delete the old `runtime` and `models` volumes of that stack.

## Build and test

GitHub Actions checks every pull request: the release locks against the SHA-256 that GitHub reports for each asset, the Compose recipes, the shell scripts, and a build of every image followed by [`tests/smoke.sh`](tests/smoke.sh). The smoke test installs an encrypted fixture release without a network or GPU and checks the rejected cases (no key, wrong key, corrupt part), reuse without the key, a runtime-only patch, a mounted development runtime, and the image's PyTorch environment. Pushes to `master` publish the `edge-*` images; release tags publish the release images. [Workflows](.github/workflows) · [Releasing](RELEASING.md)

To build and test an image locally:

```bash
docker buildx build --load -f images/Dockerfile --target cuda --build-arg RELEASE=M2 -t catalina-ci:cuda .
bash tests/smoke.sh catalina-ci:cuda
bash tests/check-release.sh   # needs an authenticated gh
```

GPU synthesis is tested on real hardware before each release; see [RELEASING.md](RELEASING.md#release-checks).
