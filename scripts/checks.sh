#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
log=$(mktemp "${TMPDIR:-/tmp}/checks.XXXXXX")
trap 'rm -f "$log"' EXIT

step() {
  local name=$1 began=$SECONDS rc=0
  shift
  "$@" >"$log" 2>&1 </dev/null || rc=$?
  if [ "$rc" -eq 0 ]; then
    grep -i '^warning' "$log" || true
    echo "ok    $((SECONDS - began))s  $name"
    return 0
  fi
  cat "$log"
  echo "FAIL  $((SECONDS - began))s  $name: $*"
  [ "$rc" -ne 127 ] || exit 2
  exit 1
}

cli=$(sed -n 's|.*@anthropic-ai/claude-code@\([0-9][0-9.]*\).*|\1|p' .github/workflows/ci.yml)
if [ -z "$cli" ] || ! command -v npx >/dev/null; then
  echo "checks: needs npx and the CLI version pinned in .github/workflows/ci.yml" >&2
  exit 2
fi
claude=(npx --yes "@anthropic-ai/claude-code@$cli")

step validate node scripts/validate-plugin.mjs
step tool-routing node scripts/check-tool-routing.mjs
step marketplace-manifest "${claude[@]}" plugin validate ./ --strict
step plugin-manifest "${claude[@]}" plugin validate .claude-plugin/plugin.json --strict
echo "passed in ${SECONDS}s"
