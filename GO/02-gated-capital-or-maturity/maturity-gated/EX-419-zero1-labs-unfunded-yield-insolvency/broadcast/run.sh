#!/usr/bin/env bash
# EX-419 Zero1 Labs DailyVesting v3 carry — guarded launcher (Ethereum mainnet, chain id 1).
# Default --dry-run: read-only preflight + local fork simulation (no key, no broadcast).
# NO private key is read in dry-run. Broadcast is handled ONLY by submit.sh with explicit env gate.
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:---dry-run}"
if [[ "$MODE" != "--dry-run" && "$MODE" != "--preflight" ]]; then
  echo "Usage: $0 [--dry-run|--preflight]" >&2
  exit 2
fi

if [[ -z "${READ_RPC_URL:-}" ]]; then
  if [[ -n "${INFURA_API_KEY:-}" ]]; then
    READ_RPC_URL="https://mainnet.infura.io/v3/${INFURA_API_KEY}"
  else
    READ_RPC_URL="https://ethereum-rpc.publicnode.com"
  fi
fi
PINNED_BLOCK="${PINNED_BLOCK:-26746630}"
FORK_BLOCK="${FORK_BLOCK:-$PINNED_BLOCK}"
STAKE_WEI="${STAKE_WEI:-311500000000000000}"

DAILY3="0x8DBA1f564458dd46283ca3a4CDf6CA019963aB42"
DEAI="0x1495bc9e44Af1F8BCB62278D2bEC4540cF0C05ea"
WETH="0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2"
ROUTER="0xE592427A0AEce92De3Edee1F18E0157C05861564"
POOL="0x1385Fc1Fe0418ea0B4Fcf7Adc61FC7535AB7F80d"
IMPL_SLOT="0x360894a13BA1A3210667c828492db98dCA3e2076cc3735a920a3ca505d382bbc"

EXPECT_DAILY3="0x4d9be648c5bf39973670d9f8b481d5d0b971e6a2db2deccc6b98cde21c5dd83e"
EXPECT_DAILY_IMPL="0x16eced29beb2d1b0fbb4bba67fdb510d7c6e31ec4ab7aecdd3c1fbb2af59b5cb"
EXPECT_DEAI="0x4d9be648c5bf39973670d9f8b481d5d0b971e6a2db2deccc6b98cde21c5dd83e"
EXPECT_WETH="0xd0a06b12ac47863b5c7be4185c2deaad1c61557033f56c7d4ea74429cbb25e23"
EXPECT_ROUTER="0xbb90113d2f9a5e9b7feb15a1d1fff06c1ee1575b3f9b1181778ffd0cf633e7ea"
EXPECT_POOL="0x31db7d4c779c6fbf53736f5cf086e62ac0414988a02ffe43e5db9d0516cd1b16"

chain_id=$(cast chain-id --rpc-url "$READ_RPC_URL")
if [[ "$chain_id" != "1" ]]; then
  echo "ABORT: chain id=$chain_id expected 1 (Ethereum mainnet)" >&2
  exit 1
fi
head=$(cast block-number --rpc-url "$READ_RPC_URL")
check_codehash() {
  local addr="$1" expect="$2" label="$3"
  local code actual
  code=$(cast code "$addr" --block "$FORK_BLOCK" --rpc-url "$READ_RPC_URL")
  actual=$(cast keccak "$code")
  if [[ "$actual" != "$expect" ]]; then
    echo "ABORT: $label codehash $actual expected $expect at block $FORK_BLOCK" >&2
    exit 1
  fi
}
check_codehash "$DAILY3" "$EXPECT_DAILY3" "DAILY3 proxy"
check_codehash "$DEAI" "$EXPECT_DEAI" "DEAI proxy"
check_codehash "$WETH" "$EXPECT_WETH" "WETH"
check_codehash "$ROUTER" "$EXPECT_ROUTER" "Uniswap V3 SwapRouter"
check_codehash "$POOL" "$EXPECT_POOL" "Uniswap V3 DEAI/WETH pool"
# implementation slot must still be the verified DailyVesting impl
impl_slot=$(cast storage "$DAILY3" "$IMPL_SLOT" --block "$FORK_BLOCK" --rpc-url "$READ_RPC_URL")
impl_addr="0x${impl_slot:26}"
if [[ "$(echo "$impl_addr" | tr 'A-Z' 'a-z')" != "0x35aa68e3ffc13e5732fc6f03a1e1f2ddc35a8802" ]]; then
  echo "ABORT: DAILY3 implementation changed: $impl_addr" >&2
  exit 1
