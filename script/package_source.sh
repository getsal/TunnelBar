#!/usr/bin/env bash
# Creates a source distribution from the committed tree (no build output, no official binaries).
# Usage: script/package_source.sh [output-dir]   (default: dist/)
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
[[ -z "$(git status --porcelain)" ]] || { echo "Working tree is not clean; commit first." >&2; exit 1; }
OUT="${1:-$ROOT_DIR/dist}"; mkdir -p "$OUT"
SHA="$(git rev-parse HEAD)"
NAME="TunnelBar-0.1.0-source"
git archive --format=tar.gz --prefix="$NAME/" -o "$OUT/$NAME.tar.gz" HEAD
( cd "$OUT" && shasum -a 256 "$NAME.tar.gz" > "$NAME.tar.gz.sha256" )
echo "Source archive (not published): $OUT/$NAME.tar.gz  commit $SHA"; cat "$OUT/$NAME.tar.gz.sha256"
