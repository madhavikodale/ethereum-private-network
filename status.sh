#!/bin/bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$PROJECT_DIR"

printf "%-8s %-8s %-8s %-10s %-10s %s\n" NODE PID RPCPORT P2PPORT PEERS BLOCK

for i in 1 2 3 4; do
  NODE="node${i}"
  PORT=$((30302 + i))
  RPCPORT=$((8544 + i))
  PIDFILE="logs/${NODE}.pid"

  if [[ -f "$PIDFILE" ]] && kill -0 "$(cat "$PIDFILE")" 2>/dev/null; then
    PID=$(cat "$PIDFILE")
    PEERS=$(curl -s -X POST http://127.0.0.1:${RPCPORT} \
      -H 'Content-Type: application/json' \
      -d '{"jsonrpc":"2.0","method":"net_peerCount","params":[],"id":1}' 2>/dev/null | sed -n 's/.*"result":"\([^"]*\)".*/\1/p')
    BLOCK=$(curl -s -X POST http://127.0.0.1:${RPCPORT} \
      -H 'Content-Type: application/json' \
      -d '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}' 2>/dev/null | sed -n 's/.*"result":"\([^"]*\)".*/\1/p')
    [[ -z "$PEERS" ]] && PEERS="N/A"
    [[ -z "$BLOCK" ]] && BLOCK="N/A"
    printf "%-8s %-8s %-8s %-10s %-10s %s\n" "$NODE" "$PID" "$RPCPORT" "$PORT" "$PEERS" "$BLOCK"
  else
    printf "%-8s %-8s %-8s %-10s %-10s %s\n" "$NODE" "stopped" "$RPCPORT" "$PORT" "" ""
  fi
done

echo ""
echo "Peer details:"
for i in 1 2 3 4; do
  RPCPORT=$((8544 + i))
  echo "--- node${i} ---"
  curl -s -X POST http://127.0.0.1:${RPCPORT} \
    -H 'Content-Type: application/json' \
    -d '{"jsonrpc":"2.0","method":"admin_peers","params":[],"id":1}' 2>/dev/null | \
    sed -n 's/.*"remoteAddress":"\([^"]*\)".*/  \1/p' || true
done
