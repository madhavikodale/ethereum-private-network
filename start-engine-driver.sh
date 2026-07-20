#!/bin/bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"

python3 engine-driver.py > logs/engine-driver.log 2>&1 &
echo $! > logs/engine-driver.pid

echo "Engine driver started (PID $(cat logs/engine-driver.pid))."
echo "Logs: logs/engine-driver.log"
