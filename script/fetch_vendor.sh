#!/bin/sh
# fetch_vendor.sh - checkout pinned vendored dependencies (macOS / Linux)
# glad is committed to the repo; everything else is fetched here.
# Idempotent: existing directories are left untouched.
set -eu

VENDOR_DIR="$(cd "$(dirname "$0")/../ext/dxruby_gl/vendor" && pwd)"

fetch() {
  url="$1"; dest="$2"; ref="$3"
  if [ -d "$VENDOR_DIR/$dest" ]; then
    echo "skip: $dest (already exists)"
    return 0
  fi
  echo "fetch: $dest ($ref)"
  # Shallow fetch of just the pinned ref (a full clone of miniaudio alone
  # is >100MB). Work in a temp dir so an interrupted fetch is not mistaken
  # for a finished one on the next run.
  tmp="$VENDOR_DIR/$dest.tmp"
  rm -rf "$tmp"
  git init --quiet "$tmp"
  git -C "$tmp" remote add origin "$url"
  git -C "$tmp" fetch --quiet --depth 1 origin "$ref"
  git -C "$tmp" checkout --quiet FETCH_HEAD
  git -C "$tmp" rev-parse HEAD
  mv "$tmp" "$VENDOR_DIR/$dest"
}

fetch "https://github.com/glfw/glfw.git" \
  "glfw-3.5.1" "3.5.1"
fetch "https://github.com/datenwolf/linmath.h.git" \
  "linmath" "3eef82841046507e16a0f6194a61cee2eadd34b3"
fetch "https://github.com/mackron/miniaudio.git" \
  "miniaudio-0.11.25" "0.11.25"
fetch "https://github.com/nothings/stb.git" \
  "stb-master" "2c980bb59875b0d32144a71867fbdebb2f77cd20"
fetch "https://github.com/btzy/nativefiledialog-extended.git" \
  "nativefiledialog-extended-1.3.0" "5381ddbf0b33d3b7b4c5679b0e796d77848a158d"

echo "done."
