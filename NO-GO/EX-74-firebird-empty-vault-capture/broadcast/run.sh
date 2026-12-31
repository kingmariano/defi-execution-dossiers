#!/usr/bin/env bash
# EX-74 Firebird empty-supply Vault capture — guarded wrapper. Default is DRY-RUN.
# No transaction is signed or sent unless --broadcast AND CONFIRM_BROADCAST=YES_EX74.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
STAGE="${EX74_STAGE:-deposit}"
FORK_SIM=0

usage() {
  cat <<'USAGE'
Usage: ./run.sh [--dry-run | --broadcast] [--stage deposit|withdraw] [--fork-sim]
  --dry-run    (default) read-only preflight (or forge script simulation without --broadcast
               when PRIVATE_KEY is set); no transaction is sent.
  --fork-sim   run local Polygon fork test at FORK_BLOCK (default 99465144; or 99453000 for
               dossier pin) with negative controls; no key/broadcast.
  --broadcast  guarded live broadcast; requires CONFIRM_BROADCAST=YES_EX74 + PRIVATE_KEY.
Env (names only): RPC_URL (required; Polygon chain id 137), PRIVATE_KEY (required for
  --broadcast; optional for dry-run simulation), CONFIRM_BROADCAST=YES_EX74,
  EX74_STAGE=deposit|withdraw, FORK_BLOCK (default 99465144), FORK_RPC_URL (optional fork RPC).
Never write PRIVATE_KEY or a key-bearing RPC URL into any file.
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
case "$STAGE" in deposit|withdraw) ;; *) echo "ABORT: EX74_STAGE must be deposit or withdraw" >&2; exit 2;; esac

if [ "$FORK_SIM" = "1" ]; then
  echo "Running Polygon fork simulation (no key, no broadcast) at FORK_BLOCK=${FORK_BLOCK:-99465144}"
  FORK_BLOCK="${FORK_BLOCK:-99465144}" FORK_RPC_URL="${FORK_RPC_URL:-${RPC_URL:-https://polygon.drpc.org}}" \
    forge test --match-contract FirebirdForkProofTest -vvv
  exit $?
fi

: "${RPC_URL:?ABORT: export RPC_URL (Polygon mainnet RPC; chain id 137; no keys in files)}"
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL" 2>/dev/null || true)"
if [ "$CHAIN_ID" != "137" ]; then
  echo "ABORT: chain-id is '$CHAIN_ID', expected 137 (Polygon mainnet)" >&2; exit 1
fi

SCRIPT="script/Deposit.s.sol:DepositScript"
if [ "$STAGE" = "withdraw" ]; then SCRIPT="script/Withdraw.s.sol:WithdrawScript"; fi

if [ "$MODE" = "dry-run" ]; then
  if [ -n "${PRIVATE_KEY:-}" ]; then
    echo "DRY-RUN: forge script simulation without --broadcast (stage=$STAGE); no tx sent"
    EX74_PREFLIGHT_ONLY=0 forge script "$SCRIPT" --rpc-url "$RPC_URL" -vvvv
  else
    echo "DRY-RUN: PRIVATE_KEY not set -> read-only preflight-only forge script (no signing)"
    EX74_PREFLIGHT_ONLY=1 forge script "$SCRIPT" --rpc-url "$RPC_URL" -vvvv
  fi
  exit 0
fi

# ---- broadcast mode: explicit env gates ----
if [ "${CONFIRM_BROADCAST:-}" != "YES_EX74" ]; then
  echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES_EX74" >&2; exit 1
fi
: "${PRIVATE_KEY:?ABORT: export PRIVATE_KEY locally for broadcast (never put it in a file)}"
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY" | tr -d '\r')"
echo "Preflight before broadcast (stage=$STAGE sender=$SENDER)..."
EX74_PREFLIGHT_ONLY=1 forge script "$SCRIPT" --rpc-url "$RPC_URL" -vvvv
if [ "$STAGE" = "withdraw" ]; then
  SH="$(cast call --rpc-url "$RPC_URL" 0x1d96B742F93CB0038ECb7Aa9643807CF2657Ce7e 'balanceOf(address)(uint256)' "$SENDER" | awk '{print $1}')"
  [ "$SH" != "0" ] || { echo "ABORT: sender has 0 vault shares (run deposit stage and wait one block)" >&2; exit 1; }
fi
echo "BROADCAST ENABLED: chain=137 stage=$STAGE sender=$SENDER; submitting via RPC_URL"
EX74_PREFLIGHT_ONLY=0 forge script "$SCRIPT" --rpc-url "$RPC_URL" --broadcast --slow -vvvv
