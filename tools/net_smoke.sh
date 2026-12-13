#!/usr/bin/env bash
# Multi-process network test on localhost: 1 host + (N-1) clients, all headless.
# Usage: tools/net_smoke.sh [players=6] [scenario=throw|dungeon|match|eggs|full|voice] [path-to-godot]
set -uo pipefail
N="${1:-6}"
SCEN="${2:-throw}"
GODOT="${3:-${GODOT:-godot}}"
PORT=$((20000 + RANDOM % 20000))
cd "$(dirname "$0")/.."
LOG=$(mktemp -d)
"$GODOT" --headless --path . -- --host --port=$PORT --name=Host --scenario=$SCEN --autostart=$N --quick >"$LOG/host.log" 2>&1 &
HOST=$!
sleep 1
for i in $(seq 2 "$N"); do
  EXTRA=""
  if { [ "$SCEN" = "match" ] || [ "$SCEN" = "eggs" ] || [ "$SCEN" = "full" ] || [ "$SCEN" = "voice" ]; } && [ "$i" = "2" ]; then EXTRA="--boss"; fi
  if [ "$SCEN" = "full" ]; then EXTRA="$EXTRA --bot"; fi
  "$GODOT" --headless --path . -- --join=127.0.0.1 --port=$PORT --name=P$i --autoready --quick --scenario=$SCEN $EXTRA >"$LOG/p$i.log" 2>&1 &
done
wait $HOST
CODE=$?
sleep 1
grep -h "NETSMOKE" "$LOG"/*.log
if grep -hE "SCRIPT ERROR|Parse Error" "$LOG"/*.log; then CODE=1; fi
echo "logs: $LOG"
exit $CODE
