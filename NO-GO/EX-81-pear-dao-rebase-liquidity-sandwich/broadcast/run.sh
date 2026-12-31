#!/usr/bin/env bash
# EX-81 Pear DAO - guarded launcher (BSC / chain id 56).
# Default = DRY-RUN (forge simulation, no broadcast).
# Live broadcast requires: --broadcast AND CONFIRM_BROADCAST=YES AND PRIVATE_RPC_URL.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [[ "${1:-}" == "--broadcast" ]]; then MODE="broadcast"; shift || true; elif [[ "${1:-}" == "--dry-run" ]]; then shift || true; fi
if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: live broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 2; }
  [[ -n "${PRIVATE_RPC_URL:-}" ]] || { echo "ABORT: live broadcast requires PRIVATE_RPC_URL (bloXroute BSC Protect or 48Club private endpoint)" >&2; exit 2; }
fi
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env var required (never commit it)" >&2; exit 2; }
[[ -n "${RPC_URL:-}" ]] || { echo "ABORT: RPC_URL env var required for preflight/read/simulation" >&2; exit 2; }
[[ -n "${PEX_AMOUNT:-}" ]] || { echo "ABORT: PEX_AMOUNT env var required (wei, e.g. 1144642317899455304596981 for ~$5 net or 3487284981892253910316606 for max)" >&2; exit 2; }

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "56" ]] || { echo "ABORT: RPC_URL chain id is $CHAIN_ID, expected 56 (BSC)" >&2; exit 2; }

V=$(cast code 0x263e0910C8c1B77B80CB9947B0FAC3735a6FEf4C --rpc-url "$RPC_URL" | cast keccak)
[[ "$V" == "0x176485793f40092648fb991f7d45554db35ba9dec9c81f745f44e80423816622" ]] || { echo "ABORT: Vault proxy bytecode hash changed: $V" >&2; exit 2; }
I=$(cast code 0xdb7e22a47e90b41c1742b096c640419cc6b78472 --rpc-url "$RPC_URL" | cast keccak)
[[ "$I" == "0xd7d8d01da46a4b99878cf40158eb7236a2f509f643c70ff42a6e8cd0b572f105" ]] || { echo "ABORT: Vault impl bytecode hash changed: $I" >&2; exit 2; }

REBASE_TIME="$(cast call 0x263e0910C8c1B77B80CB9947B0FAC3735a6FEf4C 'getConfig(bytes32)(uint256)' "$(cast format-bytes32-string rebaseTime)" --rpc-url "$RPC_URL" | awk '{print $1}')"
NOW="$(cast block latest --rpc-url "$RPC_URL" | awk '/^timestamp/ {print $2; exit}')"
if (( REBASE_TIME > NOW )); then echo "ABORT: rebaseTime $REBASE_TIME > now $NOW (rebase gated)" >&2; exit 2; fi

SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
BAL="$(cast call 0x6a0b66710567b6beb81A71F7e9466450a91a384b 'balanceOf(address)(uint256)' "$SENDER" --rpc-url "$RPC_URL" | awk '{print $1}')"
if (( BAL < PEX_AMOUNT )); then
  echo "ABORT: sender $SENDER has PEX $BAL wei < required PEX_AMOUNT $PEX_AMOUNT wei (capital gate; source PEX externally first)" >&2
  exit 2
fi
echo "Preflight OK: chain=56 vault_impl_hash=$I rebaseTime=$REBASE_TIME now=$NOW sender=$SENDER pexBalance=$BAL required=$PEX_AMOUNT"

if [[ "$MODE" == "broadcast" ]]; then
  PRIV_CHAIN="$(cast chain-id --rpc-url "$PRIVATE_RPC_URL")"
  [[ "$PRIV_CHAIN" == "56" ]] || { echo "ABORT: PRIVATE_RPC_URL chain id $PRIV_CHAIN != 56" >&2; exit 2; }
  echo "LIVE BROADCAST MODE via private RPC (bloXroute BSC Protect / 48Club); no keys printed."
  forge script script/Execute.s.sol:Execute --rpc-url "$PRIVATE_RPC_URL" --broadcast --slow -vvvv
else
  echo "DRY-RUN MODE: simulating on RPC_URL; no transaction will be broadcast."
  forge script script/Execute.s.sol:Execute --rpc-url "$RPC_URL" -vvvv
fi
