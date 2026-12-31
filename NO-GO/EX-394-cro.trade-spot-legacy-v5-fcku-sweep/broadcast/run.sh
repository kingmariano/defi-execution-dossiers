#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC_URL:?export RPC_URL (Cronos mainnet RPC; chain id 25)}"
: "${PRIVATE_KEY:?export PRIVATE_KEY (signer key; never commit)}"
if [[ "${CONFIRM_BROADCAST:-NO}" == "YES" ]]; then
  echo "[broadcast] CONFIRM_BROADCAST=YES - broadcasting deployment+exploit"
  forge script script/Exploit.s.sol:ExploitScript --rpc-url "$RPC_URL" --broadcast -vvvv
else
  echo "[dry-run] simulating only; set CONFIRM_BROADCAST=YES to broadcast"
  forge script script/Exploit.s.sol:ExploitScript --rpc-url "$RPC_URL" -vvvv
fi
