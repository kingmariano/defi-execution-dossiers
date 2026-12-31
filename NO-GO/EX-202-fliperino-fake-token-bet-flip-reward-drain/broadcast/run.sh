#!/usr/bin/env bash
# EX-202 Fliperino - guarded launcher (EthereumPoW, chain id 10001)
# Default = DRY-RUN simulation. No broadcast without --broadcast + CONFIRM_BROADCAST=YES.
# NO-GO: best net ~$0.52 (<$5); FLIP has no observable market exit.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --broadcast) MODE="broadcast"; shift ;;
    --dry-run) MODE="dry-run"; shift ;;
    *) echo "ABORT: unknown arg $1" >&2; exit 2 ;;
  esac
done
[[ -n "${RPC_URL:-}" ]] || { echo "ABORT: RPC_URL env var required (EthereumPoW chain 10001 RPC; not stored in files)" >&2; exit 2; }
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "10001" ]] || { echo "ABORT: RPC_URL chain id $CHAIN_ID != 10001 (EthereumPoW)" >&2; exit 2; }
V2FLIP="$(cast call 0x82C0280AE03417c1dFa685a798c9Db193C922F7c 'balanceOf(address)(uint256)' 0x877929914e9854066FC4f1d4B1db2f8b029FeB79 --rpc-url "$RPC_URL" | awk '{print $1}')"
E124BAL="$(cast balance 0xE124E2f50CdCcccEe8Ec30eF9408Ab6638cB1F9c --rpc-url "$RPC_URL")"
[[ "$V2FLIP" =~ ^[0-9]+$ ]] && python3 -c "import sys; sys.exit(0 if int(sys.argv[1]) >= 10**20 else 1)" "$V2FLIP" || { echo "ABORT: V2 FLIP inventory $V2FLIP < 100e18" >&2; exit 2; }
[[ "$E124BAL" =~ ^[0-9]+$ ]] && python3 -c "import sys; sys.exit(0 if int(sys.argv[1]) > 0 else 1)" "$E124BAL" || { echo "ABORT: E124 ETHW pool empty" >&2; exit 2; }
GASPRICE="$(cast gas-price --rpc-url "$RPC_URL")"
echo "Preflight OK: chain=10001 V2_FLIP=$V2FLIP E124_ETHW_wei=$E124BAL gasPriceWei=$GASPRICE"

if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 2; }
  [[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: broadcast requires PRIVATE_KEY env var (never stored in files)" >&2; exit 2; }
  SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
  BAL="$(cast balance "$SENDER" --rpc-url "$RPC_URL")"
  echo "LIVE BROADCAST MODE: chain=10001 sender=$SENDER balanceWei=$BAL (no keys printed)"
  if ! python3 -c "import sys; sys.exit(0 if int(sys.argv[1]) >= 10**15 else 1)" "$BAL"; then echo "ABORT: sender needs >=0.001 ETHW for gas (mock deploy + bet + optional claim)" >&2; exit 2; fi
  EXECUTION_DRY_RUN=false forge script script/EX202Drain.s.sol:EX202Drain --rpc-url "$RPC_URL" --broadcast -vvvv
else
  SENDER="${SENDER_ADDRESS:-0x000000000000000000000000000000000000bEEF}"
  echo "DRY-RUN MODE: simulating from $SENDER with local cheat-funded ETHW; no broadcast."
  SENDER_ADDRESS="$SENDER" EXECUTION_DRY_RUN=true forge script script/EX202Drain.s.sol:EX202Drain --rpc-url "$RPC_URL" --sender "$SENDER" --skip-simulation -vvvv
fi
