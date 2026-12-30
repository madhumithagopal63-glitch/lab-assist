#!/usr/bin/env bash
set -Eeuo pipefail

EXPECTED_VERSION="${1:-}"
EXPECTED_BUILD="${2:-}"
EXPECTED_COMMIT="${3:-}"
BASE_URL="${BASE_URL:-http://127.0.0.1}"
SITE_DIR="${SITE_DIR:-/opt/labassist/current}"

fail() { printf 'VERIFY_FAIL: %s\n' "$*" >&2; exit 1; }
command -v curl >/dev/null || fail "curl is required"
command -v jq >/dev/null || fail "jq is required"
[[ -d "$SITE_DIR" ]] || fail "active site directory is missing: $SITE_DIR"
systemctl is-active --quiet nginx || fail "nginx is not active"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
for path in / /health.json /version.json; do
  status="$(curl --silent --show-error --output "$tmp/response" --write-out '%{http_code}' --max-time 10 "$BASE_URL$path")" || fail "request failed: $path"
  [[ "$status" == 200 ]] || fail "$path returned HTTP $status"
  case "$path" in
    /health.json) jq -e '.status == "ok" and .service == "labassist"' "$tmp/response" >/dev/null || fail "health JSON did not identify LabAssist as healthy" ;;
    /version.json)
      [[ -z "$EXPECTED_VERSION" ]] || [[ "$(jq -r '.version' "$tmp/response")" == "$EXPECTED_VERSION" ]] || fail "version mismatch"
      [[ -z "$EXPECTED_BUILD" ]] || [[ "$(jq -r '.build' "$tmp/response")" == "$EXPECTED_BUILD" ]] || fail "build ID mismatch"
      [[ -z "$EXPECTED_COMMIT" ]] || [[ "$(jq -r '.commit' "$tmp/response")" == "$EXPECTED_COMMIT" ]] || fail "commit SHA mismatch"
      ;;
    /) grep -q 'LabAssist' "$tmp/response" || fail "root page does not contain LabAssist" ;;
  esac
done

for asset in index.html styles.css tickets.js app.js health.json version.json favicon.svg; do
  [[ -s "$SITE_DIR/$asset" ]] || fail "required asset missing or empty: $asset"
done
printf 'VERIFY_OK version=%s build=%s commit=%s\n' \
  "$(jq -r '.version' "$SITE_DIR/version.json")" \
  "$(jq -r '.build' "$SITE_DIR/version.json")" \
  "$(jq -r '.commit' "$SITE_DIR/version.json")"
