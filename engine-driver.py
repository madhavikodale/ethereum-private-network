#!/usr/bin/env python3
import time, secrets, requests, sys, os
import jwt as pyjwt

JWT_FILE = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'jwtsecret')
EL_AUTH_RPCS = [
    'http://127.0.0.1:10545',
    'http://127.0.0.1:10546',
    'http://127.0.0.1:10547',
    'http://127.0.0.1:10548',
]

with open(JWT_FILE) as f:
    jwt_hex = f.read().strip()

# The jwtsecret file is a 64-char hex shared secret. Geth expects an HMAC-SHA256 JWT
# signed with the raw bytes of that secret. Construct a short-lived token.
JWT_KEY = bytes.fromhex(jwt_hex)

def make_jwt():
    return pyjwt.encode({'iat': int(time.time())}, JWT_KEY, algorithm='HS256')

def make_headers():
    return {'Content-Type': 'application/json', 'Authorization': f'Bearer {make_jwt()}'}

req_id = 1

def rpc(endpoint, method, params):
    global req_id
    payload = {'jsonrpc': '2.0', 'method': method, 'params': params, 'id': req_id}
    req_id += 1
    resp = requests.post(endpoint, headers=make_headers(), json=payload, timeout=30)
    resp.raise_for_status()
    data = resp.json()
    if 'error' in data:
        raise RuntimeError(f'{method} error: {data["error"]}')
    return data['result']

def wait_for_els():
    for _ in range(30):
        ready = True
        for endpoint in EL_AUTH_RPCS:
            try:
                rpc(endpoint, 'eth_getBlockByNumber', ['0x0', False])
            except Exception as e:
                ready = False
                print(f'waiting for {endpoint}: {e}', flush=True)
                break
        if ready:
            return
        time.sleep(1)
    raise RuntimeError('ELs not ready')

def produce_block():
    timestamp = int(time.time())
    prev_randao = '0x' + secrets.token_hex(32)
    parent_beacon_root = '0x' + secrets.token_hex(32)
    suggested_fee_recipient = '0x9864a6E08265267CD82fB7B139B19C228E8B49B5'
    withdrawals = []
    payload_attrs = {
        'timestamp': hex(timestamp),
        'prevRandao': prev_randao,
        'suggestedFeeRecipient': suggested_fee_recipient,
        'withdrawals': withdrawals,
        'parentBeaconBlockRoot': parent_beacon_root
    }

    head_block = rpc(EL_AUTH_RPCS[0], 'eth_getBlockByNumber', ['latest', False])
    head_hash = head_block['hash']

    fcu = rpc(EL_AUTH_RPCS[0], 'engine_forkchoiceUpdatedV3', [
        {'headBlockHash': head_hash, 'safeBlockHash': head_hash, 'finalizedBlockHash': head_hash},
        payload_attrs
    ])
    if fcu.get('payloadStatus', {}).get('status') != 'VALID':
        raise RuntimeError(f'forkchoiceUpdatedV3 status: {fcu}')
    payload_id = fcu.get('payloadId')
    if not payload_id:
        raise RuntimeError('no payloadId')

    get_payload = rpc(EL_AUTH_RPCS[0], 'engine_getPayloadV3', [payload_id])
    execution_payload = get_payload['executionPayload']
    block_hash = execution_payload['blockHash']
    block_number = int(execution_payload['blockNumber'], 16)

    for endpoint in EL_AUTH_RPCS:
        new_payload = rpc(endpoint, 'engine_newPayloadV3', [execution_payload, [], parent_beacon_root])
        if new_payload.get('status') != 'VALID':
            raise RuntimeError(f'newPayloadV3 on {endpoint} status: {new_payload}')
        fcu2 = rpc(endpoint, 'engine_forkchoiceUpdatedV3', [
            {'headBlockHash': block_hash, 'safeBlockHash': block_hash, 'finalizedBlockHash': head_hash},
            None
        ])
        if fcu2.get('payloadStatus', {}).get('status') != 'VALID':
            raise RuntimeError(f'forkchoiceUpdatedV3 on {endpoint} status: {fcu2}')

    print(f'Produced EL block {block_number} hash={block_hash}', flush=True)

def main():
    print('Engine driver starting; waiting for ELs...', flush=True)
    wait_for_els()
    print('All ELs ready. Producing blocks...', flush=True)
    while True:
        try:
            produce_block()
        except Exception as e:
            print('Block production error:', e, flush=True)
        time.sleep(6)

if __name__ == '__main__':
    try:
        main()
    except KeyboardInterrupt:
        sys.exit(0)
