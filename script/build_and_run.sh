#!/usr/bin/env bash
set -euo pipefail
MODE="${1:-run}"
APP_NAME=TunnelBar
BUNDLE_ID=foo.suzuki.TunnelBar
MIN_SYSTEM_VERSION=14.0
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
if [[ "$(uname -s)" != Darwin ]]; then
  echo "TunnelBar requires macOS 14+ and Xcode or Swift toolchain." >&2; exit 1
fi
# Quit only TunnelBar gracefully. Never kill tunnel-client by name.
if [[ "$MODE" != --build-only ]] && pgrep -x "$APP_NAME" >/dev/null; then
  /usr/bin/osascript -e 'tell application id "foo.suzuki.TunnelBar" to quit'
  for _ in {1..20}; do pgrep -x "$APP_NAME" >/dev/null || break; sleep .25; done
  if pgrep -x "$APP_NAME" >/dev/null; then echo "Quit TunnelBar manually first."; exit 1; fi
fi
swift build
BUILD_BINARY="$(swift build --show-bin-path)/$APP_NAME"
APP_BUNDLE="$ROOT_DIR/dist/$APP_NAME.app"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
cp "$BUILD_BINARY" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
chmod +x "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
# Bundle the pinned official tunnel-client v0.0.23 (darwin-arm64). Source: TUNNEL_CLIENT_DIR (read-only).
VENDOR="$ROOT_DIR/Vendor/tunnel-client"
RESOURCE_BUNDLE=TunnelBar_TunnelBar.bundle
mkdir -p "$APP_BUNDLE/Contents/Resources"
/usr/bin/ditto "$(dirname "$BUILD_BINARY")/$RESOURCE_BUNDLE" "$APP_BUNDLE/Contents/Resources/$RESOURCE_BUNDLE"
DEST="$APP_BUNDLE/Contents/Resources/tunnel-client"
rm -rf "$DEST"; mkdir -p "$DEST"
if [[ -n "${TUNNEL_CLIENT_DIR:-}" ]]; then
  [[ "$(uname -m)" == arm64 ]] || { echo "Bundled client is darwin-arm64 only." >&2; exit 1; }
  for f in tunnel-client cloudflared; do
    [[ -f "$TUNNEL_CLIENT_DIR/$f" ]] || { echo "Missing $TUNNEL_CLIENT_DIR/$f" >&2; exit 1; }
    expected="$(awk -v n="$f" '$2==n {print $1}' "$VENDOR/SHA256SUMS")"
    actual="$(shasum -a 256 "$TUNNEL_CLIENT_DIR/$f" | awk '{print $1}')"
    [[ -n "$expected" && "$expected" == "$actual" ]] || { echo "Checksum mismatch for $f (not the pinned official v0.0.23)." >&2; exit 1; }
    /usr/bin/ditto --noqtn --noextattr "$TUNNEL_CLIENT_DIR/$f" "$DEST/$f"
    chmod 755 "$DEST/$f"
  done
else
  echo "TUNNEL_CLIENT_DIR not set: building WITHOUT the bundled client (profiles must use an external client path)." >&2
fi
for f in LICENSE NOTICE cloudflared-manifest.json tunnel-client-v0.0.23-darwin-arm64-licenses.txt tunnel-client-v0.0.23-darwin-arm64.spdx.json SHA256SUMS; do
  cp "$VENDOR/$f" "$DEST/$f"
done
cp "$ROOT_DIR/THIRD_PARTY_NOTICES.md" "$APP_BUNDLE/Contents/Resources/"
chmod 644 "$DEST"/*.txt "$DEST"/*.json "$DEST"/LICENSE "$DEST"/NOTICE "$DEST"/SHA256SUMS
/usr/bin/xattr -cr "$DEST"
cat > "$APP_BUNDLE/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>$APP_NAME</string>
<key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
<key>CFBundleName</key><string>$APP_NAME</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>$MIN_SYSTEM_VERSION</string>
<key>NSPrincipalClass</key><string>NSApplication</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
# Sign only the app; the official binaries keep their original bytes (verified at runtime by SHA-256).
/usr/bin/codesign --force --sign - "$APP_BUNDLE"
case "$MODE" in
  run) /usr/bin/open -n "$APP_BUNDLE" ;;
  --debug) /usr/bin/open -n "$APP_BUNDLE"; lldb -n "$APP_NAME" ;;
  --logs|--telemetry) /usr/bin/open -n "$APP_BUNDLE"; /usr/bin/log stream --info --style compact --predicate "process == \"$APP_NAME\"" ;;
  --verify) /usr/bin/open -n "$APP_BUNDLE"; sleep 2; pgrep -x "$APP_NAME" ;;
  --build-only) echo "$APP_BUNDLE" ;;
  *) echo "Usage: $0 [run|--verify|--debug|--logs|--telemetry|--build-only]"; exit 2 ;;
esac
