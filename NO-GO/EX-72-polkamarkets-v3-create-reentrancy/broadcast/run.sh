#!/usr/bin/env bash
# EX-72 Polkamarkets legacy PredictionMarketV3 createMarket reentrancy guarded launcher.
# Default mode is --dry-run (preflight / forge simulation, never --broadcast).
# VERDICT NO-GO: drained FantasyERC20 land tokens are non-transferable and have no DEX/cash
# exit; current realized USD = $0. Do not broadcast without explicit zero-exit acknowledgement.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
FORK_SIM=0

usage() {
  cat <<'USAGE'
Usage: ./run.sh [--dry-run | --broadcast] [--fork-sim]
Env vars (names only): RPC_URL (required; chain id must be 100 Gnosis), PRIVATE_KEY
  (required for --broadcast; optional for dry-run simulation), FORK_URL (optional fork-sim RPC;
  defaults to RPC_URL), FORK_BLOCK (optional; default 49912061), EX72_TOKEN (target collateral
  token; default Gnosis VOZ 0x8469..., alternatives EPI/ALPHA/BEAR/TEST; PCL is paused and
  rejected), CONFIRM_BROADCAST=YES_BROADCAST_EX72 (required for --broadcast),
  EX72_ACK_ZERO_EXIT=YES_I_UNDERSTAND_NO_CASH_EXIT (required for --broadcast; NO-GO guard).
Gnosis has no Flashbots-style private mempool: do not submit to a public mempool if a
  private/own-node route is available; the single-tx runner minimizes interception surface.
USAGE
}
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) MODE="dry-run" ;;
    --broadcast) MODE="broadcast" ;;
    --fork-sim) FORK_SIM=1 ;;
    --help|-h) usage; exit 0 ;;
    *) echo "ABORT: unknown argument $1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done
: "${RPC_URL:?ABORT: export RPC_URL (Gnosis chain RPC; no key is stored here)}"

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL" 2>/dev/null || true)"
if [ "$CHAIN_ID" != "100" ]; then
  echo "ABORT: chain-id is '$CHAIN_ID', expected 100 (Gnosis)" >&2; exit 1
fi

PM_MAIN=0x503c9f98398dc3433ABa819BF3eC0b97e02B8D04
PM2=0xDcBe79f74c98368141798eA0b7b979B9bA54b026
VOZ=0x8469e67116BAE54B40ce128B05bb9fF0e536C247
PCL=0x1997C21C3488741A399e0AeC6d856876573C223c
EXPECTED_PM_HASH=0x6c8a2de1ff5d2c84a8d65c4dd913b4866e2c3dea2e8d501d1ac5cadc3338e444
TOKEN="${EX72_TOKEN:-$VOZ}"

PM_CODE="$(cast code --rpc-url "$RPC_URL" "$PM_MAIN")"
PM_HASH="$(cast keccak "$PM_CODE")"
if [ "$PM_HASH" != "$EXPECTED_PM_HASH" ]; then
  echo "ABORT: PM_MAIN codehash mismatch: got $PM_HASH expected $EXPECTED_PM_HASH" >&2; exit 1
fi
[ "$(cast code --rpc-url "$RPC_URL" "$PM2")" != "0x" ] || { echo "ABORT: PM2 has no code" >&2; exit 1; }
[ "$(cast code --rpc-url "$RPC_URL" "$TOKEN")" != "0x" ] || { echo "ABORT: EX72_TOKEN has no code" >&2; exit 1; }
if [ "$(echo "$TOKEN" | tr 'A-Z' 'a-z')" = "$(echo "$PCL" | tr 'A-Z' 'a-z')" ]; then
  echo "ABORT: PCL is paused on Gnosis (FantasyERC20 pausable; seed claim reverts)" >&2; exit 1
fi
PAUSED="$(cast call --rpc-url "$RPC_URL" "$TOKEN" 'paused()(bool)' 2>/dev/null | awk '{print $1}' || true)"
if [ "$PAUSED" = "true" ]; then
  echo "ABORT: token is paused" >&2; exit 1
fi
TM="$(cast call --rpc-url "$RPC_URL" "$TOKEN" 'tokenManager()(address)' 2>/dev/null | awk '{print $1}' || true)"
if [ -n "$TM" ] && [ "$TM" != "0x0000000000000000000000000000000000000000" ] && [ "${TM,,}" != "${PM_MAIN,,}" ]; then
  echo "ABORT: tokenManager=$TM is not PM_MAIN" >&2; exit 1
