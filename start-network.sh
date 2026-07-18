#!/bin/bash
set -euo pipefail

# Start a 4-node Geth PoW network on 127.0.0.1
# Uses static admin_addPeer instead of bootnode binary.

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$PROJECT_DIR"

ENODE1="enode://cd1180db99377927df310848fd7baf0639543b74b6d07c44946987f087a1b7d0177f0457895df8fb6d3300eb1a3dc232617964c978aad788b1aaf9418c63a544@127.0.0.1:30303"
ENODE2="enode://29ef95d1f2b6e07c1b211ab45b28a9c62a724e7349445b55436d5d009b3d80d4e76d863655ab69200de3d26839f59e0a59fea7fdc79ffeca39497ca56be54cf9@127.0.0.1:30304"
ENODE3="enode://df33be7c8f4d678e0e473be24354574dde65ec0d3ee516ea885055113f1505f205a9f6e232331a886a096dcff3ab885c39ede990cbe961dc401f3e3ddf13c0ab@127.0.0.1:30305"
ENODE4="enode://2f1850cc37494420d0a90844abaa15c8df6bc1cdc1d867b4c2c456f3351d66da750f318e925ab9166203a73864bffc6fd1ccd8a38f7bffdbbb4a530910611393@127.0.0.1:30306"

ALL_ENODES=($ENODE1 $ENODE2 $ENODE3 $ENODE4)
RPCPORTS=(8545 8546 8547 8548)
P2PPORTS=(30303 30304 30305 30306)

mkdir -p logs

extract_coinbase() {
  local NODE=$1
  local file
  file=$(ls -1 "${NODE}/keystore/" | grep -E '^UTC--' | head -1)
  echo "0x${file##*--}"
}

start_node() {
  local NODE=$1 PORT=$2 RPCPORT=$3
  local PIDFILE="logs/${NODE}.pid"
  local LOGFILE="logs/${NODE}.log"

  if [[ -f "$PIDFILE" ]] && kill -0 "$(cat "$PIDFILE")" 2>/dev/null; then
    echo "${NODE} already running (PID $(cat "$PIDFILE"))"
    return
  fi

  local COINBASE
  COINBASE=$(extract_coinbase "$NODE")

  echo "Starting ${NODE} (p2p=${PORT}, rpc=${RPCPORT}, coinbase=${COINBASE})..."
  nohup geth \
    --datadir "${NODE}" \
    --port "${PORT}" \
    --http \
    --http.addr 127.0.0.1 \
    --http.port "${RPCPORT}" \
    --http.api eth,net,web3,admin,txpool,debug \
    --http.corsdomain "*" \
    --http.vhosts "*" \
    --ws \
    --ws.addr 127.0.0.1 \
    --ws.port "$((RPCPORT + 1000))" \
    --ws.api eth,net,web3,admin,txpool,debug \
    --authrpc.port "$((RPCPORT + 2000))" \
    --networkid 1515 \
    --allow-insecure-unlock \
    --unlock 0 \
    --password "${NODE}/password.txt" \
    --mine \
    --miner.etherbase "${COINBASE}" \
    --maxpeers 10 \
    --snapshot=false \
    > "${LOGFILE}" 2>&1 &
echo $! > "${PIDFILE}"
}

start_node node1 30303 8545
start_node node2 30304 8546
start_node node3 30305 8547
start_node node4 30306 8548

echo ""
echo "Waiting for RPC endpoints to come up..."
for i in 0 1 2 3; do
  RPCPORT=${RPCPORTS[$i]}
  for _ in $(seq 1 30); do
    if curl -s -X POST http://127.0.0.1:${RPCPORT} \
      -H 'Content-Type: application/json' \
      -d '{"jsonrpc":"2.0","method":"net_peerCount","params":[],"id":1}' \
      | grep -q 'result'; then
      break
    fi
    sleep 0.2
  done
done

echo "Adding static peers via admin_addPeer..."
for i in 0 1 2 3; do
  RPCPORT=${RPCPORTS[$i]}
  for j in 0 1 2 3; do
    [[ $i -eq $j ]] && continue
    curl -s -X POST http://127.0.0.1:${RPCPORT} \
      -H 'Content-Type: application/json' \
      -d "{\"jsonrpc\":\"2.0\",\"method\":\"admin_addPeer\",\"params\":[\"${ALL_ENODES[$j]}\"],\"id\":1}" > /dev/null
  done
done

echo ""
echo "Geth network started. Use ./status.sh to check connectivity."
