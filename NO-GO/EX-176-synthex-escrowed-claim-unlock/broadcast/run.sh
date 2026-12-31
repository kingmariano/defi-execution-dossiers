#!/usr/bin/env bash
# Guarded Foundry runner for EX-176 (Arbitrum One, chain id 42161).
# DEFAULT IS DRY-RUN/SIMULATION (no --broadcast).
# Broadcast requires BOTH an explicit --broadcast flag AND CONFIRM_BROADCAST=YES.
# Required env names: RPC_URL (Arbitrum RPC, e.g. https://arb1.arbitrum.io/rpc),
#   PRIVATE_KEY only for broadcast (dry-run generates an ephemeral local key).
# Optional: PRIVATE_RPC_URL (MEV-protected Arbitrum RPC) used when broadcasting.
# Never commit values; no keys or key-bearing URLs are stored in this file.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RPC_URL="${RPC_URL:-https://arb1.arbitrum.io/rpc}"

# --- chain-id preflight ---
CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$CHAIN" != "42161" ]]; then
  echo "ABORT: RPC chain id is $CHAIN, expected 42161 (Arbitrum One)" >&2
  exit 3
fi

# --- live state preflight ---
ESSYX=0xd4b3e086ad2132aCFd51b692ee3c58DA84218888
IMPL=0x2f3a10b141b0A036fF5c93220a46bE0b7cda887f
SYX=0x18Fa738852eDa3FE309459c97782c44aFa5C199b
VICTIM=0x25d5c669c18C13CD09ee4576E1B5D2f35fE5d2c7
REQ=0xfc2b6bc93d57f826632c4b23b260873b3a01c12dae7b2fd93b1f5e7de03d05f4

CODE_LEN=$(( ($(cast code "$ESSYX" --rpc-url "$RPC_URL" | wc -c) - 3) / 2 ))
if [[ "$CODE_LEN" != "680" ]]; then
  echo "ABORT: EscrowedSYX proxy code length $CODE_LEN != 680" >&2; exit 4
fi
IMPL_LEN=$(( ($(cast code "$IMPL" --rpc-url "$RPC_URL" | wc -c) - 3) / 2 ))
if [[ "$IMPL_LEN" != "22002" ]]; then
  echo "ABORT: EscrowedSYX impl code length $IMPL_LEN != 22002" >&2; exit 4
fi
CODE_HASH=$(cast keccak "$(cast code "$IMPL" --rpc-url "$RPC_URL")")
if [[ "$CODE_HASH" != "0x75aee1e9dc64a32fef027dc275f0cec0dfe81d1822ae913817750d0f26c1ab49" ]]; then
  echo "ABORT: EscrowedSYX impl code hash changed: $CODE_HASH" >&2; exit 4
fi
PAUSED=$(cast call "$ESSYX" "paused()(bool)" --rpc-url "$RPC_URL" | awk '{print $1}')
if [[ "$PAUSED" != "false" ]]; then
  echo "ABORT: EscrowedSYX is paused=$PAUSED" >&2; exit 4
fi
REQID=$(cast call "$ESSYX" "getRequestId(address,uint256)(bytes32)" "$VICTIM" 0 --rpc-url "$RPC_URL")
if [[ "${REQID,,}" != "${REQ,,}" ]]; then
  echo "ABORT: requestId changed: $REQID" >&2; exit 4
fi
UNLOCKED=$(cast call "$ESSYX" "unlocked(bytes32)(uint256)" "$REQ" --rpc-url "$RPC_URL" | awk '{print $1}')
if [[ "$UNLOCKED" == "0" ]]; then
  echo "ABORT: unlocked(requestId) == 0 (already claimed or not mature)" >&2; exit 4
fi
ESCROW_BAL=$(cast call "$SYX" "balanceOf(address)(uint256)" "$ESSYX" --rpc-url "$RPC_URL" | awk '{print $1}')
if [[ "$(python3 -c "print(1 if int('$ESCROW_BAL') < int('$UNLOCKED') else 0)")" == "1" ]]; then
  echo "ABORT: escrow SYX balance $ESCROW_BAL < claimable $UNLOCKED" >&2; exit 4
fi
GAS_PRICE=$(cast gas-price --rpc-url "$RPC_URL")
echo "preflight: chain=42161 proxy_len=680 impl_len=22002 impl_hash=$CODE_HASH paused=$PAUSED"
echo "preflight: requestId=$REQ unlockedWei=$UNLOCKED escrowSYX=$ESCROW_BAL gasPriceWei=$GAS_PRICE"
echo "preflight: WARNING NO-GO economics: SYX has no observable DEX market; realizable value is \$0 (net negative after gas)."

# --- confirmation gate ---
BROADCAST=0
for arg in "$@"; do
  if [[ "$arg" == "--broadcast" ]]; then BROADCAST=1; fi
done
if [[ "$BROADCAST" == "1" && "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
  echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 7
fi

if [[ "$BROADCAST" == "1" ]]; then
  if [[ -z "${PRIVATE_KEY:-}" ]]; then
    echo "ABORT: broadcasting requires PRIVATE_KEY env var" >&2; exit 2
  fi
  if [[ -n "${PRIVATE_RPC_URL:-}" ]]; then
    RPC_URL="$PRIVATE_RPC_URL"
    echo "broadcast: using PRIVATE_RPC_URL (MEV-protected Arbitrum route)"
  fi
  export RPC_URL
  export DRY_RUN=0
  CMD=(forge script "${SCRIPT_DIR}/ClaimUnlocked.s.sol:ClaimUnlockedScript" --rpc-url "$RPC_URL" --broadcast --slow -vvvv)
else
  # ephemeral dry-run key; never printed, never used to broadcast
  export PRIVATE_KEY="${PRIVATE_KEY:-$(cast wallet new --json | jq -r ".data[0].private_key")}"
  export DRY_RUN=1
  echo "DRY-RUN: simulating on $RPC_URL; no transaction will be broadcast."
  CMD=(forge script "${SCRIPT_DIR}/ClaimUnlocked.s.sol:ClaimUnlockedScript" --rpc-url "$RPC_URL" -vvvv)
fi
cd "$SCRIPT_DIR"
"${CMD[@]}"
