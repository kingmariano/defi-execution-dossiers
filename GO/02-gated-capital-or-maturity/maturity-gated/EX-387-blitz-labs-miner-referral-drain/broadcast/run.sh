#!/usr/bin/env bash
# EX-387 Blitz Labs BlitzMiner (BSC chain id 56) guarded launcher.
# DEFAULT = DRY-RUN (no key, no tx signed/broadcast): fork recheck at pinned block.
# VERDICT GO / maturity_gated: 25-day earliest net>=$5 (day27 recommended $6.33; max $41.89).
# Broadcast requires --broadcast + OP + CONFIRM_BROADCAST=YES + PRIVATE_KEY env only.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODE="${1:---dry-run}"
if [[ "$MODE" != "--dry-run" && "$MODE" != "--broadcast" ]]; then echo "Usage: $0 [--dry-run|--broadcast]" >&2; exit 2; fi
RPC_URL="${PRIVATE_RPC_URL:-${RPC_URL:-https://bsc-mainnet.public.blastapi.io}}"
CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
[[ "$CHAIN" == "56" ]] || { echo "ABORT: chain id $CHAIN != 56 (BSC)" >&2; exit 3; }
MINER=0xa03a23450662Bdb4A37fCe0d5910a17EB9512e12
TIMER=0x27b68Da124A01b1d633e7F5DA196e12Fc0644BCa
BUSD=0xe9e7CEA3DedcA5984780Bafc599bD69ADd087D56
OWNER=0x3E3f226455119d58574D7C4b9F0Fdaa25209dd46
check_hash() { local a="$1" e="$2" n="$3" g; g=$(cast codehash --rpc-url "$RPC_URL" "$a"); [[ "$g" == "$e" ]] || { echo "ABORT: $n codehash $g != $e" >&2; exit 4; }; }
check_hash "$MINER" 0x2e385321ea020a2ab3883e2eaf8caed27b55118b68c6317d7be90b73e73df690 BlitzMiner
check_hash "$TIMER" 0x6920d40d417bc55824ade390964cf6bc181b8677de6a75881a1653c1ac1bbec3 BlitzMinerTimer
check_hash "$BUSD" 0xd2417b9d5d4dab7c4b4aeeb9913a3e3e8d25c1a426849a8abdb5575d96e5dfcd BUSD
THR=$(cast call "$MINER" "COMPOUND_FOR_NO_TAX_WITHDRAWAL()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
[[ "$THR" == "2" ]] || { echo "ABORT: live COMPOUND_FOR_NO_TAX_WITHDRAWAL=$THR (expected 2; recompute strategy)" >&2; exit 4; }
POOL=$(cast call "$BUSD" "balanceOf(address)(uint256)" "$MINER" --rpc-url "$RPC_URL" | awk '{print $1}')
TIMERBAL=$(cast call "$BUSD" "balanceOf(address)(uint256)" "$TIMER" --rpc-url "$RPC_URL" | awk '{print $1}')
BLOCK=$(cast block-number --rpc-url "$RPC_URL")
echo "EX-387 preflight block=$BLOCK chain=$CHAIN gasPriceWei=$(cast gas-price --rpc-url "$RPC_URL")"
echo "  miner_BUSD=$POOL timer_BUSD=$TIMERBAL threshold=$THR owner=$(cast call $MINER 'owner()(address)' --rpc-url $RPC_URL)"
echo "  maturity: day25 net \$5.13 (earliest >=5 at 0.05 gwei); day27 net \$6.33 recommended; max \$41.89 day145"
echo "  explorer: https://bscscan.com/address/$MINER"

if [[ "$MODE" == "--dry-run" ]]; then
  echo "DRY-RUN: fork recheck at pinned block 142306078 (no transaction signed/broadcast)"
  cd "$SCRIPT_DIR"
  BSC_RPC="$RPC_URL" PIN="${PIN:-142306078}" forge test --match-path test/EX387Fork.t.sol -vv
  DRY_RUN=1 OP=status forge script script/EX387BlitzMiner.s.sol:EX387BlitzMiner --rpc-url "$RPC_URL" -vv
  echo "DRY-RUN complete. No transaction signed or broadcast."
  exit 0
fi

[[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 7; }
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env required" >&2; exit 2; }
if [[ "$RPC_URL" == *"dkey="* || "$RPC_URL" == *"apikey="* || "$RPC_URL" == *"/v2/"* ]]; then echo "ABORT: key-bearing URL refused; use keyless RPC_URL or PRIVATE_RPC_URL" >&2; exit 7; fi
OP="${OP:-status}"
case "$OP" in
  approve|buy|compound|sell) ;;
  *) echo "ABORT: OP must be approve|buy|compound|sell for broadcast" >&2; exit 2 ;;
esac
export DRY_RUN=0 OP RPC_URL
cd "$SCRIPT_DIR"
forge script script/EX387BlitzMiner.s.sol:EX387BlitzMiner --rpc-url "$RPC_URL" --broadcast --slow -vvvv
