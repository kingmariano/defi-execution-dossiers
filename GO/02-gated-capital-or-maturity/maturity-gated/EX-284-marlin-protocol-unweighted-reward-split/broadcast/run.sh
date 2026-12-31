#!/usr/bin/env bash
# EX-284 Marlin Protocol guarded runner. DEFAULT = DRY-RUN (read-only preflight + local fork tests).
# Broadcast requires explicit CONFIRM_BROADCAST=YES_EX284_ARB and env PRIVATE_KEY (never stored in files).
# RPC_URL must point to Arbitrum One (42161) for dry-run/L2 actions, or Ethereum (1) for L1 actions.
set -euo pipefail
cd "$(dirname "$0")"
ACTION="${1:-dry-run}"; shift || true
BROADCAST=0
for a in "$@"; do case "$a" in --broadcast) BROADCAST=1;; --dry-run) BROADCAST=0;; -h|--help) echo "usage: RPC_URL=... ./run.sh [dry-run|l1-buy-bridge|l2-setup|l2-claim|l2-withdraw-bridge|l1-sell] [--broadcast]"; exit 0;; *) echo "ABORT: unknown arg $a" >&2; exit 2;; esac; done
RPC_URL="${RPC_URL:-${PRIVATE_RPC_URL:-}}"
[ -n "$RPC_URL" ] || { echo "ABORT: export RPC_URL (Arbitrum RPC for dry-run/L2; Ethereum RPC for L1 actions)" >&2; exit 1; }
export FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex284_out}"
export FOUNDRY_BROADCAST="${FOUNDRY_BROADCAST:-/tmp/ex284_broadcast}"
export FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex284_cache}"
RD_PROXY=0xfb1f3ffa0d9819da45d4e91967d46faf025aa1c3; RD_IMPL=0xe3c63433be3b079f3c570959cfc974b08e2bcf0a
RS_PROXY=0x298222e9f54396e70ee1eb2fb58aad4e7da1f878; RS_IMPL=0xd6a3b3e52aee27189bfadc001207bad5065c6999
CR_PROXY=0xc2033b3ea8c226461ac7408ba948806f09148788; CR_IMPL=0x7819f1b4252967875fb5b01c73eadae801529df7
SM_PROXY=0xf90490186f370f324def2871f077668455f65253; SM_IMPL=0xa940201948a40c5bda3d74b335e1fc8c3a7e240e
POND=0xdA0a57B710768ae17941a9Fa33f8B720c8bD9ddD
L1_ROUTER=0x72Ce9c846789fdB6fC1f34aC4AD25Dd9ef7031ef; L2_ROUTER=0x5288c571Fd7aD117beA99bF60FE0846C4E84F933
L1_GW=0xcEe284F754E854890e311e3280b767F80797180d; L2_GW=0x096760F208390250649E3e8763348E783AEF5562
POND_L1=0x57B946008913B82E4dF85f501cbAeD910e58D26C
IMPL_SLOT=0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc
check_hash() { local a="$1" want="$2" got; got=$(cast keccak "$(cast code "$a" --rpc-url "$RPC_URL")" 2>/dev/null || true); [ "${got,,}" = "${want,,}" ] || { echo "ABORT: codehash changed at $a got=$got" >&2; exit 1; }; }
check_impl() { local p="$1" want="$2" raw imp; raw=$(cast storage "$p" "$IMPL_SLOT" --rpc-url "$RPC_URL" 2>/dev/null || true); imp="0x${raw: -40}"; [ "${imp,,}" = "${want,,}" ] || { echo "ABORT: implementation changed at $p got=$imp" >&2; exit 1; }; }
preflight_l2() {
  local chain; chain=$(cast chain-id --rpc-url "$RPC_URL")
  [ "$chain" = "42161" ] || { echo "ABORT: chain id $chain != 42161" >&2; exit 1; }
  check_hash "$RD_PROXY" 0x330b9f1afee9d71fb2ee42927a996a39889a45323883a66a194e210ab850d111
  check_impl "$RD_PROXY" "$RD_IMPL"; check_hash "$RD_IMPL" 0x238966f4bcb3a9a07c4048c4fa8e15e2093dca1c321e9d9d121d0a6e0dd4e160
  check_impl "$RS_PROXY" "$RS_IMPL"; check_hash "$RS_IMPL" 0x00a6d12036f3ff719a51af3a51f2f50bdcd10ec46683ae5731854c098d605c79
  check_impl "$CR_PROXY" "$CR_IMPL"; check_hash "$CR_IMPL" 0x24a6da12d050bcd38c5068045955799bbb113fad7931e9763b2d5832e010deb1
  check_impl "$SM_PROXY" "$SM_IMPL"; check_hash "$SM_IMPL" 0xdb2f16401a13d573768b04f6bffe107e3ab50c638580c7e775fcd58c2f2286a9
  [ "$(cast call "$L2_ROUTER" 'getGateway(address)(address)' "$POND_L1" --rpc-url "$RPC_URL" | awk '{print tolower($1)}')" = "${L2_GW,,}" ] || { echo "ABORT: L2 gateway mapping changed" >&2; exit 1; }
  local rdbal ts reward; rdbal=$(cast call "$POND" 'balanceOf(address)(uint256)' "$RD_PROXY" --rpc-url "$RPC_URL" | awk '{print $1}')
  ts=$(cast call "$RS_PROXY" 'totalSupply()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')
  reward=$(cast call "$CR_PROXY" 'totalRewardsPerEpoch()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')
  [ "$rdbal" != "0" ] && [ "$ts" != "0" ] && [ "$reward" != "0" ] || { echo "ABORT: reward pool/state zero" >&2; exit 1; }
  echo "Preflight L2 OK chain=42161 RD_POND=$rdbal RS_totalSupply=$ts rewardPerEpoch=$reward"
}
preflight_l1() {
  local chain; chain=$(cast chain-id --rpc-url "$RPC_URL")
  [ "$chain" = "1" ] || { echo "ABORT: chain id $chain != 1 (Ethereum)" >&2; exit 1; }
  [ "$(cast call "$L1_ROUTER" 'getGateway(address)(address)' "$POND_L1" --rpc-url "$RPC_URL" | awk '{print tolower($1)}')" = "${L1_GW,,}" ] || { echo "ABORT: L1 gateway mapping changed" >&2; exit 1; }
  [ "$(cast call "$L1_GW" 'calculateL2TokenAddress(address)(address)' "$POND_L1" --rpc-url "$RPC_URL" | awk '{print tolower($1)}')" = "${POND,,}" ] || { echo "ABORT: L1->L2 token mapping changed" >&2; exit 1; }
  echo "Preflight L1 OK chain=1 L1 gateway/router mapping verified"
}
if [ "$ACTION" = "dry-run" ]; then
  preflight_l2
  echo "[dry-run] running local fork exploit reproduction at pinned block ${PIN_BLOCK:-537908700}"
  forge test --fork-url "$RPC_URL" --fork-block-number "${PIN_BLOCK:-537908700}" --match-path test/DryRun.t.sol -vv
  echo "DRY-RUN complete. No transaction was signed or broadcast."
  exit 0
