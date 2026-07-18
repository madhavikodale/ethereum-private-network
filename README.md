# Ethereum Private Network

A local 4-node Ethereum proof-of-stake/private network using Geth v1.15.11 on macOS/Linux.

## Prerequisites

- Geth v1.15.11
- curl
- macOS or Linux

## Project Structure

- `genesis.json` — network genesis configuration (chain ID 1515)
- `start-network.sh` — starts 4 Geth nodes and wires them together
- `stop-network.sh` — stops all running nodes
- `status.sh` — shows node PIDs, peer counts, and current block numbers
- `node1` ... `node4` — node data directories (keystores committed; databases ignored)

## Quick Start

```bash
cd ethereum-pos-network
./start-network.sh
./status.sh
./stop-network.sh
```

## Network Ports

| Node  | P2P Port | HTTP RPC Port |
|-------|----------|---------------|
| node1 | 30303    | 8545          |
| node2 | 30304    | 8546          |
| node3 | 30305    | 8547          |
| node4 | 30306    | 8548          |

## Notes

- The network uses static peer discovery via `admin_addPeer` over RPC, so no `bootnode` binary is required.
- Keystore passwords are stored locally in `node*/password.txt` (ignored by `.gitignore`). The default password used during setup is `password`.
- The genesis file includes `terminalTotalDifficulty: 0` to satisfy Geth v1.15.11.

## Accounts

Accounts are derived from the committed keystores. The default coinbase for each node is its first account.