fi
check_codehash "$impl_addr" "$EXPECT_DAILY_IMPL" "DailyVesting impl"

stopped=$(cast call "$DAILY3" "isVestingStop()(bool)" --block "$FORK_BLOCK" --rpc-url "$READ_RPC_URL")
lock=$(cast call "$DAILY3" "lockPeriod()(uint256)" --block "$FORK_BLOCK" --rpc-url "$READ_RPC_URL" | awk '{print $1}')
apy=$(cast call "$DAILY3" "APY()(uint256)" --block "$FORK_BLOCK" --rpc-url "$READ_RPC_URL" | awk '{print $1}')
vault_bal=$(cast call "$DEAI" "balanceOf(address)(uint256)" "$DAILY3" --block "$FORK_BLOCK" --rpc-url "$READ_RPC_URL" | awk '{print $1}')
pool_weth=$(cast call "$WETH" "balanceOf(address)(uint256)" "$POOL" --block "$FORK_BLOCK" --rpc-url "$READ_RPC_URL" | awk '{print $1}')

echo "EX-419 preflight (Ethereum mainnet chain_id=$chain_id latest_block=$head fork_block=$FORK_BLOCK)"
echo "  DAILY3=$DAILY3 impl=$impl_addr isVestingStop=$stopped lockPeriod=$lock APY_1e27=$apy"
echo "  DAILY3 DEAI balance=$vault_bal (raw wei)  Pool WETH balance=$pool_weth (raw wei)"
echo "  planned STAKE_WEI=$STAKE_WEI (0.3115 ETH default; \$500 budget cap = 0.3115 ETH + gas)"
if [[ "$stopped" != "false" ]]; then
  echo "ABORT: DailyVesting isVestingStop=true (owner paused staking/claims)" >&2
  exit 1
fi
if [[ "$lock" != "23667687" || "$apy" != "250000000000000000000000000" ]]; then
  echo "ABORT: DAILY3 lockPeriod/APY changed from 23667687 / 25e25" >&2
  exit 1
fi
if (( vault_bal < 300000000000000000000000 )); then
  echo "ABORT: DAILY3 DEAI balance < 300,000 DEAI; insufficient to pay expected ~222k DEAI interest plus principal" >&2
  exit 1
fi
if (( pool_weth < 500000000000000000 )); then
  echo "ABORT: Uniswap V3 pool WETH liquidity < 0.5 WETH" >&2
  exit 1
fi
echo "  Preflight PASS. Maturity from a stake now = now + ${lock}s = $(python3 - "$lock" <<'PY'
import sys,time,datetime
print(datetime.datetime.fromtimestamp(int(time.time())+int(sys.argv[1]),datetime.timezone.utc).isoformat())
PY
)"

if [[ "$MODE" == "--preflight" ]]; then
  exit 0
fi

echo "  mode=DRY_RUN: simulating wrap->swap->stake->warp lock->claim->swap->unwrap on fork at block $FORK_BLOCK"
FOUNDRY_OUT="${TMPDIR:-/tmp}/ex419_forge_out" FOUNDRY_CACHE_PATH="${TMPDIR:-/tmp}/ex419_forge_cache" \
  PHASE=dryrun STAKE_WEI="$STAKE_WEI" \
  forge script src/EX419Cycle.s.sol:EX419Cycle --fork-url "$READ_RPC_URL" --fork-block-number "$FORK_BLOCK" -vv
echo "DRY-RUN complete. No transaction signed or broadcast."
