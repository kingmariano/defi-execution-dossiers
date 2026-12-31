#!/usr/bin/env bash
# EX-196 OCTOplace — guarded runner (Theta chain 361 / Kava EVM chain 2222).
# DEFAULT: DRY-RUN / simulation only (no --broadcast).
# Broadcast requires explicit --broadcast AND CONFIRM_EXECUTE=yes AND ACK_BELOW_5USD=yes.
# Keys and RPC URLs come from env only; never commit values or key-bearing URLs.
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODE="${1:---dry-run}"
: "${RPC_URL:?set RPC_URL (Theta or Kava EVM RPC; env only)}"
: "${PRIVATE_KEY:?set PRIVATE_KEY in env (never put keys in files)}"
FORGE_BIN="${FORGE_BIN:-forge}"

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
case "$CHAIN_ID" in
  361)
    NAME="Theta"
    SWAP=0x6E4c614da85DD861E08f84706742239dBA892Df1
    DATA=0xdfB00e816bC17f46f90aeD507f9e36C3C1db1f53
    EXP_BAL=50000000000000000000
    EXP_CHARGE=10000000000000000000
    EXP_LEN=19233
    EXP_HASH=0x993435c3dcee20c984a9c4c07a7d3ac4b557703c55a93eab2cc88957c476c1da
    ;;
  2222)
    NAME="Kava EVM"
    SWAP=0x61F91266F6abEA61447E00EB781A3c38a3D1b925
    DATA=0xd676051dAC65E1a96ab738e94F6a5a91905dC582
    EXP_BAL=1007003000000000000
    EXP_CHARGE=500000000000000000
    EXP_LEN=10909
    EXP_HASH=0xd34b5d419032b406b688a378d4d2f76469d4dc09d4fd78fdc9ed09090c548a3a
    ;;
  *)
    echo "ABORT: RPC chain id $CHAIN_ID is not 361 (Theta) or 2222 (Kava EVM)" >&2
    exit 3
    ;;
esac

CODE_LEN=$(( ($(cast code "$SWAP" --rpc-url "$RPC_URL" | wc -c) - 3) / 2 ))
if [[ "$CODE_LEN" != "$EXP_LEN" ]]; then
  echo "ABORT: $NAME SwapFlat code length $CODE_LEN != $EXP_LEN" >&2
  exit 4
fi
CODE_HASH="$(cast keccak "$(cast code "$SWAP" --rpc-url "$RPC_URL")")"
if [[ "$CODE_HASH" != "$EXP_HASH" ]]; then
  echo "ABORT: $NAME SwapFlat code hash changed: $CODE_HASH" >&2
  exit 4
fi
BAL="$(cast balance "$SWAP" --rpc-url "$RPC_URL")"
if [[ "$BAL" != "$EXP_BAL" ]]; then
  echo "ABORT: $NAME SwapFlat balance $BAL != $EXP_BAL (another caller may have drained it)" >&2
  exit 5
fi
CHARGE="$(cast call "$SWAP" "getTxCharge()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')"
if [[ "$CHARGE" != "$EXP_CHARGE" ]]; then
  echo "ABORT: $NAME getTxCharge $CHARGE != $EXP_CHARGE" >&2
  exit 5
fi
ATTACKER="$(cast wallet address --private-key "$PRIVATE_KEY")"
ATT_BAL="$(cast balance "$ATTACKER" --rpc-url "$RPC_URL")"
echo "preflight: chain=$CHAIN_ID ($NAME) swap=$SWAP code_len=$CODE_LEN code_hash=$CODE_HASH balanceWei=$BAL txChargeWei=$CHARGE attacker=$ATTACKER attackerBalanceWei=$ATT_BAL"
echo "NO-GO NOTE: target-chain net ~\$0.29; standalone ETH repatriation blocked by Binance min/fee. Broadcast requires ACK_BELOW_5USD=yes"

BROADCAST=0
if [[ "$MODE" == "--broadcast" ]]; then BROADCAST=1; fi
if [[ "$BROADCAST" == "1" ]]; then
  if [[ "${CONFIRM_EXECUTE:-}" != "yes" ]]; then echo "ABORT: --broadcast requires CONFIRM_EXECUTE=yes" >&2; exit 6; fi
  if [[ "${ACK_BELOW_5USD:-}" != "yes" ]]; then echo "ABORT: NO-GO guard: set ACK_BELOW_5USD=yes to override \$5 floor" >&2; exit 7; fi
  export EXECUTE_MODE=1
  if [[ -n "${PRIVATE_RPC_URL:-}" ]]; then RPC_URL="$PRIVATE_RPC_URL"; fi
  echo "LIVE BROADCAST requested on $NAME (chain $CHAIN_ID)"
  cd "$DIR"
  "$FORGE_BIN" script script/OctoplaceExploit.s.sol:OctoplaceExploitScript --rpc-url "$RPC_URL" --broadcast -vvvv
else
  export EXECUTE_MODE=0
  echo "DRY-RUN: simulating only, no transaction broadcast (omit --broadcast)"
  cd "$DIR"
  "$FORGE_BIN" script script/OctoplaceExploit.s.sol:OctoplaceExploitScript --rpc-url "$RPC_URL" -vvvv
fi
