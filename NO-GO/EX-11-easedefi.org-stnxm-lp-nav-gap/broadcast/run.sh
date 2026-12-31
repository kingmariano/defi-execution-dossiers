#!/usr/bin/env bash
# EX-11 guarded execution wrapper — default is DRY-RUN; no transaction is signed or sent
# unless --broadcast AND CONFIRM_BROADCAST=YES_BROADCAST_EX11 are both supplied.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
STAGE="${EX11_STAGE:-request}"
FORK_SIM=0

usage() {
  cat <<'USAGE'
Usage: ./run.sh [--dry-run | --broadcast] [--stage request|finalize] [--fork-sim]
Env: RPC_URL (required; chain id must be 1), PRIVATE_KEY (required for broadcast; optional for dry-run),
     EX11_STAGE=request|finalize, EX11_WETH_IN (default 0.8 ether),
     EX11_MIN_WNXM_OUT / EX11_MIN_WETH_OUT (default 1 wei),
     CONFIRM_BROADCAST=YES_BROADCAST_EX11 (required only with --broadcast).
Broadcast uses the RPC_URL you provide: for private submission set RPC_URL to
REDACTED or https://rpc.mevblocker.io (see README.md).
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
case "$STAGE" in request|finalize) ;; *) echo "ABORT: EX11_STAGE must be request or finalize" >&2; exit 2;; esac
: "${RPC_URL:?ABORT: export RPC_URL (Ethereum mainnet RPC; no keys are stored in this package)}"

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL" 2>/dev/null || true)"
if [ "$CHAIN_ID" != "1" ]; then
  echo "ABORT: chain-id is '$CHAIN_ID', expected 1 (Ethereum mainnet)" >&2; exit 1
fi

# ---- read-only state preflight (abort conditions) ----
STNXM=0x5B423e07dFBA087D72840851F63A51CBe1967CdA
ORACLE=0x3ce04FFcFa90653e932578345e70905D4768112C
PAUSED="$(cast call --rpc-url "$RPC_URL" "$STNXM" 'paused()(bool)' | awk '{print $1}')"
DELAY="$(cast call --rpc-url "$RPC_URL" "$STNXM" 'withdrawDelay()(uint256)' | awk '{print $1}')"
NAV="$(cast call --rpc-url "$RPC_URL" "$STNXM" 'convertToAssets(uint256)(uint256)' 1000000000000000000 | awk '{print $1}')"
ORACLE_P="$(cast call --rpc-url "$RPC_URL" "$ORACLE" 'price()(uint256)' | awk '{print $1}')"
[ "$PAUSED" = "false" ] || { echo "ABORT: stNXM vault is paused ($PAUSED)" >&2; exit 1; }
[ "$DELAY" = "172800" ] || { echo "ABORT: withdrawDelay changed to $DELAY (expected 172800)" >&2; exit 1; }
python3 - "$NAV" "$ORACLE_P" <<'PY' || exit 1
import sys
nav=int(sys.argv[1]); twap=int(sys.argv[2])//10**18
disc=nav-twap
print(f"Preflight: NAV(1e18)={nav} TWAP(1e18)={twap} discount(1e18)={disc}")
if not (nav>0 and twap>0 and disc>=10**16):
    raise SystemExit("ABORT: stNXM NAV discount missing or below 0.01 wNXM/stNXM guard")
PY

if [ "$FORK_SIM" = "1" ]; then
  echo "Running local fork simulation (no broadcast; requires RPC_URL fork state)"
  FORK_URL="$RPC_URL" forge test --match-contract Ex11ForkTest -vv
  exit $?
fi

if [ "$MODE" = "dry-run" ]; then
  if [ -n "${PRIVATE_KEY:-}" ]; then
    echo "DRY-RUN: forge script simulation without --broadcast (stage=$STAGE); no transaction will be sent"
    EX11_PREFLIGHT_ONLY=0 EX11_STAGE="$STAGE" forge script script/Ex11Ease.s.sol:Ex11Ease --rpc-url "$RPC_URL" -vvvv
  else
    echo "DRY-RUN: PRIVATE_KEY not set -> running read-only preflight-only forge script (no signing)"
    EX11_PREFLIGHT_ONLY=1 EX11_STAGE="$STAGE" forge script script/Ex11Ease.s.sol:Ex11Ease --rpc-url "$RPC_URL" -vvvv
  fi
  exit 0
fi

# ---- broadcast mode: explicit env gate + key + balance check ----
if [ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX11" ]; then
  echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES_BROADCAST_EX11" >&2; exit 1
fi
: "${PRIVATE_KEY:?ABORT: export PRIVATE_KEY locally for broadcast (never put it in a file)}"
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
BAL="$(cast balance --rpc-url "$RPC_URL" "$SENDER" 2>/dev/null | awk '{print $1}')"
NEED_WETH_IN="${EX11_WETH_IN:-800000000000000000}"
if [ "$STAGE" = "request" ]; then
  python3 - "$BAL" "$NEED_WETH_IN" <<'PY' || exit 1
import sys
bal=int(sys.argv[1]); need=int(sys.argv[2])
if bal <= need:
    raise SystemExit(f"ABORT: sender ETH balance {bal} must exceed EX11_WETH_IN {need} + gas")
PY
fi
echo "BROADCAST ENABLED: chain=1 stage=$STAGE sender=$SENDER gas source=ETH; submitting via RPC_URL"
EX11_PREFLIGHT_ONLY=0 EX11_STAGE="$STAGE" forge script script/Ex11Ease.s.sol:Ex11Ease --rpc-url "$RPC_URL" --broadcast --slow -vvvv
