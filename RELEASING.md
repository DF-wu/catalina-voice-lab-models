# Releasing

M1 and M2 are archived GPT-SoVITS v2ProPlus releases. Keep their published tags, images, and encrypted assets available for rollback. The instructions below describe their existing packaging. GSV v5 and Drama3 currently ship as pre-releases in the private repository. Promotion to a deployment release requires the voice and GPU checks for that line. [DF Voice Lab release status](https://github.com/DF-wu/df-voice-lab/blob/master/STATUS.md)

Deployment releases use a Git tag `M<n>.<p>`. The CI-built images contain `releases/M<n>.lock`, which lists the encrypted archives to install.

## What goes where

| | Private `df-voice-lab` | This repository | Deployments, such as `myServices` |
| --- | --- | --- | --- |
| Holds | Source code, corpora, experiments, plaintext weights, the age identity | Dockerfile, CI, release locks, Compose recipes, age-encrypted archives | A copy of one Compose recipe and the stack's environment |
| Decides | Which weights become a voice version (release gate, ADR, model card) | How the release is packaged and published | Which GPU recipe and voice to run |

Never commit or upload plaintext weights, recordings, source archives, keys, or tokens here. Encrypt them for the recipient below; only the private repository holds the identity that decrypts them.

```text
age17a2433u2yl7d5pz34gu42jduasuvc53zk330kvpxpc97auf3npuqryq8u6
```

## Names

| Name | Meaning | Example |
| --- | --- | --- |
| `M<n>` | Voice version: both roles' weights, references, and presets | M2 |
| `M<n>.<p>` | Release of voice version `M<n>`. Patches change the images, the runtime, or the recipes, never the voices | M2.0, M2.1 |
| `releases/M<n>.lock` | The archives that make up `M<n>`, with their SHA-256 | [`releases/M2.lock`](releases/M2.lock) |
| `tts-voices-m<n>` | Asset release with the encrypted voices of `M<n>` | `tts-voices-m2` |
| `tts-runtime-<commit>` | Asset release with the encrypted service runtime of a private commit | |
| `M<n>-<gpu>` | Image of the latest `M<n>` patch; deployments use it | `M2-p4` |
| `M<n>.<p>-<gpu>` | Image of one patch release | `M2.0-p4` |
| `edge-<gpu>` | Image of `master` with its newest lock | `edge-p4` |

`<gpu>` is `cuda`, `p4`, or `rx570`. Published tags and assets are never moved, renamed, or deleted, except that `M<n>-<gpu>` and `edge-<gpu>` move as described. Asset releases are pre-releases, so that only `M<n>.<p>` releases are marked Latest. The older `tts-v1`, `tts-v1.1`, `tts-voices-m1`, and `M1.*` releases, the `service-*` images, and the `M1` branch belong to the M1 deployments and are frozen.

## Branches and commits

`master` is the only long-lived branch. Open pull requests from short-lived `<type>/<topic>` branches; they are deleted after merging. Commit messages and pull request titles use [Conventional Commits](https://www.conventionalcommits.org/).

## Release a new voice version

1. **Private repository.** The voices pass the release gate, and the decision and model card are recorded there.
2. **Encrypt and upload the voices.** In a directory that holds the voice archive's `manifest.sha256` and `assets/`, split the encrypted archive into parts of at most 512 MiB and upload them as a pre-release. The parts must not be changed afterwards.

   ```bash
   n=3
   recipient=age17a2433u2yl7d5pz34gu42jduasuvc53zk330kvpxpc97auf3npuqryq8u6
   tar -czf - manifest.sha256 assets | age -r "$recipient" |
     split -b 512M -d -a 2 - "catalina-voices-m$n.tar.gz.age.part-"
   sha256sum catalina-voices-m$n.tar.gz.age.part-* >SHA256SUMS
   gh release create "tts-voices-m$n" catalina-voices-m$n.tar.gz.age.part-* SHA256SUMS \
     --repo DF-wu/catalina-voice-lab-models --prerelease --title "M$n voices (encrypted)" \
     --notes "Encrypted voices of M$n. Deploy them with the M$n.0 images."
   ```

3. **Write the lock.** In a pull request, copy the previous lock to `releases/M<n>.lock`, rename the release, and replace the parts of the `voices` archive with `part <sha256> <url>` lines in filename order. The install lines decide where each archive lands; the release must provide `bundle/` and `runtime/`. Change the recipes in `deploy/` and the README from `M<n-1>-` to `M<n>-`.
4. **Check.** CI compares every part with the SHA-256 that GitHub reports, builds the images with the new lock, and runs the smoke test. Then run the [release checks](#release-checks) with locally built images and merge.
5. **Tag.** Tag the merge commit. The release workflow builds and tests the images again from the tag, publishes `M<n>.0-<gpu>` and `M<n>-<gpu>`, and creates the GitHub release with the lock.

   ```bash
   git switch master && git pull
   git tag -a M3.0 -m "M3.0: M3 voices"
   git push origin M3.0
   ```

6. **Deployments.** Change the image tags in the deployment recipes from `M<n-1>-` to `M<n>-` and supply the key for the first start.

## Release a patch

1. Change the images, the recipes, or the runtime in a pull request. A runtime change needs a new encrypted runtime archive: in the private repository, create it from the merged commit and upload it to a `tts-runtime-<commit>` pre-release here, then update the `runtime` archive in the lock.

   ```bash
   commit=$(git rev-parse HEAD)
   bash runtime/deploy/archive-runtime.sh "$commit" |
     age -r age17a2433u2yl7d5pz34gu42jduasuvc53zk330kvpxpc97auf3npuqryq8u6 >catalina-runtime.tar.gz.age
   sha256sum catalina-runtime.tar.gz.age
   gh release create "tts-runtime-${commit:0:12}" catalina-runtime.tar.gz.age \
     --repo DF-wu/catalina-voice-lab-models --prerelease --title "Runtime ${commit:0:12} (encrypted)" \
     --notes "Encrypted service runtime of private commit $commit."
   ```

2. Run the [release checks](#release-checks), merge, and tag the next patch number, for example `M2.1`. Deployments receive it the next time they redeploy; a new archive is installed with the key from the stack environment, and the archives already in the volume are reused.

Patches normally come from `master`. To patch an older voice version after `master` has moved on, branch from its last tag, make the change, and tag the branch's commit; the workflow uses the lock named by the tag.

## Release checks

Run these before tagging, with the images built by `docker buildx build -f images/Dockerfile --target <gpu> --build-arg RELEASE=M<n> .` and the recipes in `deploy/` pointed at them.

1. CI passes on the pull request.
2. On each available GPU family (RTX 3080, Tesla P4, RX 570), start from an empty volume with the key. The container becomes healthy, and both voices synthesize Taiwanese Mandarin, English, and Japanese.
3. Restart without the key: the release is reused, and the container is healthy in under a minute. For a patch, also start it on a volume that has the previous release: only the changed archives are installed.
4. For a new voice version, the private repository's frozen evaluation also passes on the P4 in FP16.

Record the results in the pull request.

## What the workflows do

| Workflow | Trigger | Does |
| --- | --- | --- |
| [CI](.github/workflows/ci.yaml) | Pull request, push to `master` | Checks the locks and recipes, builds and smoke-tests the three images, and on `master` publishes `edge-<gpu>` |
| [Release](.github/workflows/release.yaml) | Tag `M<n>.<p>` | Builds and smoke-tests the images with `releases/M<n>.lock`, publishes `M<n>.<p>-<gpu>`, moves `M<n>-<gpu>` if this is the newest patch of `M<n>`, and creates the GitHub release |
