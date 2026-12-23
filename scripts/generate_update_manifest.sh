#!/bin/sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/dist-app/TrackballPad.app"
ZIP="$ROOT/dist-app/TrackballPad.app.zip"
MANIFEST="$ROOT/dist-app/latest.json"
PLIST="$ROOT/Resources/Info.plist"

if [ ! -d "$APP" ]; then
    echo "Error: $APP not found. Build the app first." >&2
    exit 1
fi

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$PLIST")"
rm -f "$ZIP"
/usr/bin/ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"
B64="$ROOT/dist-app/TrackballPad.app.zip.b64.txt"
rm -f "$B64"
python3 - "$ZIP" "$B64" << 'B64EOF'
import base64, sys
with open(sys.argv[1], "rb") as src, open(sys.argv[2], "wb") as dst:
    dst.write(base64.b64encode(src.read()))
B64EOF
SHA256="$(shasum -a 256 "$ZIP" | awk '{print $1}')"

GITCODE_URL="${GITCODE_ZIP_URL:-}"
GITHUB_URL="${GITHUB_ZIP_URL:-}"
NOTES_ZH="${UPDATE_NOTES_ZH:-}"
NOTES_EN="${UPDATE_NOTES_EN:-}"
RELEASE_PAGE="https://github.com/r7780120-art/TrackballPad/releases"

python3 - "$VERSION" "$SHA256" "$GITCODE_URL" "$GITHUB_URL" "$NOTES_ZH" "$NOTES_EN" "$RELEASE_PAGE" "$MANIFEST" << 'PYEOF'
import json, sys
version, sha256, gc_url, gh_url, notes_zh, notes_en, release_page, out_path = sys.argv[1:]
data = {
    "version": version,
    "sha256": sha256,
    "notes_zh": notes_zh,
    "notes_en": notes_en,
    "gitcode_url": gc_url,
    "github_url": gh_url,
    "release_page": release_page,
}
with open(out_path, "w", encoding="utf-8") as f:
    json.dump(data, f, ensure_ascii=False, indent=2)
    f.write("\n")
PYEOF

echo "Generated: $ZIP"
echo "Generated: $MANIFEST (version=$VERSION, sha256=$SHA256)"
