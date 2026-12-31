#!/usr/bin/env bash
# EX-306 CryptoBlades phantom staking — guarded wrapper (NO-GO).
# Default is read-only preflight + local fork test + script dry-run. Broadcast requires explicit env confirmation.
# Never put keys or key-bearing RPC URLs in files; export RPC_URL and PRIVATE_KEY from env only.
set -euo pipefail
cd "$(dirname "$0")"

RPC="${RPC_URL:-https://api.avax.network/ext/bc/C/rpc}"
MODE="${1:---dry-run}"

STAKING=0xE8f14F0a5a5f059ae060664e0f165B7e5A52e4e5
STAKING_IMPL=0xd5Ec50b887F2d52Dc2fee54aaAFbD506378564Ff
SWM=0x7825D5dA2Ce0dcA8733e40685a01Bd2eD90FC800
SWM_IMPL=0x8c0199fa81e953494C25fFa857A23006Fd194684
GAME=0x46419526a59ec1d73b72620ae16da091bE8486bd
GAME_IMPL=0x93Afe8562C1F796f6334F8D50BE0509Db46D6AC0
SKILL=0x483416eB3aFA601B9C6385f63CeC0C82B6aBf1fb
PAIR=0xF52B3Df311182F43202806ee0E72aCB92d777879
IMPL_SLOT=0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc

preflight() {
  echo "== EX-306 CryptoBlades phantom staking preflight (NO-GO; read-only) =="
  local chain
  chain=$(cast chain-id --rpc-url "$RPC")
  [ "$chain" = "43114" ] || { echo "ABORT: chain id $chain != 43114 (Avalanche C-Chain)" >&2; exit 1; }
  local c
  c=$(cast code "$STAKING" --rpc-url "$RPC"); [ $(( (${#c}-2)/2 )) -eq 2141 ] || { echo "ABORT: staking proxy code size changed" >&2; exit 1; }
  c=$(cast code "$STAKING_IMPL" --rpc-url "$RPC"); [ $(( (${#c}-2)/2 )) -eq 13340 ] || { echo "ABORT: staking impl code size changed" >&2; exit 1; }
  c=$(cast code "$SWM" --rpc-url "$RPC"); [ $(( (${#c}-2)/2 )) -eq 2141 ] || { echo "ABORT: SWM proxy code size changed" >&2; exit 1; }
  c=$(cast code "$SWM_IMPL" --rpc-url "$RPC"); [ $(( (${#c}-2)/2 )) -eq 16676 ] || { echo "ABORT: SWM impl code size changed" >&2; exit 1; }
  c=$(cast code "$GAME_IMPL" --rpc-url "$RPC"); [ $(( (${#c}-2)/2 )) -eq 21345 ] || { echo "ABORT: Game impl code size changed" >&2; exit 1; }
  local slot
  slot=$(cast storage "$STAKING" "$IMPL_SLOT" --rpc-url "$RPC" | tr -d '\n')
  [ "${slot,,}" = "0x000000000000000000000000d5ec50b887f2d52dc2fee54aaafbd506378564ff" ] || { echo "ABORT: staking impl slot changed: $slot" >&2; exit 1; }
  slot=$(cast storage "$SWM" "$IMPL_SLOT" --rpc-url "$RPC" | tr -d '\n')
  [ "${slot,,}" = "0x0000000000000000000000008c0199fa81e953494c25ffa857a23006fd194684" ] || { echo "ABORT: SWM impl slot changed: $slot" >&2; exit 1; }

  local paused failsafe end_time supply
  paused=$(cast call "$STAKING" "paused()(bool)" --rpc-url "$RPC" | awk '{print $1}')
  failsafe=$(cast call "$STAKING" "failsafeModeActive()(bool)" --rpc-url "$RPC" | awk '{print $1}')
  [ "$paused" = "false" ] || { echo "ABORT: staking paused" >&2; exit 1; }
  [ "$failsafe" = "false" ] || { echo "ABORT: failsafe active" >&2; exit 1; }
  end_time=$(cast call "$SWM" "getEventInfo(uint256)(string,uint8,uint256,uint256,uint256)" 10 --rpc-url "$RPC" | sed -n '3p' | awk '{print $1}')
  supply=$(cast call "$SWM" "getEventInfo(uint256)(string,uint8,uint256,uint256,uint256)" 10 --rpc-url "$RPC" | sed -n '4p' | awk '{print $1}')
  echo "Preflight OK: chain=43114 staking/SWM code+impl OK paused=$paused failsafe=$failsafe event10_endTime=$end_time event10_supply=$supply"
  local r0 r1
  r0=$(cast call "$PAIR" "getReserves()(uint112,uint112,uint32)" --rpc-url "$RPC" | sed -n '1p' | awk '{print $1}')
  r1=$(cast call "$PAIR" "getReserves()(uint112,uint112,uint32)" --rpc-url "$RPC" | sed -n '2p' | awk '{print $1}')
  echo "Pangolin SKILL/USDT.e pair reserves: SKILL=$r0 USDT.e=$r1 (USD value ~\$76.69; only real SKILL exit)"
  echo "WARNING: VERDICT NO-GO — minted weapons have 0 observable exit (0 sales >2y, no bids); event#10 limit 1 per address."
}

case "$MODE" in
  --dry-run)
    preflight
    if [ -n "${AV_FORK_RPC:-}" ]; then
      echo "[dry-run] Running fresh-pin fork test at block 104415600 (bug + Limit-1 check)"
      AV_RPC="$AV_FORK_RPC" FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex306_out}" FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex306_cache}" \
        forge test --match-test test_fresh_pin_bug_and_limit_one -vv
    else
      echo "[dry-run] AV_FORK_RPC not set; skipping optional archive fork test (fresh-pin PASS logged in evidence/fork_test.log)."
    fi
    echo "[dry-run] Script preflight simulation (no broadcast, no key needed)"
    FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex306_out}" FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex306_cache}" \
      forge script script/CryptoBladesPhantomDemo.s.sol:CryptoBladesPhantomDemo --rpc-url "$RPC" -vv
    echo "DRY-RUN COMPLETE. No transaction signed/broadcast."
    ;;
  --broadcast)
    [ "${CONFIRM_BROADCAST:-NO}" = "YES_I_UNDERSTAND_EX306_NO_GO" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX306_NO_GO explicitly" >&2; exit 1; }
    [ -n "${PRIVATE_KEY:-}" ] || { echo "ABORT: set PRIVATE_KEY in env only (never commit)" >&2; exit 1; }
    preflight
    ACTION="${ACTION:-stake}"
    echo "[LIVE] Broadcasting EX-306 NO-GO reproduction ACTION=$ACTION via $RPC (key from env, never printed)"
    FOUNDRY_OUT="${FOUNDRY_OUT:-/tmp/ex306_out}" FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-/tmp/ex306_cache}" \
      forge script script/CryptoBladesPhantomDemo.s.sol:CryptoBladesPhantomDemo --rpc-url "$RPC" --broadcast --gas-limit "${GAS_LIMIT:-3000000}" -vvv
    ;;
  *)
    echo "usage: $0 [--dry-run|--broadcast] (export RPC_URL; broadcast also PRIVATE_KEY, CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX306_NO_GO, ACTION=approve|stake|spend|claim|forge)" >&2
    exit 2
    ;;
esac
