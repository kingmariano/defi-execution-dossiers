#!/usr/bin/env bash
# EX-424 Kronos DAO (Kaia chain id 8217) guarded runner for stale-emission backlog capture.
# DEFAULT IS DRY-RUN / FORK SIMULATION (no key needed, no broadcast).
# Broadcast requires --broadcast AND CONFIRM_BROADCAST=YES AND PRIVATE_KEY env.
# Env names: RPC_URL (keyless default), PRIVATE_RPC_URL (optional private route), PRIVATE_KEY (broadcast only),
#            SPEND_WEI (optional, default 400000000000000000000 = 400 KLAY optimal).
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RPC_URL="${PRIVATE_RPC_URL:-${RPC_URL:-https://archive-en.node.kaia.io}}"
if [[ "$RPC_URL" == *"dkey="* || "$RPC_URL" == *"apikey="* || "$RPC_URL" == *"/v2/"* || "$RPC_URL" == *"api-key"* ]]; then
  echo "ABORT: key-bearing RPC URL refused; use keyless RPC_URL or PRIVATE_RPC_URL with env-only secret" >&2; exit 7
fi
CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$CHAIN" != "8217" ]]; then echo "ABORT: chain id $CHAIN != 8217 (Kaia)" >&2; exit 3; fi
KRNO=0xD676e57Ca65b827fEb112AD81Ff738E7B6c1048d
SKRNO=0x6555F93f608980526B5cA79b3bE2d4EdadB5C562
STAKING=0x39281362641Da798De3801B23BFBA19155B57f13
DIST=0x9DeA4aCBD3DAa3807BfAF27d75E1D91f0CABad70
TREAS=0x03c812eE50e244909efE72e8c729976ACc5C16bb
PAIR=0x193ce4066aebe1911feb03425d4312a7b6514081
check_hash() {
  local addr="$1" want="$2" got
  got=$(cast code "$addr" --rpc-url "$RPC_URL" | cast keccak)
  if [[ "$got" != "$want" ]]; then echo "ABORT: code hash changed at $addr ($got != $want)" >&2; exit 4; fi
}
check_hash "$KRNO"    0xa8f05cb56c4bf084701e1f54fd6df2716e5d49c618dcde8c6cbe6c033eb781de
check_hash "$SKRNO"   0xc224dc3bf2e902c8f06f8d261510e3b8d217d7d77dab16ec0b5fb13cd25273e1
check_hash "$STAKING" 0x68cd0de1b145f213dc96b373960ec28e3dd9ed4eaf4b8a87fa40e64b5489b268
check_hash "$DIST"    0xdd2215bf4a758a12af0103fef9724ddcd336ceb00cc1b9bedb6a912efc101d89
check_hash "$TREAS"   0x986e46d336434fd9fab7d90284d65f6e0c0533239c94e735501002fb92e76ded
WARMUP=$(cast call "$STAKING" "warmupPeriod()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
SUPPLY=$(cast call "$KRNO" "totalSupply()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
STK=$(cast call "$KRNO" "balanceOf(address)(uint256)" "$STAKING" --rpc-url "$RPC_URL" | awk '{print $1}')
EXCESS=$(cast call "$TREAS" "excessReserves()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
POOLK=$(cast balance "$PAIR" --rpc-url "$RPC_URL")
POOLK2=$(cast call "$KRNO" "balanceOf(address)(uint256)" "$PAIR" --rpc-url "$RPC_URL" | awk '{print $1}')
echo "preflight: chain=8217 warmup=$WARMUP totalSupply=$SUPPLY stakingKRNO=$STK excessReserves=$EXCESS poolKLAY=$POOLK poolKRNO=$POOLK2"
echo "economic hard cap: pool holds $(python3 -c "print($POOLK/1e18)") KLAY = ~\$0.81 < \$5; NO-GO economically"
if [[ "$WARMUP" != "0" || "$SUPPLY" != "5995190403436826" || "$STK" != "5487951328945135" || "$EXCESS" != "6732215881159710" || "$POOLK" != "33155148785507234814" || "$POOLK2" != "4787465933444" ]]; then
  echo "ABORT: live state differs from pinned vulnerable state (backlog claimed or pool/state changed)" >&2; exit 5
fi
SPEND_WEI="${SPEND_WEI:-400000000000000000000}"
BROADCAST=0
for arg in "$@"; do if [[ "$arg" == "--broadcast" ]]; then BROADCAST=1; fi; done
cd "$SCRIPT_DIR"
if [[ "$BROADCAST" != "1" ]]; then
  echo "DRY-RUN: no transaction broadcast (default); SPEND_WEI=$SPEND_WEI"
  export RPC_URL DRY_RUN=1 SPEND_WEI
  exec forge script script/KronosEmission.s.sol:KronosExploit --rpc-url "$RPC_URL" -vv
fi
if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 7; fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "ABORT: PRIVATE_KEY env required for broadcast" >&2; exit 2; fi
SIGNER=$(cast wallet address --private-key "$PRIVATE_KEY")
echo "broadcast signer: $SIGNER"
export RPC_URL DRY_RUN=0 SPEND_WEI
exec forge script script/KronosEmission.s.sol:KronosExploit --rpc-url "$RPC_URL" --broadcast --slow -vvvv
