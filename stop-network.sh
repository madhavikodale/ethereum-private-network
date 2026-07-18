#!/bin/bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$PROJECT_DIR"

for NODE in node1 node2 node3 node4; do
  PIDFILE="logs/${NODE}.pid"
  if [[ -f "$PIDFILE" ]]; then
    PID=$(cat "$PIDFILE")
    if kill -0 "$PID" 2>/dev/null; then
      echo "Stopping ${NODE} (PID ${PID})..."
      kill "$PID" 2>/dev/null || true
    fi
    rm -f "$PIDFILE"
  fi
done

echo "All Geth nodes stopped."
