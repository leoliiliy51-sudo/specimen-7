#!/usr/bin/env bash
# Web build used by CI (and locally): boot pack + streamed content pack, gzip copies.
#   GODOT=godot tools/build_web.sh build/web
set -euo pipefail
OUT=${1:-build/web}
GODOT=${GODOT:-godot}
python3 tools/subset_fonts.py --in-place
python3 tools/web_split.py prepare
# the editor occasionally aborts during a cold headless import; a second pass succeeds
$GODOT --headless --path . --import || $GODOT --headless --path . --import
mkdir -p "$OUT"
NAME="content-$(git rev-parse --short HEAD 2>/dev/null || date +%s).pck"
for attempt in 1 2 3; do
  $GODOT --headless --path . --export-pack "WebContent" "$OUT/$NAME" && [ -s "$OUT/$NAME" ] && break
  echo "content export attempt $attempt failed, retrying"
done
python3 tools/web_split.py manifest "$OUT/$NAME"
for attempt in 1 2 3; do
  $GODOT --headless --path . --export-release "Web" "$OUT/index.html" && [ -s "$OUT/index.pck" ] && break
  echo "web export attempt $attempt failed, retrying"
done
[ -s "$OUT/index.pck" ]
# the HTML loading screen: Godot re-encodes the boot splash as a ~1 MB RGBA PNG;
# ship the 256-colour version instead (it is the first thing a player downloads)
cp assets/ui/boot_splash.png "$OUT/index.png"
# pre-compressed copies, inflated in the browser by the loader shim (tools/web/head_include.html)
gzip -9 -k -f "$OUT/index.wasm" "$OUT/index.pck"
ls -la "$OUT"
