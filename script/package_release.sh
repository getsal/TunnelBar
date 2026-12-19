#!/usr/bin/env bash
# Prepares an UNPUBLISHED local release artifact: dist/TunnelBar-0.1.0-macos-arm64.zip (+ .sha256).
# Nothing is uploaded or published. Requires TUNNEL_CLIENT_DIR (the official v0.0.23 darwin-arm64 folder).
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
: "${TUNNEL_CLIENT_DIR:?Set TUNNEL_CLIENT_DIR to the official tunnel-client v0.0.23 darwin-arm64 folder}"
./script/test.sh
./script/build_and_run.sh --build-only >/dev/null
APP="$ROOT_DIR/dist/TunnelBar.app"
/usr/bin/codesign --verify --strict "$APP"
( cd "$APP/Contents/Resources/tunnel-client" && shasum -a 256 -c SHA256SUMS --ignore-missing >/dev/null ) 2>/dev/null \
  || ( cd "$APP/Contents/Resources/tunnel-client" && for f in tunnel-client cloudflared; do
         want="$(awk -v n="$f" '$2==n {print $1}' SHA256SUMS)"; got="$(shasum -a 256 "$f" | awk '{print $1}')"
         [[ "$want" == "$got" ]] || { echo "Bundled $f differs from pinned checksum" >&2; exit 1; }; done )
OUT="$ROOT_DIR/dist/TunnelBar-0.1.0-macos-arm64.zip"
rm -f "$OUT" "$OUT.sha256"
/usr/bin/ditto -c -k --keepParent --noextattr --noqtn "$APP" "$OUT"
( cd dist && shasum -a 256 "$(basename "$OUT")" > "$(basename "$OUT").sha256" )
echo "Local artifact (not published): $OUT"; cat "$OUT.sha256"
