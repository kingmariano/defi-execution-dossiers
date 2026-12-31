#!/usr/bin/env bash
# EX-93 moto.fun graduation sandwich - guarded launcher.
# Default = DRY-RUN simulation; broadcast requires --broadcast AND CONFIRM_BROADCAST=YES
# AND PRIVATE_RPC_URL (Flashbots Protect / MEV Blocker / bloXroute / private builder RPC).
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [[ "${1:-}" == "--broadcast" ]]; then MODE="broadcast"; shift || true; elif [[ "${1:-}" == "--dry-run" ]]; then shift || true; fi
if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: live broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 2; }
  [[ -n "${PRIVATE_RPC_URL:-}" ]] || { echo "ABORT: live broadcast requires PRIVATE_RPC_URL (Flashbots Protect / MEV Blocker)" >&2; exit 2; }
fi
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env var required (never commit it)" >&2; exit 2; }
[[ -n "${RPC_URL:-}" ]] || { echo "ABORT: RPC_URL env var required for read/simulation (Ethereum mainnet)" >&2; exit 2; }
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "1" ]] || { echo "ABORT: RPC_URL chain id $CHAIN_ID != 1 (Ethereum mainnet)" >&2; exit 2; }

TARGET_TOKEN="${TARGET_TOKEN:-0x95F9203951D06abaB5EeEc516A8F526295Bc86Fe}"
FRONT_WETH="${FRONT_WETH:-0.0522ether}"
CURVE=0xb65b67e986d7B097652920d72202F2c78319BC2C
STATUS="$(cast call "$CURVE" 'curves(address)(uint112,uint112,uint8,bool,uint16)' "$TARGET_TOKEN" --rpc-url "$RPC_URL" --json | jq -r '.[2]')"
if [[ "$STATUS" != "2" ]]; then
  echo "ABORT: $TARGET_TOKEN is not Frozen (status=$STATUS; expected 2). No live trigger: 70 Trading / 6 Graduated / 0 Frozen at pin 26702554. See REPORT.md NO-GO." >&2
  exit 2
fi
export TARGET_TOKEN FRONT_WETH

if [[ "$MODE" == "broadcast" ]]; then
  PRIV_CHAIN="$(cast chain-id --rpc-url "$PRIVATE_RPC_URL")"
  [[ "$PRIV_CHAIN" == "1" ]] || { echo "ABORT: PRIVATE_RPC_URL chain id $PRIV_CHAIN != 1" >&2; exit 2; }
  echo "LIVE BROADCAST MODE via configured private RPC; no keys will be printed."
  DRY_RUN=0 forge script BroadcastSandwich.s.sol --rpc-url "$PRIVATE_RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN MODE: simulating on RPC_URL; no transaction will be broadcast."
  DRY_RUN=1 forge script BroadcastSandwich.s.sol --rpc-url "$RPC_URL" -vvvv
fi
