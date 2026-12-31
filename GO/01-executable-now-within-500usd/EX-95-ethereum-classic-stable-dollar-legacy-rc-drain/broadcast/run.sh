#!/usr/bin/env bash
# EX-95 Ethereum Classic Stable Dollar legacy zero-supply RC drain — guarded launcher.
# Chain id 61 (Ethereum Classic). Default = DRY-RUN simulation (no broadcast).
# Live broadcast requires: --broadcast AND CONFIRM_BROADCAST=YES AND PRIVATE_KEY/RPC_URL env.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [[ "${1:-}" == "--broadcast" ]]; then MODE="broadcast"; shift || true; fi
if [[ "${1:-}" == "--dry-run" ]]; then shift || true; fi

if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: live broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 2; }
fi
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env var required (never commit it)" >&2; exit 2; }
[[ -n "${RPC_URL:-}" ]] || { echo "ABORT: RPC_URL env var required (set to an Ethereum Classic chain-id 61 RPC, e.g. https://etc.etcdesktop.com)" >&2; exit 2; }

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "61" ]] || { echo "ABORT: RPC_URL chain id is $CHAIN_ID, expected 61 (Ethereum Classic). NOTE: workspace .env RPC_URL is Ethereum mainnet; export RPC_URL=<ETC RPC>." >&2; exit 2; }

D1=0x621e39a1A4e64f6C3279e55d6EAc97B7Ee8A37b5
D2=0xC45C9E450a1Cbe0A9EF675A8d1a0aDd454E5e6FD
D3=0x0699c23A6CAB375DA8368702372f5EC005371Ee0
D4=0x5F510FBB62F4c5b9edcA9fD86cF47eF43207ed6A
D5=0x44336c9E7376293fACe767Dc8E85910BeE71C792
D6=0x847CceD1eF8Dde95FaB8Eb11B281aAA23Dd014D6
SUM=0
for a in "$D1" "$D2" "$D3" "$D4" "$D5" "$D6"; do
  B="$(cast balance "$a" --rpc-url "$RPC_URL")"
  echo "target $a balance_wei=$B"
  SUM=$((SUM + B))
done
[[ "$SUM" -gt 2900000000000000000 ]] || { echo "ABORT: total legacy reserve $SUM wei <= 2.9 ETC (already drained/changed)" >&2; exit 2; }

SIGNER="$(cast wallet address --private-key "$PRIVATE_KEY")"
BAL="$(cast balance "$SIGNER" --rpc-url "$RPC_URL")"
echo "Preflight OK: chain=$CHAIN_ID signer=$SIGNER balance_wei=$BAL targets_sum_wei=$SUM"
if [[ "$MODE" == "broadcast" ]]; then
  [[ "$BAL" -ge 20000000000000000 ]] || { echo "ABORT: signer needs >=0.02 ETC for 0.006 seed + ~0.012 gas" >&2; exit 2; }
  echo "LIVE BROADCAST MODE: single atomic contract-creation tx; no key printed."
  forge script script/Drain.s.sol:Drain --rpc-url "$RPC_URL" --broadcast --slow -vvvv
else
  echo "DRY-RUN MODE: forge simulation only, no transaction broadcast."
  forge script script/Drain.s.sol:Drain --rpc-url "$RPC_URL" -vvvv
fi
