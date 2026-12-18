#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

api="${DOTIFY_API:-https://api.dotify.fun}"
resp=$(curl -fsSL "$api/version?with=builds")
if [ -z "$resp" ]; then
  echo "failed to fetch build list from $api" >&2
  exit 1
fi

# Dotify publishes per-platform versions and unversioned download URLs.
linux_version=$(jq -er '.builds[] | select(.id=="linux") | .version' <<<"$resp")
macos_version=$(jq -er '.builds[] | select(.id=="macos") | .version' <<<"$resp")

linux_url=$(jq -er '.builds[] | select(.id=="linux") | .builds[]
  | select((.url // "") | endswith(".AppImage")) | .url' <<<"$resp")
macos_arm_url=$(jq -er '.builds[] | select(.id=="macos") | .builds[]
  | select((.url // "") | endswith("Dotify-arm64.dmg")) | .url' <<<"$resp")

latest=$(printf '%s\n%s\n' "$linux_version" "$macos_version" | sort -V | tail -n1)
current=$(jq -r .version sources.json 2>/dev/null || echo none)

declare -A urls=(
  [x86_64-linux]="$linux_url"
  [aarch64-darwin]="$macos_arm_url"
)
order=(x86_64-linux aarch64-darwin)

# URLs are unversioned, so always verify hashes to catch rebuilds that keep
# the same version number.
json=$(jq -n --arg v "$latest" '{version: $v}')
for sys in "${order[@]}"; do
  url="${urls[$sys]}"
  hash=$(nix store prefetch-file --json "$url" | jq -r .hash)
  json=$(jq --arg s "$sys" --arg u "$url" --arg h "$hash" \
    '.[$s] = {url: $u, hash: $h}' <<<"$json")
done

if [ -f sources.json ] && diff -q <(jq -S . sources.json) <(jq -S . <<<"$json") >/dev/null; then
  echo "up to date: $current"
  exit 0
fi

jq . <<<"$json" > sources.json
echo "updated: $current -> $latest"
echo "version=$latest" >> "${GITHUB_OUTPUT:-/dev/null}"
