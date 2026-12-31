#!/usr/bin/env bash
# EX-12 guarded execution wrapper — default is DRY-RUN; no transaction is signed or sent
# unless --broadcast AND CONFIRM_BROADCAST=YES_BROADCAST_EX12 are both supplied.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
STAGE="${EX12_STAGE:-seed}"
FORK_SIM=0
VAULT="${EX12_VAULT:-0x2e39d3dAbF280E51a5FB20983Ae68884E5ebAE2a}"
MAX_SEED_SUPPLY="${EX12_MAX_SEED_SUPPLY:-1}"
DEPOSIT0="${EX12_DEPOSIT0:-1}"
DONATION="${EX12_DONATION:-20000000}"

usage() {
  cat <<'USAGE'
Usage: ./run.sh [--dry-run | --broadcast] [--stage seed|sweep] [--fork-sim]
Env: RPC_URL (required; chain id must be 1), PRIVATE_KEY (required for broadcast; optional for dry-run),
     EX12_STAGE=seed|sweep, EX12_VAULT (default dossier vault 0x2e39...),
     EX12_DEPOSIT0 (default 1 raw), EX12_DONATION (default 20000000 raw = 20 AUSD),
     EX12_MAX_SEED_SUPPLY (default 1 raw; guarded first-dust condition),
     CONFIRM_BROADCAST=YES_BROADCAST_EX12 (required only with --broadcast).
Broadcast uses the RPC_URL you provide; for private submission set RPC_URL to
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
case "$STAGE" in seed|sweep) ;; *) echo "ABORT: EX12_STAGE must be seed or sweep" >&2; exit 2;; esac
: "${RPC_URL:?ABORT: export RPC_URL (Ethereum mainnet RPC; no keys are stored in this package)}"

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL" 2>/dev/null || true)"
if [ "$CHAIN_ID" != "1" ]; then
  echo "ABORT: chain-id is '$CHAIN_ID', expected 1 (Ethereum mainnet)" >&2; exit 1
fi

if [ "$FORK_SIM" = "1" ]; then
  echo "Running historical + live-guard fork simulation (no broadcast; archive RPC needed for block 20630545)"
  FORK_URL="$RPC_URL" forge test --match-contract Ex12ForkTest -vv
  exit $?
fi

# ---- read-only state preflight ----
TS="$(cast call --rpc-url "$RPC_URL" "$VAULT" 'totalSupply()(uint256)' | awk '{print $1}')"
ALLOW0="$(cast call --rpc-url "$RPC_URL" "$VAULT" 'allowToken0()(bool)' | awk '{print $1}')"
TOKEN0="$(cast call --rpc-url "$RPC_URL" "$VAULT" 'token0()(address)' | awk '{print $1}')"
echo "Preflight: vault=$VAULT totalSupply=$TS allowToken0=$ALLOW0 token0=$TOKEN0 stage=$STAGE"
if [ "$STAGE" = "seed" ]; then
  python3 - "$TS" "$MAX_SEED_SUPPLY" <<'PY' || exit 1
import sys
ts=int(sys.argv[1]); maxs=int(sys.argv[2])
if ts > maxs:
    raise SystemExit(f"ABORT: vault totalSupply={ts} > EX12_MAX_SEED_SUPPLY={maxs}; first-depositor/dust condition is absent (live vault is NO-GO)")
PY
  [ "$ALLOW0" = "true" ] || { echo "ABORT: token0 not allowed on this vault" >&2; exit 1; }
fi

if [ "$MODE" = "dry-run" ]; then
  if [ -n "${PRIVATE_KEY:-}" ]; then
    echo "DRY-RUN: forge script simulation without --broadcast (stage=$STAGE); no transaction will be sent"
    EX12_PREFLIGHT_ONLY=0 EX12_STAGE="$STAGE" EX12_VAULT="$VAULT" forge script script/Ex12Ichi.s.sol:Ex12Ichi --rpc-url "$RPC_URL" -vvvv
  else
    echo "DRY-RUN: PRIVATE_KEY not set -> running read-only preflight-only forge script (no signing)"
    EX12_PREFLIGHT_ONLY=1 EX12_STAGE="$STAGE" EX12_VAULT="$VAULT" forge script script/Ex12Ichi.s.sol:Ex12Ichi --rpc-url "$RPC_URL" -vvvv
  fi
  exit 0
fi

# ---- broadcast mode: explicit env gate + key + balance check ----
if [ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX12" ]; then
  echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES_BROADCAST_EX12" >&2; exit 1
fi
: "${PRIVATE_KEY:?ABORT: export PRIVATE_KEY locally for broadcast (never put it in a file)}"
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
if [ "$STAGE" = "seed" ]; then
  BAL="$(cast call --rpc-url "$RPC_URL" "$TOKEN0" 'balanceOf(address)(uint256)' "$SENDER" | awk '{print $1}')"
  NEED=$((DEPOSIT0 + DONATION))
  python3 - "$BAL" "$NEED" <<'PY' || exit 1
import sys
bal=int(sys.argv[1]); need=int(sys.argv[2])
if bal < need:
    raise SystemExit(f"ABORT: sender token0 balance {bal} < deposit0+donation {need}")
PY
else
  SH="$(cast call --rpc-url "$RPC_URL" "$VAULT" 'balanceOf(address)(uint256)' "$SENDER" | awk '{print $1}')"
  [ "$SH" != "0" ] || { echo "ABORT: sender has 0 vault shares to sweep" >&2; exit 1; }
fi
echo "BROADCAST ENABLED: chain=1 stage=$STAGE sender=$SENDER vault=$VAULT; submitting via RPC_URL"
EX12_PREFLIGHT_ONLY=0 EX12_STAGE="$STAGE" EX12_VAULT="$VAULT" forge script script/Ex12Ichi.s.sol:Ex12Ichi --rpc-url "$RPC_URL" --broadcast --slow -vvvv
