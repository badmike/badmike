#!/usr/bin/env bash
# Rewrites the block between the "releases" markers in README.md with the
# five newest releases across the public repos of the listed owners.
# Usage: latest-releases.sh [README path]. Needs an authenticated `gh`.
set -euo pipefail

readme="${1:-README.md}"
owners=(b10cks coderscantina ravnmail)

query='query($login: String!) {
  repositoryOwner(login: $login) {
    repositories(first: 100, privacy: PUBLIC, isFork: false, orderBy: {field: PUSHED_AT, direction: DESC}) {
      nodes { name url latestRelease { tagName publishedAt url } }
    }
  }
}'

list=$(
  for owner in "${owners[@]}"; do
    gh api graphql -f query="$query" -f login="$owner" --jq '
      .data.repositoryOwner.repositories.nodes[]
      | select(.latestRelease != null)
      | [.latestRelease.publishedAt, .name, .latestRelease.tagName, .latestRelease.url, .url]
      | @tsv'
  done | sort -r | head -5 |
  while IFS=$'\t' read -r published name tag release_url repo_url; do
    printf -- '- **[%s](%s)** [%s](%s), %s\n' "$name" "$repo_url" "$tag" "$release_url" "${published%%T*}"
  done
)

[ -n "$list" ] || { echo "no releases found, README left as is" >&2; exit 1; }

LIST="$list" perl -0pi -e 's/(<!-- releases:start -->\n).*?(<!-- releases:end -->)/$1$ENV{LIST}\n$2/s' "$readme"
