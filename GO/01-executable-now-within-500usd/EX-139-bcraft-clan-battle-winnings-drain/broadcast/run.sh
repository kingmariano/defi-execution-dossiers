#!/usr/bin/env bash
# EX-139 BCraft clan battle + winnings cashout (Base mainnet, chain id 8453).
# GUARDED launcher: preflight + dry-run default + chain-id/codehash/state checks + confirm gate.
# VERDICT: GO (executable_within_budget). Never put keys or key-bearing RPC URLs in files;
# export RPC_URL / PRIVATE_KEY in the environment only.
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:---dry-run}"
if [[ "$MODE" != "--dry-run" && "$MODE" != "--broadcast" ]]; then
  echo "Usage: $0 [--dry-run|--broadcast]" >&2
  exit 2
fi

CLAN="0x0De0D0cF717af57D2101F6Be0962fA890c1FBeC6"
CLAN_IMPL="0x53412C059B17FcBf71DeB837dbF359Fc22FAc256"
BATTLE="0x1b558ceBd2dC02941d7B4E45c4C6De676750D54a"
BATTLE_IMPL="0xf09fc11856e71ee2bd81c972c96c9c2f06653620"
MINE="0x7BaEA50509d5d742909592CF045101526b306bE4"
MINE_IMPL="0x93d5793DDc662D8B97EB7ba0feF3Dd2585a04511"
BCP="0xae419f8DE6D6080377b201bEc895b17624cBcC97"
PIN_BLOCK="${PIN_BLOCK:-74774630}"
MAX_GAS_PRICE_WEI="${MAX_GAS_PRICE_WEI:-500000000}"      # 0.5 gwei safety cap
MIN_BALANCE_WEI="${MIN_BALANCE_WEI:-2000000000000000}"   # 0.002 ETH covers 0.001485 shares + gas
EIP1967_IMPL_SLOT="0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc"
export FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex139-forge-out}"
export FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex139-forge-cache}"
export FOUNDRY_BROADCAST_PATH="${FOUNDRY_BROADCAST_PATH:-/tmp/ex139-forge-broadcast}"
# Ensure foundry.toml temp paths are used even if user overrides env names
unset FOUNDRY_OUT FOUNDRY_CACHE_PATH FOUNDRY_BROADCAST_PATH || true

: "${RPC_URL:?set RPC_URL to a Base mainnet RPC (chain id 8453); env only}"

preflight() {
  echo "== EX-139 BCraft preflight (read-only) =="
  local chain head head_ts now age gp hash slot impl
  chain=$(cast chain-id --rpc-url "$RPC_URL")
  [[ "$chain" == "8453" ]] || { echo "ABORT: chain id=$chain, expected Base 8453" >&2; exit 1; }
  head=$(cast block-number --rpc-url "$RPC_URL")
  head_ts=$(cast block "$head" --field timestamp --rpc-url "$RPC_URL")
  now=$(date +%s)
  age=$((now - head_ts))
  echo "chain_id=8453 head_block=$head head_ts=$head_ts age_s=$age pin_block=$PIN_BLOCK"
  [[ "$age" -le 300 ]] || { echo "ABORT: Base head stale (${age}s old)" >&2; exit 1; }

  gp=$(cast gas-price --rpc-url "$RPC_URL")
  echo "network_gas_price_wei=$gp max_gas_price_wei=$MAX_GAS_PRICE_WEI"
  if (( gp > MAX_GAS_PRICE_WEI )); then
    echo "ABORT: gas price $gp wei > cap $MAX_GAS_PRICE_WEI wei" >&2; exit 1
  fi

  # Proxy implementation slots must match pinned implementations
  slot=$(cast storage "$CLAN" "$EIP1967_IMPL_SLOT" --rpc-url "$RPC_URL")
  impl="0x${slot: -40}"
  [[ "${impl,,}" == "${CLAN_IMPL,,}" ]] || { echo "ABORT: Clan impl changed to $impl" >&2; exit 1; }
  slot=$(cast storage "$BATTLE" "$EIP1967_IMPL_SLOT" --rpc-url "$RPC_URL")
  impl="0x${slot: -40}"
  [[ "${impl,,}" == "${BATTLE_IMPL,,}" ]] || { echo "ABORT: Battle impl changed to $impl" >&2; exit 1; }
  slot=$(cast storage "$MINE" "$EIP1967_IMPL_SLOT" --rpc-url "$RPC_URL")
  impl="0x${slot: -40}"
  [[ "${impl,,}" == "${MINE_IMPL,,}" ]] || { echo "ABORT: Mine impl changed to $impl" >&2; exit 1; }

  # Core Solidity preflight checks: chain id, code hashes, fees, cooldown, exact pinned clan states, thresholds
  DRY_RUN=1 ACTION=preflight forge script script/Execute.s.sol:Execute --rpc-url "$RPC_URL" -vv >/tmp/ex139-preflight.log
  cat /tmp/ex139-preflight.log | grep "EX139-" || true
  grep -q "EX139-PREFLIGHT_OK" /tmp/ex139-preflight.log || { echo "ABORT: preflight script failed" >&2; exit 1; }
}

