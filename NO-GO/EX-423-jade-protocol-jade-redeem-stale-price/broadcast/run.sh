#!/usr/bin/env bash
# EX-423 Jade Protocol BSC JadeRedeem stale-price dust — guarded runner.
# DEFAULT IS DRY-RUN / FORK SIMULATION (no key needed, no broadcast).
# Broadcast requires --broadcast AND CONFIRM_BROADCAST=YES AND PRIVATE_KEY env.
# Never put keys or key-bearing RPC URLs in files or shell history.
# Env names: RPC_URL (keyless default), PRIVATE_RPC_URL (optional private route), PRIVATE_KEY (broadcast only).
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RPC_URL="${PRIVATE_RPC_URL:-${RPC_URL:-https://bsc-rpc.publicnode.com}}"
if [[ "$RPC_URL" == *"dkey="* || "$RPC_URL" == *"apikey="* || "$RPC_URL" == *"/v2/"* || "$RPC_URL" == *"api-key"* ]]; then
  echo "ABORT: key-bearing RPC URL refused; use keyless RPC_URL or PRIVATE_RPC_URL with env-only secret" >&2; exit 7
fi
CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$CHAIN" != "56" ]]; then echo "ABORT: chain id $CHAIN != 56 (BSC)" >&2; exit 3; fi
REDEEM=0x169169A50d9a8fbF99EDacF9aA10297e2b3C92DD
IMPL=0x06f43796d0193c3949921cb904a26bab558636db
BUSD=0xe9e7CEA3DedcA5984780Bafc599bD69ADd087D56
check_hash() {
  local addr="$1" want="$2" got
  got=$(cast code "$addr" --rpc-url "$RPC_URL" | cast keccak)
  if [[ "$got" != "$want" ]]; then echo "ABORT: code hash changed at $addr ($got != $want)" >&2; exit 4; fi
}
check_hash "$REDEEM" 0x2a8ff25215bc559bff850acd857367c4e2d75039c060ecd605c4d1eb4b2f3141
check_hash "$IMPL"   0xf250ffc20d086003ae76a146d51ff863ef9ad5a62f7808a4f4dcb85139f838a1
BAL=$(cast call "$BUSD" "balanceOf(address)(uint256)" "$REDEEM" --rpc-url "$RPC_URL" | awk '{print $1}')
echo "preflight: chain=56 JadeRedeem=$REDEEM BUSD_residual_raw=$BAL (hard cap < \$0.032; NO-GO economically)"
if (( BAL < 32000000000000000 )); then echo "ABORT: residual below 0.032 BUSD; opportunity gone" >&2; exit 5; fi
BROADCAST=0
for arg in "$@"; do if [[ "$arg" == "--broadcast" ]]; then BROADCAST=1; fi; done
cd "$SCRIPT_DIR"
if [[ "$BROADCAST" != "1" ]]; then
  echo "DRY-RUN: no transaction broadcast (default)"
  export RPC_URL DRY_RUN=1
  exec forge script script/JadeRedeemDust.s.sol:JadeRedeemDust --rpc-url "$RPC_URL" -vv
fi
if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 7; fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "ABORT: PRIVATE_KEY env required for broadcast" >&2; exit 2; fi
SIGNER=$(cast wallet address --private-key "$PRIVATE_KEY")
echo "broadcast signer: $SIGNER"
export RPC_URL DRY_RUN=0
exec forge script script/JadeRedeemDust.s.sol:JadeRedeemDust --rpc-url "$RPC_URL" --broadcast --slow -vvvv