fi
BAL="$(cast call --rpc-url "$RPC_URL" "$TOKEN" 'balanceOf(address)(uint256)' "$PM_MAIN" | awk '{print $1}')"
python3 - "$BAL" <<'PY' || exit 1
import sys
if int(sys.argv[1]) <= 0:
    raise SystemExit(f"ABORT: PM_MAIN token balance is {sys.argv[1]}")
PY
IDX="$(cast call --rpc-url "$RPC_URL" "$PM_MAIN" 'marketIndex()(uint256)' | awk '{print $1}')"
BLOCK="$(cast block-number --rpc-url "$RPC_URL")"
GAS_PRICE="$(cast gas-price --rpc-url "$RPC_URL" 2>/dev/null | awk '{print $1}')"

echo "EX72 preflight: chain_id=100 block=$BLOCK PM_MAIN codehash OK"
echo "EX72 preflight: PM_MAIN=$PM_MAIN marketIndex=$IDX token=$TOKEN tokenManager=${TM:-n/a} paused=${PAUSED:-false}"
echo "EX72 preflight: PM token balance=$BAL units; token seed claimTokens=1000e18 per fresh address"
echo "EX72 preflight: gas_price_wei=$GAS_PRICE; current realizable USD=0 (FantasyERC20 non-transferable, no DEX/CEX exit)"
echo "EX72 preflight: VERDICT NO-GO; broadcast requires EX72_ACK_ZERO_EXIT=YES_I_UNDERSTAND_NO_CASH_EXIT"

if [ "$FORK_SIM" = "1" ]; then
  echo "EX72 fork simulation (no broadcast): Ex72ForkTest at FORK_BLOCK=${FORK_BLOCK:-49912061}"
  FORK_URL="${FORK_URL:-$RPC_URL}" FORK_BLOCK="${FORK_BLOCK:-49912061}" \
    forge test --match-contract Ex72ForkTest -vv
  exit $?
fi

if [ "$MODE" = "dry-run" ]; then
  if [ -n "${PRIVATE_KEY:-}" ]; then
    echo "EX72 DRY-RUN: forge script simulation without --broadcast (token=$TOKEN)"
    EX72_PREFLIGHT_ONLY=0 EX72_TOKEN="$TOKEN" \
      forge script script/Ex72Polka.s.sol:Ex72Polka --rpc-url "$RPC_URL" -vvvv
  else
    echo "EX72 DRY-RUN: PRIVATE_KEY unset -> read-only preflight-only forge script (no signing)"
    EX72_PREFLIGHT_ONLY=1 EX72_TOKEN="$TOKEN" \
      forge script script/Ex72Polka.s.sol:Ex72Polka --rpc-url "$RPC_URL" -vvvv
  fi
  exit 0
fi

# ---- broadcast mode ----
if [ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX72" ]; then
  echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES_BROADCAST_EX72" >&2; exit 1
fi
if [ "${EX72_ACK_ZERO_EXIT:-}" != "YES_I_UNDERSTAND_NO_CASH_EXIT" ]; then
  echo "ABORT: NO-GO guard - drained FantasyERC20 tokens cannot be transferred to any EOA/DEX and have \$0 cash exit. Set EX72_ACK_ZERO_EXIT=YES_I_UNDERSTAND_NO_CASH_EXIT to override (NOT RECOMMENDED)." >&2
  exit 1
fi
: "${PRIVATE_KEY:?ABORT: export PRIVATE_KEY locally for broadcast (never store it in a file)}"
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
XBAL="$(cast balance --rpc-url "$RPC_URL" "$SENDER" 2>/dev/null | awk '{print $1}')"
python3 - "$XBAL" <<'PY' || exit 1
import sys
bal=int(sys.argv[1])
if bal <= 10**14:
    raise SystemExit(f"ABORT: sender xDAI balance {bal} wei <= 0.0001 xDAI gas cushion")
PY
echo "BROADCAST ENABLED: chain=100 sender=$SENDER token=$TOKEN; single-tx drain runner; use own/private RPC where possible (no Gnosis private mempool verified)"
EX72_PREFLIGHT_ONLY=0 EX72_TOKEN="$TOKEN" \
  forge script script/Ex72Polka.s.sol:Ex72Polka --rpc-url "$RPC_URL" --broadcast --slow -vvvv
