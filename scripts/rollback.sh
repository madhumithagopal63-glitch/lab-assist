#!/usr/bin/env bash
set -Eeuo pipefail

if [[ $# -ne 2 ]]; then
  echo "Usage: sudo $0 <existing-version-build> <expected-zip-sha256>" >&2
  exit 64
fi
[[ $EUID -eq 0 ]] || { echo "Run as root through the approved VM Run Command." >&2; exit 77; }
RELEASE_ID="$1"; EXPECTED_SHA="$2"
[[ "$RELEASE_ID" =~ ^[0-9]+\.[0-9]+\.[0-9]+-[A-Za-z0-9._-]{1,120}$ ]] || { echo "Invalid release identity." >&2; exit 64; }
[[ "$EXPECTED_SHA" =~ ^[0-9a-f]{64}$ ]] || { echo "Expected a 64-character lowercase SHA-256." >&2; exit 64; }
ROOT=/opt/labassist
TARGET="$ROOT/releases/$RELEASE_ID"
[[ -d "$TARGET" && -f "$TARGET/.labassist-release.json" ]] || { echo "Retained release does not exist." >&2; exit 66; }
retained_zip="$ROOT/releases/.artifacts/$RELEASE_ID.zip"
[[ -f "$retained_zip" ]] || { echo "Exact retained ZIP is missing; refusing rollback." >&2; exit 66; }
printf '%s  %s\n' "$EXPECTED_SHA" "$retained_zip" | sha256sum --check --status || { echo "Retained ZIP checksum mismatch." >&2; exit 65; }
jq -e --arg version "${RELEASE_ID%%-*}" --arg build "${RELEASE_ID#*-}" --arg sha "$EXPECTED_SHA" \
  '.version == $version and .build == $build and .sha256 == $sha' "$TARGET/.labassist-release.json" >/dev/null ||
  { echo "Retained release identity/checksum mismatch." >&2; exit 65; }
target_version="$(jq -r '.version' "$TARGET/.labassist-release.json")"
target_build="$(jq -r '.build' "$TARGET/.labassist-release.json")"
target_commit="$(jq -r '.commit' "$TARGET/.labassist-release.json")"
[[ "$target_commit" =~ ^[0-9a-f]{7,40}$ ]] || { echo "Retained commit identity is invalid." >&2; exit 65; }

old=""
if [[ -L "$ROOT/current" ]]; then
  old="$(readlink -e "$ROOT/current")" || { echo "Active release symlink is broken; refusing rollback." >&2; exit 73; }
  [[ -d "$old" ]] || { echo "Active release target is not a directory." >&2; exit 73; }
fi
ln -sfn "$TARGET" "$ROOT/current.rollback"
mv -Tf "$ROOT/current.rollback" "$ROOT/current"
if ! systemctl reload nginx; then systemctl restart nginx; fi
if ! /usr/local/sbin/labassist-verify "$target_version" "$target_build" "$target_commit"; then
  if [[ -n "$old" && -d "$old" ]]; then
    ln -sfn "$old" "$ROOT/current.restore"
    mv -Tf "$ROOT/current.restore" "$ROOT/current"
    if ! systemctl reload nginx; then systemctl restart nginx; fi
    /usr/local/sbin/labassist-verify || { echo "RECOVERY_FAIL: prior active release was restored but is unhealthy." >&2; }
  else
    echo "RECOVERY_FAIL: no prior active release existed." >&2
  fi
  echo "ROLLBACK_FAIL: target health check failed; prior active link restored if it existed." >&2
  exit 1
fi
printf 'ROLLBACK_OK release=%s sha256=%s\n' "$RELEASE_ID" "$EXPECTED_SHA"
