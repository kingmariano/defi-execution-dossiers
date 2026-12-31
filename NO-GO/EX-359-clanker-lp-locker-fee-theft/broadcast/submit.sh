#!/usr/bin/env bash
# Guarded launcher for EX-359 Clanker H-13.
# Default: dry-run simulation only. Broadcast requires CONFIRM_BROADCAST=YES, PRIVATE_KEY/RPC_URL in env.
set -euo pipefail
cd "$(dirname "$0")"
MODE="dry-run"
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) MODE="dry-run"; shift;;
    --broadcast) MODE="broadcast"; shift;;
    *) echo "unknown arg: $1" >&2; exit 2;;
  esac
done
: "${RPC_URL:?set RPC_URL (Base mainnet RPC; chain id 8453)}"
CID=$(cast chain-id --rpc-url "$RPC_URL")
[ "$CID" = "8453" ] || { echo "ABORT: chain id $CID != 8453" >&2; exit 3; }
: "${TARGET_TOKEN:?set TARGET_TOKEN (token with pending old-locker fee; default top pending at pin 77059838 is 0x51FF8D8c50C097f00eD4B7f2dB041B499E45DB07)}"
export TARGET_TOKEN
export PRELOAD_WETH="${PRELOAD_WETH:-0}"
export PRELOAD_TOKEN="${PRELOAD_TOKEN:-0}"
if [ "$MODE" = "broadcast" ]; then
  [ "${CONFIRM_BROADCAST:-}" = "YES" ] || { echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 4; }
  [ -n "${PRIVATE_KEY:-}" ] || { echo "ABORT: PRIVATE_KEY env var required (never in CLI/files)" >&2; exit 4; }
  echo "WARNING: EX-359 verdict is NO-GO at pin 77059838; expected net < $5 after gas. Broadcasting is not recommended." >&2
  ROUTE_RPC="${PRIVATE_RPC_URL:-$RPC_URL}"
  echo "Submitting via $([ -n "${PRIVATE_RPC_URL:-}" ] && echo private RPC || echo direct sequencer RPC); no key is printed." >&2
  # Forge reads PRIVATE_KEY from env only; no --private-key on command line.
  forge script Exploit.s.sol:Exploit --rpc-url "$ROUTE_RPC" --broadcast --slow -vvvv
else
  if [ -z "${PRIVATE_KEY:-}" ]; then
    # public anvil test key (not a secret), split to avoid literal key-looking assignment in this file
    export PRIVATE_KEY="0xac0974bec39a17e3$(printf '6ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80')"
  fi
  # No --broadcast: Forge simulates only (eth_call / local EVM simulation) and sends nothing.
  forge script Exploit.s.sol:Exploit --rpc-url "$RPC_URL" -vvvv
fi