fi
case "$ACTION" in
  l1-buy-bridge) preflight_l1; SIG="runL1BuyBridge()" ;;
  l2-setup) preflight_l2; SIG="runL2Setup()" ;;
  l2-claim) preflight_l2; SIG="runL2Claim()"; : "${FROM_EPOCH:?set FROM_EPOCH}"; : "${TO_EPOCH:?set TO_EPOCH}"; export FROM_EPOCH TO_EPOCH ;;
  l2-withdraw-bridge) preflight_l2; SIG="runL2WithdrawBridge()" ;;
  l1-sell) preflight_l1; SIG="runL1Sell()" ;;
  *) echo "ABORT: unknown action $ACTION" >&2; exit 2 ;;
esac
if [ "$BROADCAST" != "1" ]; then
  echo "[simulation only] action=$ACTION; add --broadcast with CONFIRM_BROADCAST=YES_EX284_ARB and PRIVATE_KEY to send"
  forge script script/MarlinExecute.s.sol:MarlinExecute --rpc-url "$RPC_URL" --sig "$SIG" -vvvv
  echo "SIMULATION complete. No transaction broadcast."
  exit 0
fi
[ "${CONFIRM_BROADCAST:-}" = "YES_EX284_ARB" ] || { echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES_EX284_ARB" >&2; exit 1; }
[ -n "${PRIVATE_KEY:-}" ] || { echo "ABORT: export PRIVATE_KEY from env only (never write to file)" >&2; exit 1; }
echo "[LIVE] broadcasting $ACTION via RPC_URL using env PRIVATE_KEY (never printed). Action is irreversible; verify dry-run first."
forge script script/MarlinExecute.s.sol:MarlinExecute --rpc-url "$RPC_URL" --sig "$SIG" --broadcast -vvv