case "$MODE" in
  --dry-run)
    preflight
    echo "[dry-run] Fork tests at Base block $PIN_BLOCK"
    forge test --fork-url "$RPC_URL" --fork-block-number "$PIN_BLOCK" --match-path test/BcraftFork.t.sol -vv
    echo "[dry-run] Simulated deploy_and_prepare (no broadcast, in-memory sender)"
    DRY_RUN=1 ACTION=deploy_and_prepare forge script script/Execute.s.sol:Execute \
      --rpc-url "$RPC_URL" --fork-block-number "$PIN_BLOCK" -vv
    echo "DRY-RUN COMPLETE. No transaction broadcast."
    ;;
  --broadcast)
    : "${PRIVATE_KEY:?set PRIVATE_KEY in env only (never commit or paste)}"
    [[ "${CONFIRM_BROADCAST:-}" == "YES_I_UNDERSTAND_EX139" ]] || { echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX139 to broadcast" >&2; exit 1; }
    ACTION="${ACTION:-}"
    [[ -n "$ACTION" && "$ACTION" != "preflight" ]] || { echo "ABORT: set ACTION=deploy|prepare|deploy_and_prepare|attempt|exit" >&2; exit 1; }
    BROADCAST_RPC_URL="${BROADCAST_RPC_URL:-$RPC_URL}"
    preflight
    bchain=$(cast chain-id --rpc-url "$BROADCAST_RPC_URL")
    [[ "$bchain" == "8453" ]] || { echo "ABORT: BROADCAST_RPC_URL chain id=$bchain expected 8453" >&2; exit 1; }
    signer=$(cast wallet address --private-key "$PRIVATE_KEY")
    bal=$(cast balance "$signer" --rpc-url "$RPC_URL")
    echo "signer=$signer balance_wei=$bal"
    (( bal >= MIN_BALANCE_WEI )) || { echo "ABORT: signer balance $bal < required $MIN_BALANCE_WEI wei" >&2; exit 1; }
    if [[ "$ACTION" == "attempt" ]]; then
      : "${ATTACK_CONTRACT:?set ATTACK_CONTRACT from deploy output}"
      : "${CLAN_ID:?set CLAN_ID=15|16|13|11}"
    fi
    if [[ "$ACTION" == "prepare" || "$ACTION" == "exit" ]]; then
      : "${ATTACK_CONTRACT:?set ATTACK_CONTRACT from deploy output}"
    fi
    echo "broadcast_rpc=$BROADCAST_RPC_URL (Base no public mempool; direct sequencer/private RPC; preferred private gateway https://base.merkle.io)"
    echo "ACTION=$ACTION CLAN_ID=${CLAN_ID:-} ATTACK_CONTRACT=${ATTACK_CONTRACT:-}"
    DRY_RUN=0 CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX139 SENDER_ADDRESS="$signer" \
      forge script script/Execute.s.sol:Execute \
      --rpc-url "$BROADCAST_RPC_URL" --broadcast -vvv
    echo "BROADCAST complete for ACTION=$ACTION. Explorer: https://basescan.org/"
    ;;
esac
