#!/usr/bin/env bash
set -euo pipefail

output() {
  if [ -n "${GITHUB_OUTPUT:-}" ]; then
    echo "$1=$2" >>"$GITHUB_OUTPUT"
  else
    echo "$1=$2"
  fi
}
log() { echo "==> $*" >&2; }
warn() { echo "::warning::$*" >&2; }
err() { echo "::error::$*" >&2; }
fail() {
  err "$2"
  output "updated" "false"
  output "error_type" "$1"
  exit 1
}

config=.github/update.json
package=$(jq -r '.package' "$config")
feed=$(jq -r '.upstream.url' "$config")
package_file=$(jq -r '.packageFile' "$config")
output "package_name" "$package"
output "upstream_url" "$feed"

current=$(sed -n 's/^  version = "\([^"]*\)";$/\1/p' "$package_file")
current_hash=$(sed -n 's/^ *hash = "\(sha256-[^"]*\)";$/\1/p' "$package_file")
if [ -z "$current" ] || [ -z "$current_hash" ] || [ "$(wc -l <<<"$current")" -ne 1 ] || [ "$(wc -l <<<"$current_hash")" -ne 1 ]; then
  fail "version-read" "$package_file must hold exactly one version literal and one source hash"
fi
output "old_version" "$current"
log "pinned: $current"

body=$(mktemp)
trap 'rm -f "$body"' EXIT
if ! status=$(curl -sS --retry 3 --retry-all-errors -o "$body" -w '%{http_code}' "$feed"); then
  warn "could not reach $feed"
  output "updated" "false"
  exit 2
fi
case "$status" in
200) ;;
403 | 429 | 5??)
  warn "$feed answered HTTP $status"
  output "updated" "false"
  exit 2
  ;;
*) fail "upstream-feed" "$feed answered HTTP $status" ;;
esac

latest=$(tr -d '\r' <"$body" | sed -n 's/^version: *//p')
if ! [[ "$latest" =~ ^[0-9]+(\.[0-9]+)+$ ]]; then
  fail "version-read" "$feed holds no single release version, read: '$latest'"
fi
if [ "$latest" = "$current" ]; then
  log "up to date"
  output "updated" "false"
  exit 0
fi
if [ "$(printf '%s\n%s\n' "$current" "$latest" | sort -V | tail -n 1)" != "$latest" ]; then
  fail "version-regression" "$feed names $latest, older than the pinned $current"
fi
output "new_version" "$latest"
log "update: $current -> $latest"

dummy="sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="
sed -i "s|^  version = \"$current\";\$|  version = \"$latest\";|; s|hash = \"$current_hash\";|hash = \"$dummy\";|" "$package_file"
set +e
build=$(nix build .#default --no-link 2>&1)
set -e
new_hash=$(sed -n 's/^ *got: *\(sha256-[^ ]*\)$/\1/p' <<<"$build")
if [ -z "$new_hash" ]; then
  printf '%s\n' "$build" | tail -n 40 >&2
  if grep -q -E 'curl: \(22\) The requested URL returned error: 40[34]' <<<"$build"; then
    warn "the Linux AppImage of $latest is not published yet"
    output "updated" "false"
    exit 2
  fi
  fail "hash-extraction" "the AppImage of $latest gave no hash; the build output is above"
fi
sed -i "s|hash = \"$dummy\";|hash = \"$new_hash\";|" "$package_file"
log "hash: $new_hash"

if ! nix flake check --no-eval-cache --print-build-logs; then
  fail "build-error" "the checks fail at $latest"
fi
output "updated" "true"
log "verified: $current -> $latest"
