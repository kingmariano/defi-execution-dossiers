#!/usr/bin/env bash
# EX-411 RobinLand (Robinhood Chain id 4663) guarded runner. VERDICT: NO-GO.
# DEFAULT IS DRY-RUN/FORK SIMULATION (no --broadcast, no key needed).
# Broadcast requires --broadcast AND CONFIRM_BROADCAST=YES AND
# ACKNOWLEDGE_NEGATIVE_EV=YES AND PRIVATE_KEY from env only. Never store keys.
# Env names: RPC_URL (keyless default), PRIVATE_RPC_URL (optional direct/sequencer),
#            PRIVATE_KEY, OP=simulate|attack, CONFIRM_BROADCAST=YES,
#            ACKNOWLEDGE_NEGATIVE_EV=YES.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RPC_URL="${PRIVATE_RPC_URL:-${RPC_URL:-https://rpc.mainnet.chain.robinhood.com}}"
OP="${OP:-simulate}"

if [[ "$RPC_URL" == *"dkey="* || "$RPC_URL" == *"apikey="* || "$RPC_URL" == *"/v2/"* || "$RPC_URL" == *"api-key"* ]]; then
  echo "ABORT: key-bearing RPC URL refused; use keyless RPC_URL or PRIVATE_RPC_URL" >&2; exit 7
fi
CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$CHAIN" != "4663" ]]; then echo "ABORT: chain id $CHAIN != 4663 (Robinhood Chain)" >&2; exit 3; fi

LAND=0xC492196998a04F716Fad2427cfCb58DD798f7385
FOREST=0x61011787860C7d06bBDb82F48261c2dcB28bb9EC
PM=0x8366a39CC670B4001A1121B8F6A443A643e40951
check_hash() {
  local addr="$1" want="$2" got
  got=$(cast code "$addr" --rpc-url "$RPC_URL" | cast keccak)
  if [[ "$got" != "$want" ]]; then echo "ABORT: code hash changed at $addr ($got != $want)" >&2; exit 4; fi
}
check_hash "$LAND" 0x8229435f321e93306060018160dc71243f167a26e01d31794bf9748f866600f9
check_hash "$FOREST" 0x1961a5104a0c2760de6b38c5b63dcd49f06f0cee85fd1c9c88367a3d3035ddac
check_hash "$PM" 0xbd3881180b547f5fe817545743cfb4343e96b1bc6640dcd70c106b0066e95626

QUOTE=$(cast call "$LAND" "quote(uint256)(uint256,uint256)" 482 --rpc-url "$RPC_URL" | tr '\n' ' ')
FEED=$(cast call 0x78F3556b67E17Df817D51Ef5a990cDaF09E8d3A9 "latestRoundData()(uint80,int256,uint256,uint256,uint80)" --rpc-url "$RPC_URL" | tr '\n' ' ')
echo "preflight: chain=4663 op=$OP quote482=$QUOTE feed=$FEED"
echo "WARNING: VERDICT NO-GO: no observable plot exit; execution is net-negative (see README)."

BROADCAST=0
for arg in "$@"; do if [[ "$arg" == "--broadcast" ]]; then BROADCAST=1; fi; done

cd "$SCRIPT_DIR"
if [[ "$BROADCAST" != "1" ]]; then
  echo "DRY-RUN: no transaction broadcast (default)"
  export RPC_URL OP DRY_RUN=1
  exec forge script script/RobinLandOps.s.sol:RobinLandOps --rpc-url "$RPC_URL" -vv
fi

if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 7; fi
if [[ "${ACKNOWLEDGE_NEGATIVE_EV:-}" != "YES" ]]; then echo "ABORT: NO-GO package requires ACKNOWLEDGE_NEGATIVE_EV=YES" >&2; exit 7; fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "ABORT: PRIVATE_KEY env required for broadcast" >&2; exit 2; fi
if [[ "$OP" != "attack" ]]; then echo "ABORT: broadcast OP must be attack (or use simulate dry-run)" >&2; exit 2; fi
SIGNER=$(cast wallet address --private-key "$PRIVATE_KEY")
BAL=$(cast balance "$SIGNER" --rpc-url "$RPC_URL")
if (( BAL < 5001000000000000000 )); then echo "ABORT: signer balance $BAL < 5.001 ETH needed for 5 ETH attack + gas" >&2; exit 6; fi
echo "broadcast signer: $SIGNER balance=$BAL (NO-GO acknowledged)"
export RPC_URL OP DRY_RUN=0
exec forge script script/RobinLandOps.s.sol:RobinLandOps --rpc-url "$RPC_URL" --broadcast --slow -vvvv
