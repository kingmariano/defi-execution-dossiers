#!/usr/bin/env bash
set -euo pipefail
# EX-179 Multi-Chain Miner guarded runner. Default = DRY-RUN simulation only (no broadcast).
# Usage:
#   ./run.sh status-bsc | status-poly
#   ./run.sh simulate-bsc | simulate-poly       (dry-run fork proof; no key)
#   ./run.sh bnb-invest | bnb-invest-helper | bnb-compound | bnb-withdraw | poly-invest | poly-withdraw [--broadcast]
# Never place key values in files; keys are read from environment only.

HERE="$(cd "$(dirname "$0")" && pwd)"
FACTOR="0xB91Ffc5a421D636D24654f3A68c12F62103CD364"
STAKE="0x3DE0FcaC293C4b51D56a4930DD5a1982f9F59181"
CMD="${1:-simulate-bsc}"
FLAG="${2:-}"

usage() { echo "Usage: $0 [status-bsc|status-poly|simulate-bsc|simulate-poly|bnb-invest|bnb-invest-helper|bnb-compound|bnb-withdraw|poly-invest|poly-withdraw] [--broadcast]"; }
[[ "$CMD" == "--help" || "$CMD" == "-h" ]] && { usage; exit 0; }

need_rpc() { # $1 var name, $2 expected chain
  local v="${!1:-}"
  [[ -n "$v" ]] || { echo "ABORT: env $1 not set" >&2; exit 2; }
  local got; got="$(cast chain-id --rpc-url "$v")"
  [[ "$got" == "$2" ]] || { echo "ABORT: $1 chain id $got != $2" >&2; exit 3; }
}

status_bsc() {
  need_rpc BSC_RPC_URL 56
  local bal started total div bonus
  bal="$(cast balance "$FACTOR" --rpc-url "$BSC_RPC_URL")"
  started="$(cast call "$FACTOR" 'started()(bool)' --rpc-url "$BSC_RPC_URL")"
  total="$(cast call "$FACTOR" 'totalInvested()(uint256)' --rpc-url "$BSC_RPC_URL" | awk '{print $1}')"
  echo "chain=56 contract=$FACTOR started=$started balanceWei=$bal totalInvested=$total"
  [[ "$started" == "true" ]] || { echo "ABORT: BNB_FACTOR not started" >&2; exit 4; }
  [[ "$bal" -gt 0 ]] || { echo "ABORT: contract balance 0" >&2; exit 4; }
}

status_poly() {
  need_rpc POLYGON_RPC_URL 137
  local bal pct min
  bal="$(cast balance "$STAKE" --rpc-url "$POLYGON_RPC_URL")"
  pct="$(cast call "$STAKE" 'getPercent(uint8)(uint256)' 0 --rpc-url "$POLYGON_RPC_URL" | awk '{print $1}')"
  min="$(cast call "$STAKE" 'INVEST_MIN_AMOUNT()(uint256)' --rpc-url "$POLYGON_RPC_URL" | awk '{print $1}')"
  echo "chain=137 contract=$STAKE balanceWei=$bal getPercent0=$pct minDepositWei=$min"
  [[ "$bal" -gt "$min" ]] || { echo "ABORT: stake pool balance <= min deposit" >&2; exit 4; }
}

case "$CMD" in
  status-bsc) status_bsc; echo "status only; no tx built or broadcast"; exit 0;;
  status-poly) status_poly; echo "status only; no tx built or broadcast"; exit 0;;
  simulate-bsc)
    need_rpc BSC_RPC_URL 56; status_bsc
    echo "DRY-RUN BSC fork simulation (no broadcast, no key needed)"
    (cd "$HERE" && DRY_RUN=1 RPC_URL="$BSC_RPC_URL" forge script script/BnbFactor.s.sol -vv)
    exit 0;;
  simulate-poly)
    need_rpc POLYGON_RPC_URL 137; status_poly
    echo "DRY-RUN Polygon fork simulation (no broadcast, no key needed)"
    (cd "$HERE" && DRY_RUN=1 RPC_URL="$POLYGON_RPC_URL" forge script script/PolyStake.s.sol -vv)
    exit 0;;
esac

