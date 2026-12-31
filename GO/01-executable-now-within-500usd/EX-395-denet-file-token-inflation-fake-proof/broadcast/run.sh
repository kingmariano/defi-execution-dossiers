#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?export RPC_URL (Polygon mainnet RPC; chain id 137)}"
: "${PRIVATE_KEY:?export PRIVATE_KEY (fresh attacker key for EX-395; never commit)}"
echo "[prepare] generating fresh proof constants for current blockhash"
python3 prepare.py
if [[ "${CONFIRM_BROADCAST:-NO}" == "YES" ]]; then
  echo "[broadcast] CONFIRM_BROADCAST=YES - broadcasting PoS exploit + exit swaps"
  forge script script/Exploit.s.sol:ExploitScript --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "[dry-run] simulating only; set CONFIRM_BROADCAST=YES to broadcast"
  echo "[dry-run] tip: SIMULATE_FUND=1 forgives the 25 DE seed and POL gas on the local fork only"
  forge script script/Exploit.s.sol:ExploitScript --rpc-url "$RPC_URL" -vvvv
fi
