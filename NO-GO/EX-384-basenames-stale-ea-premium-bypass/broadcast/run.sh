#!/usr/bin/env bash
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FORGE="${FORGE:-forge}"
MODE="${1:-dry-run}"
if [[ "$MODE" == "dry-run" || "$MODE" == "-h" || "$MODE" == "--help" ]]; then
  echo "EX-384 NO-GO conditional broadcast package (dry-run; no signing)"
  (cd "$DIR" && "$FORGE" build)
  if [[ -n "${BASE_RPC_URL:-}" ]]; then
    echo "Live preflight:"
    echo -n "  BaseRegistrar.controllers(EA) (expected true): "
    cast call --rpc-url "$BASE_RPC_URL" 0x03c4738Ee98aE44591e1A4A4F3CaB6641d95DD9a "controllers(address)(bool)" 0xd3e6775Ed9B7dC12B205C8E608Dc3767B9e5eFdA || true
    echo -n "  EA.prices() (expected old oracle 0x461147...): "
    cast call --rpc-url "$BASE_RPC_URL" 0xd3e6775Ed9B7dC12B205C8E608Dc3767B9e5eFdA "prices()(address)" || true
    echo -n "  CBIdDiscountValidator.root(): "
    cast call --rpc-url "$BASE_RPC_URL" 0x6E89d99643DB1223697C77A9F8B2Cb07E898e743 "root()(bytes32)" || true
  fi
  cat <<'TXT'

NO-GO at live state (pin base block 77120635): requires an off-chain current-root Merkle proof
for the exact msg.sender address (CBIdDiscountValidator leaf keccak256(abi.encodePacked(address))).
Historical proof from block 18473572 validates false at current root 0x6e991f... .
Even if proof were supplied, one discount per address yields a name NFT with ~$0.00-0.02 secondary floor.
Supply MERKLE_PROOF only if you independently hold a valid current-root proof, then simulate:
  BASE_RPC_URL=... ATTACKER_ADDRESS=... NAME=cliche MERKLE_PROOF=0x... bash run.sh simulate
TXT
  exit 0
fi

if [[ "$MODE" == "simulate" ]]; then
  : "${BASE_RPC_URL:?set BASE_RPC_URL}"
  : "${ATTACKER_ADDRESS:?set ATTACKER_ADDRESS}"
  : "${NAME:?set NAME}"
  (cd "$DIR" && "$FORGE" script script/DiscountedRegister.s.sol --rpc-url "$BASE_RPC_URL" --sender "$ATTACKER_ADDRESS")
  exit 0
fi

if [[ "$MODE" == "--broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-NO}" == "YES" ]] || { echo "ABORT: CONFIRM_BROADCAST=YES required"; exit 3; }
  [[ "${ACKNOWLEDGE_NO_GO:-NO}" == "YES" ]] || { echo "ABORT: this is a NO-GO package; set ACKNOWLEDGE_NO_GO=YES only with a verified proof"; exit 3; }
  [[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY missing from env"; exit 3; }
  : "${PRIVATE_RPC_URL:-${BASE_RPC_URL:?set BASE_RPC_URL or PRIVATE_RPC_URL}}"
  RPC="${PRIVATE_RPC_URL:-$BASE_RPC_URL}"
  (cd "$DIR" && "$FORGE" script script/DiscountedRegister.s.sol --rpc-url "$RPC" --private-key "$PRIVATE_KEY" --broadcast --slow)
  exit 0
fi

echo "unknown mode: $MODE (use dry-run, simulate, or --broadcast)"; exit 2