SENDER=""
RPC_VAR=""
CHAIN=""
SCRIPT=""
STAGE=""
case "$CMD" in
  bnb-invest)       RPC_VAR=BSC_RPC_URL; CHAIN=56;  SCRIPT=script/BnbFactor.s.sol; STAGE=1;;
  bnb-invest-helper) RPC_VAR=BSC_RPC_URL; CHAIN=56; SCRIPT=script/BnbFactor.s.sol; STAGE=2;;
  bnb-compound)     RPC_VAR=BSC_RPC_URL; CHAIN=56;  SCRIPT=script/BnbFactor.s.sol; STAGE=3;;
  bnb-withdraw)     RPC_VAR=BSC_RPC_URL; CHAIN=56;  SCRIPT=script/BnbFactor.s.sol; STAGE=4;;
  poly-invest)      RPC_VAR=POLYGON_RPC_URL; CHAIN=137; SCRIPT=script/PolyStake.s.sol; STAGE=1;;
  poly-withdraw)    RPC_VAR=POLYGON_RPC_URL; CHAIN=137; SCRIPT=script/PolyStake.s.sol; STAGE=2;;
  *) usage; exit 2;;
esac
need_rpc "$RPC_VAR" "$CHAIN"
if [[ "$CHAIN" == "56" ]]; then status_bsc; else status_poly; fi
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env not set" >&2; exit 5; }
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
echo "mode=$CMD stage=$STAGE chain=$CHAIN sender=$SENDER dry_run=$([[ "$FLAG" == "--broadcast" ]] && echo false || echo true)"
if [[ "$CMD" == "bnb-invest-helper" ]]; then
  [[ -n "${REFERRER:-}" ]] || { echo "ABORT: REFERRER env not set (attacker address must have a deposit)" >&2; exit 6; }
  echo "referrer=$REFERRER"
fi
if [[ "$CMD" == "bnb-compound" ]]; then
  # read-only check that compound would succeed right now (call from solver optional; script reverts if nothing to compound)
  CK="$(cast call "$FACTOR" 'getUserAmountOfDeposits(address)(uint256)' "$SENDER" --rpc-url "${!RPC_VAR}" | awk '{print $1}')"
  echo "sender deposit count=$CK"
  [[ "$CK" -gt 0 ]] || { echo "ABORT: sender has no deposit (run bnb-invest first)" >&2; exit 6; }
fi
if [[ "$CMD" == "bnb-withdraw" ]]; then
  DIV="$(cast call "$FACTOR" 'getUserDividends(address)(uint256)' "$SENDER" --rpc-url "${!RPC_VAR}" | awk '{print $1}')"
  BON="$(cast call "$FACTOR" 'getUserReferralBonus(address)(uint256)' "$SENDER" --rpc-url "${!RPC_VAR}" | awk '{print $1}')"
  BAL="$(cast balance "$FACTOR" --rpc-url "${!RPC_VAR}")"
  echo "withdraw check div=$DIV bonus=$BON pool=$BAL"
  [[ "$BON" -gt 0 && "$DIV" -gt 0 ]] || { echo "ABORT: bonus/div missing" >&2; exit 6; }
fi
if [[ "$CMD" == "poly-withdraw" ]]; then
  DIV="$(cast call "$STAKE" 'getUserDividends(address)(uint256)' "$SENDER" --rpc-url "$POLYGON_RPC_URL" | awk '{print $1}')"
  echo "poly withdraw check dividends=$DIV"
  [[ "$DIV" -gt 10000000000000000000 ]] || { echo "ABORT: dividends <= 10 POL (wait >= ~6.05h)" >&2; exit 6; }
fi

if [[ "$FLAG" == "--broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 7; }
  [[ -n "${PRIVATE_RPC_URL:-}" ]] || { echo "ABORT: --broadcast requires PRIVATE_RPC_URL (private route)" >&2; exit 8; }
  PRIV_CHAIN="$(cast chain-id --rpc-url "$PRIVATE_RPC_URL")"
  [[ "$PRIV_CHAIN" == "$CHAIN" ]] || { echo "ABORT: PRIVATE_RPC_URL chain id $PRIV_CHAIN != $CHAIN" >&2; exit 3; }
  echo "BROADCASTING $CMD via private RPC..."
  (cd "$HERE" && DRY_RUN=0 STAGE="$STAGE" PRIVATE_KEY="$PRIVATE_KEY" ${REFERRER:+REFERRER="$REFERRER"} RPC_URL="$PRIVATE_RPC_URL" forge script "$SCRIPT" --rpc-url "$PRIVATE_RPC_URL" --broadcast -vv)
else
  echo "DRY-RUN simulation only (use --broadcast + CONFIRM_BROADCAST=YES to send)"
  (cd "$HERE" && DRY_RUN=0 STAGE="$STAGE" PRIVATE_KEY="$PRIVATE_KEY" ${REFERRER:+REFERRER="$REFERRER"} RPC_URL="${!RPC_VAR}" forge script "$SCRIPT" --rpc-url "${!RPC_VAR}" -vv)
fi
