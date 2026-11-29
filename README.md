# Catalina Voice Lab Models

Download every encrypted part and the SHA-256 checksum list from the same release. Verify the checksums, concatenate the parts in filename order, and decrypt the result with `age` using the identity from the project's restricted distribution channel. [Model releases](../../releases)

## Dependency images

The `linux/amd64` images provide the tools for downloading the bundle and the runtime dependencies for the RX 570. The Catalina Voice Lab deployment supplies the application and model files separately.

```sh
docker pull ghcr.io/df-wu/catalina-voice-lab-models:bundle
docker pull ghcr.io/df-wu/catalina-voice-lab-models:rx570
```

GitHub Actions publishes both tags and a `<tag>-<commit>` tag for each image. After the first publication, the package owner sets its visibility to **Public** in GitHub Package settings to enable anonymous pulls. [GitHub Package visibility](https://docs.github.com/en/packages/learn-github-packages/configuring-a-packages-access-control-and-visibility#configuring-visibility-of-packages-for-your-personal-account)
