#!/usr/bin/env bash
# EX-17 Neemo Finance (Soneium chain 1868) guarded broadcast wrapper.
# Default: preflight + simulation only (NO broadcast). No secrets are stored here.
set -euo pipefail
cd "$(dirname "$0")"

RPC_URL="${RPC_URL:-https://rpc.soneium.org}"
CHAIN_ID=1868
ASTR_IN="${ASTR_IN:-1725000000000000000000}"
MIN_PROFIT_WEI="${MIN_PROFIT_WEI:-8000000000000000000}"
CONFIRM_BROADCAST="${CONFIRM_BROADCAST:-NO}"
SENDER_ADDRESS="${SENDER_ADDRESS:-}"
export RPC_URL ASTR_IN MIN_PROFIT_WEI SENDER_ADDRESS

abort() { echo "ABORT: $*" >&2; exit 1; }

echo "[1/4] chain-id check"
ACTUAL_CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
[ "$ACTUAL_CHAIN" = "$CHAIN_ID" ] || abort "chain id $ACTUAL_CHAIN != $CHAIN_ID"

echo "[2/4] live state preflight"
REFUND=0x87Fc20E38f158F088D0b66D7C626dA3f1AC238c6
RATE_LINE=$(cast call "$REFUND" "refundStatus()(bool,uint256,uint256,uint256)" --rpc-url "$RPC_URL")
ACTIVE=$(echo "$RATE_LINE" | sed -n '1p' | awk '{print $1}')
RATE=$(echo "$RATE_LINE" | sed -n '2p' | awk '{print $1}')
PAUSED=$(cast call "$REFUND" "paused()(bool)" --rpc-url "$RPC_URL" | awk '{print $1}')
echo "refundActive=$ACTIVE rate=$RATE paused=$PAUSED"
[ "$ACTIVE" = "true" ] || abort "refund inactive"
[ "$PAUSED" = "false" ] || abort "refund manager paused"
[ "$RATE" = "868625700000000000" ] || abort "refund rate changed from 0.8686257"

if [ -z "${PRIVATE_KEY:-}" ]; then
  [ -n "$SENDER_ADDRESS" ] || abort "set SENDER_ADDRESS (read-only simulation) or PRIVATE_KEY"
else
  # Do not expand the private key into process arguments. If SENDER_ADDRESS is
  # not supplied, the Forge script derives the sender from PRIVATE_KEY in-memory
  # and checks its balance before broadcasting.
  [ -n "$SENDER_ADDRESS" ] || echo "NOTE: PRIVATE_KEY is set; sender/balance will be derived inside forge script"
fi
if [ -n "$SENDER_ADDRESS" ]; then
  BAL=$(cast call 0x2CAE934a1e84F693fbb78CA5ED3B0A6893259441 "balanceOf(address)(uint256)" "$SENDER_ADDRESS" --rpc-url "$RPC_URL" | awk '{print $1}')
  echo "sender=$SENDER_ADDRESS ASTR_balance=$BAL ASTR_IN=$ASTR_IN minProfit=$MIN_PROFIT_WEI"
  python3 - "$BAL" "$ASTR_IN" <<'PY2'
import sys
if int(sys.argv[1]) < int(sys.argv[2]):
    raise SystemExit("ABORT: sender ASTR balance < ASTR_IN")
PY2
else
  echo "sender=<derived by script> ASTR_IN=$ASTR_IN minProfit=$MIN_PROFIT_WEI"
fi

echo "[3/4] route sanity quote check (Sonex QuoterV2)"
QUOTER=0x715be426a0c8e0a14abc0130f08f06aa41b1f218
QUOTE=$(cast call "$QUOTER" 'quoteExactInputSingle((address,address,uint256,uint24,uint160))(uint256,uint160,uint32,uint256)' \
  "(0x2CAE934a1e84F693fbb78CA5ED3B0A6893259441,0xc67476893C166c537afd9bc6bc87b3f228b44337,$ASTR_IN,500,0)" \
  --rpc-url "$RPC_URL" | sed -n '1p' | awk '{print $1}')
echo "quoted_nsASTR_out=$QUOTE"
python3 - "$QUOTE" "$RATE" "$ASTR_IN" <<'PY'
import sys
out=int(sys.argv[1]); rate=int(sys.argv[2]); amt=int(sys.argv[3])
refund=out*rate//10**18
profit=refund-amt
print(f"quoted_refund_astr={refund} gross_profit_astr={profit}")
if profit <= 0:
    raise SystemExit("ABORT: quote does not cover refund-rate spread")
PY

MODE="dry-run"
if [ "${1:-}" = "--broadcast" ]; then MODE="broadcast"; fi
if [ "$MODE" = "broadcast" ]; then
  echo "[4/4] BROADCAST requested"
  [ "$CONFIRM_BROADCAST" = "YES" ] || abort "set CONFIRM_BROADCAST=YES to broadcast"
  [ -n "${PRIVATE_KEY:-}" ] || abort "PRIVATE_KEY required to broadcast"
  # Keep the key out of argv where possible: Foundry script reads PRIVATE_KEY from env.
  forge script script/NeemoArb.s.sol:NeemoArbScript --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "[4/4] DRY-RUN simulation only (no --broadcast)"
  if [ -n "${PRIVATE_KEY:-}" ]; then
    forge script script/NeemoArb.s.sol:NeemoArbScript --rpc-url "$RPC_URL" -vvvv
  else
    forge script script/NeemoArb.s.sol:NeemoArbScript --rpc-url "$RPC_URL" --sender "$SENDER_ADDRESS" -vvvv
  fi
fi
