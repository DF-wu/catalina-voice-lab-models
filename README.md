# Catalina Voice Lab Models

Download every encrypted part and the SHA-256 checksum list from the same release. Verify the checksums, concatenate the parts in filename order, and decrypt the result with `age` using the identity from the project's restricted distribution channel. [Model releases](../../releases)

## Milestone One

M1 records the approved Catalina and Claudia voices. Its model files are distributed in the eight encrypted `tts-v1.1` parts. The `age` identity is available to authorized collaborators in the private project repository. [M1 release](https://github.com/DF-wu/catalina-voice-lab-models/releases/tag/tts-voices-m1) · [Encrypted download and SHA-256 checksums](https://github.com/DF-wu/catalina-voice-lab-models/releases/tag/tts-v1.1)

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

For a running TTS service, authorized operators use the Catalina Voice Lab deployment configuration. The initializer fetches the runtime and model decryption identity using an operator-supplied GitHub secret, checks the runtime archive digest, and prepares volumes for the GPU service. The application source is distributed through a private release. The encrypted model files are distributed through this repository's releases.

GitHub Actions builds these images from the Dockerfiles in this repository and publishes each tag with a corresponding `<tag>-<commit>` tag. Deployments can pin the tested image digests. [Build workflow](.github/workflows/images.yaml) · [GHCR package](https://github.com/users/DF-wu/packages/container/package/catalina-voice-lab-models)

## Dependency images

The `bundle` and `rx570` tags provide the download tools and the RX 570 runtime dependencies.

```sh
docker pull ghcr.io/df-wu/catalina-voice-lab-models:bundle
docker pull ghcr.io/df-wu/catalina-voice-lab-models:rx570
```
