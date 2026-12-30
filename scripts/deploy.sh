#!/usr/bin/env bash
set -Eeuo pipefail

usage() {
  echo "Usage: sudo $0 <storage-account> <container> <zip-blob> <checksum-blob> <expected-version> <expected-build> <expected-commit> <uami-client-id>" >&2
  exit 64
}
[[ $# -eq 8 ]] || usage
ACCOUNT="$1"; CONTAINER="$2"; ZIP_BLOB="$3"; SUM_BLOB="$4"
VERSION="$5"; BUILD="$6"; COMMIT="$7"; UAMI_CLIENT_ID="$8"
[[ $EUID -eq 0 ]] || { echo "Run this script as root (for example via Azure VM Run Command)." >&2; exit 77; }
for value in "$ACCOUNT" "$CONTAINER" "$ZIP_BLOB" "$SUM_BLOB" "$VERSION" "$BUILD" "$COMMIT" "$UAMI_CLIENT_ID"; do
  [[ -n "$value" ]] || usage
done
[[ "$ZIP_BLOB" != */* ]] || { echo "Blob argument must be a single exact blob name." >&2; exit 64; }
[[ "$SUM_BLOB" != */* ]] || { echo "Checksum argument must be a single exact blob name." >&2; exit 64; }
[[ "$ACCOUNT" =~ ^[a-z0-9]{3,24}$ ]] || { echo "Invalid Azure storage account name." >&2; exit 64; }
[[ "$CONTAINER" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ && ${#CONTAINER} -ge 3 && ${#CONTAINER} -le 63 ]] || { echo "Invalid Azure blob container name." >&2; exit 64; }
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Invalid semantic version." >&2; exit 64; }
[[ "$BUILD" =~ ^[A-Za-z0-9._-]{1,120}$ ]] || { echo "Invalid build ID." >&2; exit 64; }
[[ "$COMMIT" =~ ^[0-9a-f]{7,40}$ ]] || { echo "Invalid commit SHA." >&2; exit 64; }
[[ "$UAMI_CLIENT_ID" =~ ^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$ ]] || { echo "Invalid managed identity client ID." >&2; exit 64; }
[[ "$ZIP_BLOB" == "labassist-${VERSION}-${BUILD}.zip" && "$SUM_BLOB" == "${ZIP_BLOB}.sha256" ]] || { echo "Blob names do not match the exact version/build release identity." >&2; exit 64; }

ROOT=/opt/labassist
RELEASES="$ROOT/releases"
ARTIFACTS="$RELEASES/.artifacts"
mkdir -p "$RELEASES" "$ARTIFACTS"
work="$(mktemp -d "$ROOT/.deploy.XXXXXX")"
trap 'rm -rf "$work"' EXIT

command -v cloud-init >/dev/null || { echo "cloud-init is required to verify VM bootstrap completion." >&2; exit 69; }
cloud-init status --wait
az login --identity --client-id "$UAMI_CLIENT_ID" --output none
az storage blob download --auth-mode login --account-name "$ACCOUNT" --container-name "$CONTAINER" \
  --name "$ZIP_BLOB" --file "$work/release.zip" --only-show-errors --output none
az storage blob download --auth-mode login --account-name "$ACCOUNT" --container-name "$CONTAINER" \
  --name "$SUM_BLOB" --file "$work/release.zip.sha256" --only-show-errors --output none

read -r expected_hash checksum_name < "$work/release.zip.sha256"
[[ "$expected_hash" =~ ^[0-9a-f]{64}$ ]] || { echo "Malformed SHA-256 checksum file." >&2; exit 65; }
[[ "$checksum_name" == "$ZIP_BLOB" ]] || { echo "Checksum file does not identify the exact requested ZIP blob." >&2; exit 65; }
printf '%s  %s\n' "$expected_hash" "$work/release.zip" | sha256sum --check --status || { echo "Artifact checksum mismatch." >&2; exit 65; }
retained_zip="$ARTIFACTS/${VERSION}-${BUILD}.zip"
retained_sum="$ARTIFACTS/${VERSION}-${BUILD}.sha256"
if [[ -e "$retained_zip" || -e "$retained_sum" ]]; then
  [[ -f "$retained_zip" && -f "$retained_sum" ]] || { echo "Incomplete retained artifact pair." >&2; exit 73; }
  printf '%s  %s\n' "$expected_hash" "$retained_zip" | sha256sum --check --status || { echo "Existing artifact identity differs; refusing overwrite." >&2; exit 73; }
else
  install -m 0644 "$work/release.zip" "$retained_zip"
  install -m 0644 "$work/release.zip.sha256" "$retained_sum"
fi

# Reject absolute paths, parent traversal, and symlinks before extracting.
python3 - "$work/release.zip" <<'PY'
import pathlib, sys, zipfile
archive = zipfile.ZipFile(sys.argv[1])
members = archive.infolist()
if not members:
    raise SystemExit("Empty release archive.")
if sum(member.file_size for member in members) > 50 * 1024 * 1024:
    raise SystemExit("Release archive expands beyond the 50 MiB safety limit.")
if archive.testzip() is not None:
    raise SystemExit("Release archive CRC check failed.")
for member in members:
    path = pathlib.PurePosixPath(member.filename)
    if path.is_absolute() or pathlib.PureWindowsPath(member.filename).is_absolute() or "\\" in member.filename or ".." in path.parts or not path.parts:
        raise SystemExit(f"Unsafe archive path: {member.filename}")
    if (member.external_attr >> 16) & 0o170000 == 0o120000:
        raise SystemExit(f"Symlinks are not allowed in release archive: {member.filename}")
PY

release_id="${VERSION}-${BUILD}"
release_dir="$RELEASES/$release_id"
if [[ -e "$release_dir" ]]; then
  [[ -f "$release_dir/.labassist-release.json" ]] || { echo "Existing release directory has no identity record." >&2; exit 73; }
  jq -e --arg version "$VERSION" --arg build "$BUILD" --arg commit "$COMMIT" --arg sha "$expected_hash" \
    '.version == $version and .build == $build and .commit == $commit and .sha256 == $sha' \
    "$release_dir/.labassist-release.json" >/dev/null || { echo "Refusing to overwrite a different release." >&2; exit 73; }
else
  mkdir "$work/unpacked"
  unzip -q "$work/release.zip" -d "$work/unpacked"
  for asset in index.html styles.css tickets.js app.js health.json version.json favicon.svg; do
    [[ -s "$work/unpacked/$asset" ]] || { echo "Archive is missing required root asset: $asset" >&2; exit 65; }
  done
  jq -e --arg version "$VERSION" --arg build "$BUILD" --arg commit "$COMMIT" \
    '.version == $version and .build == $build and .commit == $commit' "$work/unpacked/version.json" >/dev/null ||
    { echo "Artifact metadata does not match the requested release identity." >&2; exit 65; }
  jq -n --arg version "$VERSION" --arg build "$BUILD" --arg commit "$COMMIT" --arg sha "$expected_hash" \
    '{version:$version,build:$build,commit:$commit,sha256:$sha}' > "$work/unpacked/.labassist-release.json"
  chmod -R a+rX "$work/unpacked"
  mv "$work/unpacked" "$release_dir"
fi

mkdir -p "$ROOT"
previous=""
if [[ -L "$ROOT/current" ]]; then
  previous="$(readlink -e "$ROOT/current")" || { echo "Active release symlink is broken; refusing deployment." >&2; exit 73; }
  [[ -d "$previous" ]] || { echo "Active release target is not a directory." >&2; exit 73; }
fi
if [[ -n "$previous" && "$previous" != "$release_dir" ]]; then
  ln -sfn "$previous" "$ROOT/previous.new"
  mv -Tf "$ROOT/previous.new" "$ROOT/previous"
fi
ln -sfn "$release_dir" "$ROOT/current.new"
mv -Tf "$ROOT/current.new" "$ROOT/current"

if ! /usr/local/sbin/labassist-verify "$VERSION" "$BUILD" "$COMMIT"; then
  if [[ -n "$previous" && -d "$previous" ]]; then
    ln -sfn "$previous" "$ROOT/current.rollback"
    mv -Tf "$ROOT/current.rollback" "$ROOT/current"
    if ! systemctl reload nginx; then systemctl restart nginx; fi
    /usr/local/sbin/labassist-verify || { echo "RECOVERY_FAIL: previous release was restored but failed health verification." >&2; }
  else
    echo "RECOVERY_FAIL: no previous release exists to restore." >&2
  fi
  echo "DEPLOY_FAIL: application smoke test failed; previous release restoration attempted." >&2
  exit 1
fi
if ! systemctl reload nginx; then systemctl restart nginx; fi
/usr/local/sbin/labassist-verify "$VERSION" "$BUILD" "$COMMIT"
printf 'DEPLOY_OK version=%s build=%s commit=%s sha256=%s\n' "$VERSION" "$BUILD" "$COMMIT" "$expected_hash"
