#!/usr/bin/env bash
# Local CI: import, run the test suite, and boot the main scene for a few seconds.
# Runs on your machine, not on GitHub Actions. Usage: tools/check.sh [path-to-godot]
set -euo pipefail
GODOT="${1:-${GODOT:-godot}}"
cd "$(dirname "$0")/.."

echo "== import"
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true

echo "== tests"
set +e
tout=$("$GODOT" --headless --fixed-fps 60 --path . res://tests/test_runner.tscn 2>&1)
tcode=$?
set -e
echo "$tout" | grep -vE "^Godot Engine|^$"
if [ $tcode -ne 0 ] || echo "$tout" | grep -qE "SCRIPT ERROR|Parse Error"; then
  echo "tests failed (exit $tcode or script errors above)"; exit 1
fi

echo "== smoke: main menu, then solo playground"
out=$("$GODOT" --headless --path . --quit-after 180 2>&1 || true)
out+=$("$GODOT" --headless --path . --quit-after 300 -- --solo 2>&1 || true)
out+=$("$GODOT" --headless --path . --quit-after 300 -- --solo --level=dungeon 2>&1 || true)
if echo "$out" | grep -E "SCRIPT ERROR|Parse Error|ERROR:" ; then
  echo "smoke test found errors"; exit 1
fi
echo "all checks passed"
