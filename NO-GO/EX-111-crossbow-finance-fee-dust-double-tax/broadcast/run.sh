#!/usr/bin/env bash
# EX-111 guarded execution wrapper — default DRY-RUN; never signs/sends unless --broadcast AND
# CONFIRM_BROADCAST=YES_BROADCAST_EX111 are BOTH supplied. Key is read ONLY from env.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
STAGE="${EX111_STAGE:-withdrawInKind}"
FORK_SIM=0
VAULT="${EX111_VAULT:-0xb3a6416e1d673547c8eBBeA4803B39078632cdf1}"
POS_VALUE="${EX111_POSITION_VALUE_USD:-0}"

usage() {
  cat <<'USAGE'
Usage: ./run.sh [--dry-run | --broadcast] [--stage withdrawInKind|pullDust] [--fork-sim]
Env: RPC_URL (required; Robinhood Chain chain id 4663), PRIVATE_KEY (broadcast only; never stored),
     EX111_STAGE=withdrawInKind|pullDust, EX111_VAULT (default live b3a... vault),
     EX111_POSITION_VALUE_USD (USD18 wei value of open positions; default 0),
     EX111_MIN_PROFIT_USD (default 125e18 = $125 gives $5 = 4% fee undercharge),
     EX111_TOKEN_ID (default POS_USDG_CBBTC), EX111_TOKEN (default cbBTC), EX111_AMOUNT,
     EX111_PREFLIGHT_ONLY=1 (read-only script mode), FORK_BLOCK (default 145903774),
     CONFIRM_BROADCAST=YES_BROADCAST_EX111 (required with --broadcast).
EXPLOIT IS NO-GO LIVE: all 52 vaults underwater/closed with no open profit; bug is owner-only fee
undercharge on the owner's own realised profit, not third-party theft.
USAGE
}
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) MODE="dry-run" ;;
    --broadcast) MODE="broadcast" ;;
    --fork-sim) FORK_SIM=1 ;;
    --stage) shift; STAGE="${1:-}" ;;
    --help|-h) usage; exit 0 ;;
    *) echo "ABORT: unknown argument $1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done
case "$STAGE" in withdrawInKind|pullDust) ;; *) echo "ABORT: EX111_STAGE must be withdrawInKind or pullDust" >&2; exit 2;; esac
: "${RPC_URL:?ABORT: export RPC_URL (Robinhood Chain RPC; no keys are stored in this package)}"
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL" 2>/dev/null || true)"
if [ "$CHAIN_ID" != "4663" ]; then
  echo "ABORT: chain-id is '$CHAIN_ID', expected 4663 (Robinhood Chain mainnet)" >&2; exit 1
fi

if [ "$FORK_SIM" = "1" ]; then
  echo "Running fresh-pin fork simulation (no broadcast; requires recent state block on RPC)"
  FORK_URL="$RPC_URL" FORK_BLOCK="${FORK_BLOCK:-145903774}" forge test --match-contract Ex111ForkTest -vv
  exit $?
fi

CONTRIB="$(cast call --rpc-url "$RPC_URL" "$VAULT" 'contributedUSD()(uint256)' | awk '{print $1}')"
WITHDRAWN="$(cast call --rpc-url "$RPC_URL" "$VAULT" 'withdrawnUSD()(uint256)' | awk '{print $1}')"
TAXED="$(cast call --rpc-url "$RPC_URL" "$VAULT" 'taxedUSD()(uint256)' | awk '{print $1}')"
OWNER="$(cast call --rpc-url "$RPC_URL" "$VAULT" 'owner()(address)' | awk '{print $1}')"
echo "Preflight: vault=$VAULT owner=$OWNER contributed=$CONTRIB withdrawn=$WITHDRAWN taxed=$TAXED posValueEnv=$POS_VALUE stage=$STAGE"
if ! python3 - "$CONTRIB" "$WITHDRAWN" "$TAXED" "$POS_VALUE" "${EX111_MIN_PROFIT_USD:-125000000000000000000}" <<'PY'
import sys
c,w,t,pv,minp=map(int,sys.argv[1:6])
lifetime = w + pv - c if w + pv > c else 0
newp = lifetime - t if lifetime > t else 0
print(f"Preflight: computed newProfit={newp} (min required {minp})")
if newp < minp:
    raise SystemExit("ABORT: no live profitable vault: newProfit below $125 threshold (4% r^2 fee undercharge < $5). Live vaults are underwater; owner-only bug yields $0 now. Verdict is NO-GO.")
PY
then exit 1; fi

if [ "$MODE" = "dry-run" ]; then
  echo "DRY-RUN: forge script simulation without --broadcast (stage=$STAGE; no tx will be sent)"
  if [ -n "${PRIVATE_KEY:-}" ]; then
    EX111_STAGE="$STAGE" EX111_VAULT="$VAULT" EX111_POSITION_VALUE_USD="$POS_VALUE" forge script script/Ex111Crossbow.s.sol:Ex111Crossbow --rpc-url "$RPC_URL" -vvvv
  else
    echo "DRY-RUN: PRIVATE_KEY not set -> read-only preflight-only simulation (no signing)"
    EX111_PREFLIGHT_ONLY=1 EX111_STAGE="$STAGE" EX111_VAULT="$VAULT" EX111_POSITION_VALUE_USD="$POS_VALUE" forge script script/Ex111Crossbow.s.sol:Ex111Crossbow --rpc-url "$RPC_URL" -vvvv
  fi
  exit 0
fi

# ---- broadcast mode ----
if [ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX111" ]; then
  echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES_BROADCAST_EX111" >&2; exit 1
fi
: "${PRIVATE_KEY:?ABORT: export PRIVATE_KEY locally for broadcast (never put it in a file)}"
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
if [ "${SENDER,,}" != "${OWNER,,}" ]; then
  echo "ABORT: sender $SENDER is not vault owner $OWNER (owner-only surfaces)" >&2; exit 1
fi
echo "BROADCAST ENABLED: chain=4663 stage=$STAGE sender=$SENDER vault=$VAULT posValue=$POS_VALUE"
EX111_STAGE="$STAGE" EX111_VAULT="$VAULT" EX111_POSITION_VALUE_USD="$POS_VALUE" forge script script/Ex111Crossbow.s.sol:Ex111Crossbow --rpc-url "$RPC_URL" --broadcast --slow -vvvv
