# Releasing

This public repository distributes approved voice versions. Training, evaluation, and research stay in the private Catalina Voice Lab repository; only versions that pass its release gate are published here, and only in encrypted form.

## What goes where

| Here (public) | Private repository only |
| --- | --- |
| Dockerfiles, CI, deployment Compose files, image tags | Source code, corpora, experiments, research |
| age-encrypted voice weights and runtime archives | Plaintext weights, character recordings |
| Release notes with SHA-256 lists | The age identity (decryption key) |

Never commit or upload plaintext weights, recordings, keys, or tokens.

## Names

| Name | Meaning | Example |
| --- | --- | --- |
| `M<n>` | A voice version: both characters' weights, references, and inference settings | M1 |
| `M<n>.<p>` | A deployment patch of voice version `M<n>`. Patches change images, Compose files, or initialization, never the weights | M1.0, M1.1 |
| `tts-voices-m<n>` | The encrypted weights of voice version `M<n>` | `tts-voices-m1` |

Older tags `tts-v1` and `tts-v1.1` hold the M1 model bundle and stay as they are. Published tags are never renamed or moved.

## Image tags

Deployments reference a tag that keeps receiving the latest publication on its line. They do not pin image digests.

| Tag | Example | Moves |
| --- | --- | --- |
| `<component>-M<n>` | `service-p4-M1` | To the latest patch of voice version `M<n>`. Deployments use this. |
| `<component>-M<n>.<p>` | `service-p4-M1.3` | Never; marks one patch release for rollback. |
| `<component>` | `service-p4` | With every publishing build on `master`; for development. |
| `<component>-<commit>` | `service-p4-fab2e78…` | Never; the build record the other tags are copied from. |

Dockerfiles may pin their base images by digest so that builds are reproducible. That is a build input, not a deployment reference.

## Branches

- `master` builds and tests images. Open pull requests from short-lived `<type>/<topic>` branches; branches are deleted after merge.
- `M<n>` is the maintenance branch of a voice version. Deployment fixes for `M<n>` target that branch. `releases/M<n>.images` names the master commit of each service image the line uses; merging a change there moves the `<component>-M<n>` tags.
- Commit messages and pull request titles use [Conventional Commits](https://www.conventionalcommits.org/).

## Release a deployment patch `M<n>.<p>`

1. Merge the fix into `M<n>` and let the image workflows pass.
2. Run the deployment from a clean host with only the published files and one age key.
3. Create the `M<n>.<p>` release from the merged commit and push its tag, which publishes `<component>-M<n>.<p>`. List the image tags, the encrypted assets with their SHA-256, and the runtime version. Mark it Latest only if it belongs to the voice version in production.

## Release a new voice version `M<n>`

1. The private repository records the decision and the model card.
2. Upload the age-encrypted weights to `tts-voices-m<n>` with a SHA-256 list.
3. Create the `M<n>` maintenance branch from `master`. Copy `.github/workflows/promote-m1.yaml` from the `M1` branch as `promote-m<n>.yaml` and replace `M1` with `M<n>` in it, then list the images in `releases/M<n>.images`. Merging those files publishes `<component>-M<n>`; pushing the `M<n>.0` tag publishes `<component>-M<n>.0`.
4. Keep `M<n-1>` deployable. Rolling back means deploying the previous `M<n-1>.<p>` release.
