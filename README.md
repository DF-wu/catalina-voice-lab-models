# Catalina Voice Lab Models

Download every encrypted part and the SHA-256 checksum list from the same release. Verify the checksums, concatenate the parts in filename order, and decrypt the result with `age` using the identity from the project's restricted distribution channel. [Model releases](../../releases)

## Milestone One

M1 records the approved Catalina and Claudia voices. Its model files are distributed in the eight encrypted `tts-v1.1` parts. The `age` identity is available to authorized collaborators in the private project repository. [M1 release](https://github.com/DF-wu/catalina-voice-lab-models/releases/tag/tts-voices-m1) · [Encrypted download and SHA-256 checksums](https://github.com/DF-wu/catalina-voice-lab-models/releases/tag/tts-v1.1)

## Dependency images

The `linux/amd64` images provide the tools for downloading the bundle and the runtime dependencies for the RX 570. The Catalina Voice Lab deployment supplies the application and model files separately.

```sh
docker pull ghcr.io/df-wu/catalina-voice-lab-models:bundle
docker pull ghcr.io/df-wu/catalina-voice-lab-models:rx570
```

GitHub Actions publishes both tags and a `<tag>-<commit>` tag for each image. The package supports anonymous pulls. [GitHub Container Registry package](https://github.com/users/DF-wu/packages/container/package/catalina-voice-lab-models)
