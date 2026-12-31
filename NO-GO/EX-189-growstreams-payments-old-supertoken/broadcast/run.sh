#!/usr/bin/env bash
# EX-189 guarded launcher — GrowStreams old gVARA SuperToken (Vara Network).
# VERDICT: NO-GO (live net ~74.7 VARA / ~$0.025 on-chain; bridge/CEX repatriation uneconomic; <$5).
# Default: --dry-run (read-only, no key needed, nothing signed/sent).
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:---dry-run}"
if [[ "$MODE" != "--dry-run" && "$MODE" != "--broadcast" ]]; then
  echo "Usage: $0 [--dry-run|--broadcast]" >&2
  exit 2
fi
export VARA_RPC_URL="${VARA_RPC_URL:-$([[ "$MODE" == "--broadcast" ]] && echo wss://rpc.vara.network || echo https://rpc.vara.network)}"

if [[ "$MODE" == "--dry-run" ]]; then
  python3 exploit.py --dry-run
  exit 0
fi

# Broadcast gates (explicit env confirmation; keys read from env only, never printed)
if [[ "${CONFIRM_BROADCAST:-}" != "I_UNDERSTAND_SEND_VARA_TX" ]]; then
  echo "ABORT: --broadcast requires CONFIRM_BROADCAST=I_UNDERSTAND_SEND_VARA_TX" >&2
  exit 3
fi
if [[ "${ACKNOWLEDGE_NO_GO:-}" != "YES_I_UNDERSTAND_BELOW_5_USD" ]]; then
  echo "ABORT: NO-GO verdict; also set ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_BELOW_5_USD" >&2
  exit 3
fi
if [[ -z "${PRIVATE_KEY:-}" || -z "${RECEIVER_PRIVATE_KEY:-}" ]]; then
  echo "ABORT: PRIVATE_KEY (sender A) and RECEIVER_PRIVATE_KEY (receiver B) must be in env" >&2
  exit 3
fi
python3 exploit.py --broadcast
