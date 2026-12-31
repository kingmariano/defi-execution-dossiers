#!/usr/bin/env bash
# EX-412 RoyalBet LiquidityVault — guarded runner (dry-run default; never prints keys).
set -euo pipefail
cd "$(dirname "$0")"

: "${POLYGON_RPC:?Set POLYGON_RPC to a Polygon mainnet RPC URL (env name only; do not commit URLs with keys)}"
: "${PRIVATE_KEY:?Set PRIVATE_KEY. For dry-run any 32-byte hex dummy key works; no tx is broadcast without CONFIRM_BROADCAST=YES}"

if [[ "${CONFIRM_BROADCAST:-NO}" == "YES" ]]; then
  echo "[BROADCAST] CONFIRM_BROADCAST=YES — sending real Polygon transactions via forge script --broadcast"
  echo "[BROADCAST] Abort now with Ctrl-C unless you intend to spend gas."
  forge script script/Exploit.s.sol:Exploit --rpc-url "$POLYGON_RPC" --broadcast -vvvv
else
  echo "[DRY-RUN] forge script simulation only (no --broadcast). Set CONFIRM_BROADCAST=YES to broadcast."
  forge script script/Exploit.s.sol:Exploit --rpc-url "$POLYGON_RPC" -vvvv
fi
