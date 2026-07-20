#!/bin/bash
set -euo pipefail

# Start a 4-node Geth PoW network on 127.0.0.1
# Uses static admin_addPeer instead of bootnode binary.

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$PROJECT_DIR"

ENODE1="enode://7a9a2a52fcdcf35dc5deaf20464e8dd7ca0ec7f1a25b65f7e6e33ec77fdbafe158a8369264043167a59159c0c2a91913c2c0517cf66a1c0323388d1675d6b95d@127.0.0.1:30303"
ENODE2="enode://6439b7740df76b90146301f0cdd632c0a3452835920b2875a371b4a0867b0f92d01cc508d53bb4af2d36db0cf463ab82a92586f6509a7c24ef73cd9c3acf3dbb@127.0.0.1:30304"
ENODE3="enode://c658504c72eab81cb84fecc0eb551930f2726ccf9bbf73786be433d522d6d0160f02ad16d712e338b43df3b61fbb5cd35e3392c515ba8b3e686137278efba709@127.0.0.1:30305"
ENODE4="enode://4369092807fe653b5110a7486cd5ca8728eb3944820ba16f38c407089bf4e988afba0f26115a9ddd75181d3934687716a31be7da69de8d970e64c393fff1f492@127.0.0.1:30306"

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
