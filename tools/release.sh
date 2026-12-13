#!/usr/bin/env bash
# Local release build (plan Phase 11). Runs on your machine, never on GitHub Actions.
#   tools/release.sh            # checks, then a .pck plus Windows and Linux builds
#   tools/release.sh --pack     # checks, then only the platform-independent .pck
#   tools/release.sh --no-check # skip tools/check.sh
# Full Windows/Linux executables need Godot's export templates for this exact Godot
# version (Editor > Manage Export Templates, or unzip the .tpz into
# ~/.local/share/godot/export_templates/<version>/). Without them you still get the .pck,
# which runs with any matching Godot binary: godot --main-pack PartyDungeon.pck
set -euo pipefail
GODOT="${GODOT:-godot}"
cd "$(dirname "$0")/.."
VERSION=$(grep -E '^config/version=' project.godot | cut -d'"' -f2)
OUT="build/$VERSION"
PACK_ONLY=0
CHECK=1
for a in "$@"; do
  case "$a" in
    --pack) PACK_ONLY=1 ;;
    --no-check) CHECK=0 ;;
  esac
done

if [ $CHECK -eq 1 ]; then
  tools/check.sh "$GODOT"
fi

mkdir -p "$OUT/windows" "$OUT/linux"
echo "== pack ($VERSION)"
"$GODOT" --headless --path . --export-pack "Linux" "$OUT/PartyDungeon.pck" >/dev/null 2>&1
test -s "$OUT/PartyDungeon.pck"

echo "== pack smoke: boot the exported pack into a solo dungeon"
tmp=$(mktemp -d)
smoke=$(cd "$tmp" && "$GODOT" --headless --main-pack "$OLDPWD/$OUT/PartyDungeon.pck" --quit-after 300 -- --solo --level=dungeon 2>&1 || true)
rm -rf "$tmp"
if echo "$smoke" | grep -E "SCRIPT ERROR|Parse Error|ERROR:"; then
  echo "the exported pack has errors"; exit 1
fi

if [ $PACK_ONLY -eq 0 ]; then
  for preset in "Windows Desktop:windows/PartyDungeon.exe" "Linux:linux/PartyDungeon.x86_64"; do
    name="${preset%%:*}"; file="${preset#*:}"
    echo "== export $name"
    "$GODOT" --headless --path . --export-release "$name" "$OUT/$file" >"$OUT/export-$(basename "$file").log" 2>&1 || true
    if [ -s "$OUT/$file" ]; then
      echo "   ok: $OUT/$file"
    elif grep -q "No export template found" "$OUT/export-$(basename "$file").log"; then
      echo "   skipped: export templates for this Godot version aren't installed"
    else
      echo "   FAILED, see $OUT/export-$(basename "$file").log"; exit 1
    fi
  done
fi
echo "builds in $OUT/"
ls -la "$OUT" "$OUT"/windows "$OUT"/linux 2>/dev/null || true
