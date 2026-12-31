#!/usr/bin/env bash
# EX-132 PFWA Markets legacy market 0 zero-cost NO dust (Robinhood Chain, chain id 4663).
# GUARDED launcher: preflight + dry-run default + chain-id/codehash/state checks + confirm gate.
# VERDICT: NO-GO (permissioned owner/relayer resolution gate + profit < $5). Package provided for audit/reproducibility.
# Never put keys or key-bearing RPC URLs in files; export RPC_URL / PRIVATE_KEY in the environment only.
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:---dry-run}"
if [[ "$MODE" != "--dry-run" && "$MODE" != "--broadcast" ]]; then
  echo "Usage: $0 [--dry-run|--broadcast]" >&2
  exit 2
fi

FACTORY="0xFd8c213013144922Ed0f9Bc29195DE20a1Fd0D57"
YES="0x86F1895b12211F2385F128c5F99E46d2223C057F"
NO="0x507C5052E5493746Fac99b2b8E74371B02d50800"
MIN_BALANCE_WEI="${MIN_BALANCE_WEI:-100000000000000}"   # 0.0001 ETH gas float
MAX_GAS_PRICE_WEI="${MAX_GAS_PRICE_WEI:-1000000000}"    # 1 gwei safety cap
export FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex132-forge-out}"
export FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex132-forge-cache}"
export FOUNDRY_BROADCAST_PATH="${FOUNDRY_BROADCAST_PATH:-/tmp/ex132-forge-broadcast}"

: "${RPC_URL:?set RPC_URL to a Robinhood Chain (4663) RPC; env only}"

preflight() {
  echo "== EX-132 PFWA legacy market 0 preflight (read-only) =="
  local chain head head_ts now age gp yes_pool no_supply resolved
  chain=$(cast chain-id --rpc-url "$RPC_URL")
  [[ "$chain" == "4663" ]] || { echo "ABORT: chain id=$chain, expected Robinhood 4663" >&2; exit 1; }
  head=$(cast block-number --rpc-url "$RPC_URL")
  head_ts=$(cast block "$head" --field timestamp --rpc-url "$RPC_URL")
  now=$(date +%s)
  age=$((now - head_ts))
  echo "chain_id=4663 head_block=$head head_ts=$head_ts age_s=$age"
  [[ "$age" -le 600 ]] || { echo "ABORT: Robinhood head stale (${age}s old)" >&2; exit 1; }
  gp=$(cast gas-price --rpc-url "$RPC_URL" 2>/dev/null || echo 0)
  echo "network_gas_price_wei=$gp max_gas_price_wei=$MAX_GAS_PRICE_WEI"
  if (( gp > MAX_GAS_PRICE_WEI )); then
    echo "ABORT: gas price $gp wei > cap $MAX_GAS_PRICE_WEI wei" >&2; exit 1
  fi
  yes_pool=$(cast balance "$YES" --rpc-url "$RPC_URL")
  no_supply=$(cast call "$NO" "totalSupply()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
  [[ "$yes_pool" == "941718365738548" ]] || { echo "ABORT: YES pool changed ($yes_pool)" >&2; exit 1; }
  [[ "$no_supply" == "0" ]] || { echo "ABORT: NO supply already nonzero ($no_supply) - race lost or resolved" >&2; exit 1; }
  DRY_RUN=1 ACTION=status forge script script/Execute.s.sol:Execute --rpc-url "$RPC_URL" -vv >/tmp/ex132-preflight.log
  grep "EX132-" /tmp/ex132-preflight.log || true
  grep -q "EX132-STATUS_OK" /tmp/ex132-preflight.log || { echo "ABORT: preflight script failed" >&2; exit 1; }
}

case "$MODE" in
  --dry-run)
    preflight
    echo "[dry-run] Fork tests against live state (3 tests incl. 1000-run fuzz)"
    forge test --fork-url "$RPC_URL" --match-path test/PfwaFork.t.sol -vv
    echo "[dry-run] Simulated buy(1) with 0 value (no broadcast, in-memory sender)"
    DRY_RUN=1 ACTION=buy forge script script/Execute.s.sol:Execute --rpc-url "$RPC_URL" -vv
    echo "DRY-RUN COMPLETE. No transaction broadcast."
    ;;
  --broadcast)
    : "${PRIVATE_KEY:?set PRIVATE_KEY in env only (never commit or paste)}"
    [[ "${CONFIRM_BROADCAST:-}" == "YES_I_UNDERSTAND_EX132" ]] || { echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX132 to broadcast" >&2; exit 1; }
    [[ "${CONFIRM_NO_GO_OVERRIDE:-}" == "YES" ]] || { echo "ABORT: NO-GO verdict package requires CONFIRM_NO_GO_OVERRIDE=YES" >&2; exit 1; }
    ACTION="${ACTION:-}"
    [[ "$ACTION" == "buy" || "$ACTION" == "claim" ]] || { echo "ABORT: set ACTION=buy before resolution or ACTION=claim after permissioned resolution" >&2; exit 1; }
    BROADCAST_RPC_URL="${BROADCAST_RPC_URL:-$RPC_URL}"
    preflight
    bchain=$(cast chain-id --rpc-url "$BROADCAST_RPC_URL")
    [[ "$bchain" == "4663" ]] || { echo "ABORT: BROADCAST_RPC_URL chain id=$bchain expected 4663" >&2; exit 1; }
    signer=$(cast wallet address --private-key "$PRIVATE_KEY")
    bal=$(cast balance "$signer" --rpc-url "$RPC_URL")
    echo "signer=$signer balance_wei=$bal"
    (( bal >= MIN_BALANCE_WEI )) || { echo "ABORT: signer balance $bal < required gas float $MIN_BALANCE_WEI wei" >&2; exit 1; }
    echo "broadcast_rpc=$BROADCAST_RPC_URL (Robinhood Chain is Arbitrum Nitro with single sequencer; no public mempool/private relay; use sequencer/trusted private RPC)"
    echo "ACTION=$ACTION"
    DRY_RUN=0 CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX132 CONFIRM_NO_GO_OVERRIDE=YES SENDER_ADDRESS="$signer" \
      forge script script/Execute.s.sol:Execute --rpc-url "$BROADCAST_RPC_URL" --broadcast -vvv
    echo "BROADCAST complete for ACTION=$ACTION. Explorer: https://robinhoodchain.blockscout.com/address/$FACTORY"
    ;;
esac
