#!/usr/bin/env bash
# EX-410 Revoluzion RDS (BSC chain id 56) guarded runner.
# DEFAULT IS DRY-RUN/FORK SIMULATION (no --broadcast, no key needed).
# Broadcasting requires --broadcast AND CONFIRM_BROADCAST=YES AND PRIVATE_KEY env.
# Never put keys or key-bearing RPC URLs in files or shell history.
# Env names: RPC_URL (keyless default), PRIVATE_RPC_URL (optional private mempool),
#            PRIVATE_KEY (broadcast only), OP=simulate|kickoff|buy|finalize|claim,
#            CONFIRM_BROADCAST=YES.
# Timeline: OP=kickoff (T0) -> wait >= 86,400s -> OP=buy (any time before endTime;
#           best near endTime to be last buyer) -> after endTime OP=finalize -> OP=claim.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RPC_URL="${PRIVATE_RPC_URL:-${RPC_URL:-https://bsc-rpc.publicnode.com}}"
OP="${OP:-simulate}"

if [[ "$RPC_URL" == *"dkey="* || "$RPC_URL" == *"apikey="* || "$RPC_URL" == *"/v2/"* || "$RPC_URL" == *"api-key"* ]]; then
  echo "ABORT: key-bearing RPC URL refused; use keyless RPC_URL or PRIVATE_RPC_URL" >&2; exit 7
fi
CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$CHAIN" != "56" ]]; then echo "ABORT: chain id $CHAIN != 56 (BSC)" >&2; exit 3; fi

RDS_BUSD=0xD4D1966740Dce06C0d1ca5C542e134BFB14062c8
RDS_USDT=0x2e1C15023B53B2e9C3d22ee7f3AB4Fa33a10d369
BUSD=0xe9e7CEA3DedcA5984780Bafc599bD69ADd087D56
USDT=0x55d398326f99059fF775485246999027B3197955

check_hash() {
  local addr="$1" want="$2" got
  got=$(cast code "$addr" --rpc-url "$RPC_URL" | cast keccak)
  if [[ "$got" != "$want" ]]; then echo "ABORT: code hash changed at $addr ($got != $want)" >&2; exit 4; fi
}
check_hash "$RDS_BUSD" 0x2d669da8e51be24bd3b64a482f297324a953e07a484f2f4becd6e65a27186c94
check_hash "$RDS_USDT" 0x95b346a2dedb6431865dd36f135c571f942901bf317f76604d4e65c1c1853ffc

BAL_BUSD=$(cast call "$BUSD" "balanceOf(address)(uint256)" "$RDS_BUSD" --rpc-url "$RPC_URL" | awk '{print $1}')
BAL_USDT=$(cast call "$USDT" "balanceOf(address)(uint256)" "$RDS_USDT" --rpc-url "$RPC_URL" | awk '{print $1}')
LOT_B=$(cast call "$RDS_BUSD" "currentLotteryId()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
LOT_U=$(cast call "$RDS_USDT" "currentLotteryId()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
echo "preflight: chain=56 op=$OP BUSD_pool_raw=$BAL_BUSD USDT_pool_raw=$BAL_USDT lotB=$LOT_B lotU=$LOT_U"

BROADCAST=0
for arg in "$@"; do if [[ "$arg" == "--broadcast" ]]; then BROADCAST=1; fi; done

cd "$SCRIPT_DIR"
if [[ "$BROADCAST" != "1" ]]; then
  echo "DRY-RUN: no transaction broadcast (default)"
  export RPC_URL OP DRY_RUN=1
  exec forge script script/RevoluzionRdsOps.s.sol:RevoluzionRdsOps --rpc-url "$RPC_URL" -vv
fi

if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 7; fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "ABORT: PRIVATE_KEY env required for broadcast" >&2; exit 2; fi
if [[ "$OP" == "kickoff" ]]; then
  if [[ "$BAL_BUSD" != "12017873679796658107" || "$BAL_USDT" != "4757405400000000001" || "$LOT_B" != "9" || "$LOT_U" != "4" ]]; then
    echo "ABORT: live state differs from pin (already kicked off/drained?)" >&2; exit 5
  fi
fi
if [[ "$OP" == "buy" ]]; then
  if [[ "$LOT_B" != "10" || "$LOT_U" != "5" ]]; then echo "ABORT: expected rounds 10/5; run OP=kickoff first" >&2; exit 5; fi
fi
if [[ "$OP" == "finalize" ]]; then
  if [[ "$LOT_B" != "10" || "$LOT_U" != "5" ]]; then echo "ABORT: expected rounds 10/5" >&2; exit 5; fi
fi
if [[ "$OP" == "claim" ]]; then
  if [[ "$LOT_B" != "11" || "$LOT_U" != "6" ]]; then echo "ABORT: expected rounds 11/6; run OP=finalize first" >&2; exit 5; fi
fi
SIGNER=$(cast wallet address --private-key "$PRIVATE_KEY")
echo "broadcast signer: $SIGNER"
export RPC_URL OP DRY_RUN=0
exec forge script script/RevoluzionRdsOps.s.sol:RevoluzionRdsOps --rpc-url "$RPC_URL" --broadcast --slow -vvvv
