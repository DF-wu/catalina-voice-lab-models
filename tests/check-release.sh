#!/usr/bin/env bash
# Checks the release locks and the Compose recipes without downloading release assets:
#   bash tests/check-release.sh
# Every part must be a release asset of this repository whose SHA-256, as reported by the
# GitHub API, matches the lock. Needs an authenticated gh (GH_TOKEN in CI) and Docker Compose.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."

repo=DF-wu/catalina-voice-lab-models
declare -A digests=() loaded=()
status=0
for lock in releases/*.lock; do
  parts=0
  while read -r kind sha url _; do
    [[ $kind == part ]] || continue
    parts=$((parts + 1))
    if [[ ! $url =~ ^https://github\.com/$repo/releases/download/([^/]+)/([^/]+)$ ]]; then
      echo "$lock: not a release asset of $repo: $url" >&2
      status=1
      continue
    fi
    tag=${BASH_REMATCH[1]}
    name=${BASH_REMATCH[2]}
    if [[ -z ${loaded[$tag]:-} ]]; then
      while read -r asset digest; do
        digests[$tag/$asset]=$digest
      done < <(gh api "repos/$repo/releases/tags/$tag" --jq '.assets[] | "\(.name) \(.digest)"')
      loaded[$tag]=1
    fi
    if [[ ${digests[$tag/$name]:-} != "sha256:$sha" ]]; then
      echo "$lock: $tag/$name has ${digests[$tag/$name]:-no asset} on GitHub, not sha256:$sha" >&2
      status=1
    fi
  done <"$lock"
  echo "$lock: $parts parts checked"
done

for compose in deploy/compose*.yaml; do
  CATALINA_RX570_GID=${CATALINA_RX570_GID:-0} docker compose -f "$compose" config --quiet
  echo "$compose: valid"
done
exit "$status"
