#!/bin/bash
set -euo pipefail

# Start a 4-node Geth execution-layer network on 127.0.0.1.
# This network is post-merge (PoS); a consensus client or engine driver is
# required to produce blocks. Use ./start-engine-driver.sh to drive block
# production after the execution layer is up.

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$PROJECT_DIR"

ENODE1="enode://ce4fe4e1de261b23321440304bd6fafa2f4f00ff401d5af2f751e1fab6bd86f64fcd3bb4aeff42352acf93a74730d24f2c856736ba9a67a44024d227a65cfb7f@127.0.0.1:30303"
ENODE2="enode://73933704cee5d643ff1afe6aeecccf6449dc1dc923745672d0ae20a66bc8558b563484589afb8ccd7211c9f73efe797ec487ab656716b686f37e0c954c1a1fed@127.0.0.1:30304"
ENODE3="enode://6c2b3219c0964bcc319c52186b18320caa142b4ee49a01fd3c976253c54fee59ce899e8870d6148ae9fe0a9d8aae779588f3096bd7bde47fb1f3d6eab8afdc2e@127.0.0.1:30305"
ENODE4="enode://cfbd3180e139142a796d1745c71b20bec07db00c3478c8d62bfa1e7e9f64de82780222ac6e100e40c602b10796bf41ea1d11fec456d01f8b4e2698f0ee4a7070@127.0.0.1:30306"

ALL_ENODES=($ENODE1 $ENODE2 $ENODE3 $ENODE4)
RPCPORTS=(8545 8546 8547 8548)
P2PPORTS=(30303 30304 30305 30306)
JWTSECRET="${PROJECT_DIR}/jwtsecret"

mkdir -p logs

start_node() {
  local NODE=$1 PORT=$2 RPCPORT=$3
  local PIDFILE="logs/${NODE}.pid"
  local LOGFILE="logs/${NODE}.log"

  if [[ -f "$PIDFILE" ]] && kill -0 "$(cat "$PIDFILE")" 2>/dev/null; then
    echo "${NODE} already running (PID $(cat "$PIDFILE"))"
    return
  fi

  echo "Starting ${NODE} (p2p=${PORT}, rpc=${RPCPORT})..."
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
    --authrpc.addr 127.0.0.1 \
    --authrpc.port "$((RPCPORT + 2000))" \
    --authrpc.vhosts "*" \
    --authrpc.jwtsecret "${JWTSECRET}" \
    --networkid 1515 \
    --syncmode full \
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
echo "Geth execution-layer network started. Use ./status.sh to check connectivity."
echo "Next: start the consensus layer with ./start-engine-driver.sh"
