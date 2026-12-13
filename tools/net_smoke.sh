#!/usr/bin/env bash
# Multi-process network test on localhost: 1 host + (N-1) clients, all headless.
# Usage: tools/net_smoke.sh [players=6] [path-to-godot]
set -uo pipefail
N="${1:-6}"
GODOT="${2:-${GODOT:-godot}}"
PORT=$((20000 + RANDOM % 20000))
cd "$(dirname "$0")/.."
LOG=$(mktemp -d)
"$GODOT" --headless --path . -- --host --port=$PORT --name=Host --scenario=throw --autostart=$N >"$LOG/host.log" 2>&1 &
HOST=$!
sleep 1
for i in $(seq 2 "$N"); do
  "$GODOT" --headless --path . -- --join=127.0.0.1 --port=$PORT --name=P$i --autoready --scenario=throw >"$LOG/p$i.log" 2>&1 &
done
wait $HOST
CODE=$?
sleep 1
grep -h "NETSMOKE" "$LOG"/*.log
if grep -hE "SCRIPT ERROR|Parse Error" "$LOG"/*.log; then CODE=1; fi
echo "logs: $LOG"
exit $CODE
