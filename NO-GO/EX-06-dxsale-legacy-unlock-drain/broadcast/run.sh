#!/usr/bin/env bash
# Guarded Foundry runner for EX-06 (BSC chain id 56).
# DEFAULT IS DRY-RUN/SIMULATION (no --broadcast). Broadcasting requires BOTH
# CONFIRM_BROADCAST=YES and an explicit --broadcast flag.
# Required env names: RPC_URL (or BSC_RPC_URL), PRIVATE_KEY (only when broadcasting),
# STAGE=1|2|3, BUY_WEI for STAGE=1. Optional: PRIVATE_RPC_URL for private mempool.
# Never commit values; no keys or key-bearing URLs are stored in this file.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RPC_URL="${RPC_URL:-${BSC_RPC_URL:-https://bsc-dataseed.binance.org}}"
STAGE="${STAGE:-}"
if [[ -z "$STAGE" ]]; then
  echo "ABORT: set STAGE=1|2|3 (stage 1 buys, stage 2 waits >10s then drains, stage 3 waits >10s then burns)" >&2
  exit 2
fi
if [[ "$STAGE" != "1" && "$STAGE" != "2" && "$STAGE" != "3" ]]; then
  echo "ABORT: STAGE must be 1, 2 or 3" >&2
  exit 2
fi
if [[ "$STAGE" == "1" ]]; then
  : "${BUY_WEI:=20000000000000}"
  export BUY_WEI
fi
export STAGE

# --- chain-id preflight ---
CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$CHAIN" != "56" ]]; then
  echo "ABORT: RPC chain id is $CHAIN, expected 56 (BSC)" >&2
  exit 3
fi

# --- live state preflight ---
LOCKER=0xEb3a9C56d963b971d320f889bE2fb8B59853e449
PAIR=0xa81ba90dC89269ca30dc8518b525ca0194E24919
CODE_LEN=$(( ($(cast code "$LOCKER" --rpc-url "$RPC_URL" | wc -c) - 3) / 2 ))
if [[ "$CODE_LEN" != "5131" ]]; then
  echo "ABORT: locker code length $CODE_LEN != 5131" >&2
  exit 4
fi
CODE_HASH=$(cast keccak "$(cast code "$LOCKER" --rpc-url "$RPC_URL")")
if [[ "$CODE_HASH" != "0x9235c7867cce162f46c25b8f8cca636e89671618d8579a0d615b09d5dac3257a" ]]; then
  echo "ABORT: locker code hash $CODE_HASH changed" >&2
  exit 4
fi
FEES=$(cast call "$LOCKER" "lockFees()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
if [[ "$FEES" != "1" ]]; then
  echo "ABORT: lockFees()=$FEES != 1 wei" >&2
  exit 4
fi
LP=$(cast call "$PAIR" "balanceOf(address)(uint256)" "$LOCKER" --rpc-url "$RPC_URL" | awk '{print $1}')
if [[ "$LP" == "0" ]]; then
  echo "ABORT: locker has no LP to drain" >&2
  exit 4
fi
GAS_PRICE=$(cast gas-price --rpc-url "$RPC_URL")
echo "preflight: chain=56 locker_code_len=5131 locker_code_hash=$CODE_HASH lockFees=1 lockerLP=$LP gasPrice=$GAS_PRICE stage=$STAGE"
if [[ -n "${PRIVATE_KEY:-}" ]]; then
  ADDR=$(cast wallet address --private-key "$PRIVATE_KEY")
  BAL=$(cast balance "$ADDR" --rpc-url "$RPC_URL")
  echo "preflight: attacker=$ADDR balanceWei=$BAL"
fi

# --- confirmation gate ---
BROADCAST=0
for arg in "$@"; do
  if [[ "$arg" == "--broadcast" ]]; then BROADCAST=1; fi
done
if [[ "$BROADCAST" == "1" && "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
  echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES" >&2
  exit 7
fi
if [[ "$BROADCAST" == "1" ]]; then
  if [[ -z "${PRIVATE_KEY:-}" ]]; then
    echo "ABORT: broadcasting requires PRIVATE_KEY env var" >&2
    exit 2
  fi
  if [[ -n "${PRIVATE_RPC_URL:-}" ]]; then
    RPC_URL="$PRIVATE_RPC_URL"
    echo "broadcast: using PRIVATE_RPC_URL (private mempool route; e.g. bloXroute/48Club/Pancake MEV Guard)"
  fi
  CMD=(forge script "${SCRIPT_DIR}/script/DxSaleExecutor.s.sol:DxSaleExecutor" --rpc-url "$RPC_URL" --broadcast --slow -vvvv)
else
  echo "DRY-RUN: no transaction broadcast (omit --broadcast or do not set CONFIRM_BROADCAST=YES)"
  CMD=(forge script "${SCRIPT_DIR}/script/DxSaleExecutor.s.sol:DxSaleExecutor" --rpc-url "$RPC_URL" -vvvv)
fi
cd "$SCRIPT_DIR"
"${CMD[@]}"
