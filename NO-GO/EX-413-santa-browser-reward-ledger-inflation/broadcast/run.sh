#!/usr/bin/env bash
# EX-413 Santa Browser Aptos — guarded runner (dry-run/preflight default; no keys needed).
set -euo pipefail
cd "$(dirname "$0")"
: "${APTOS_REST_URL:=https://fullnode.mainnet.aptoslabs.com/v1}"
export APTOS_REST_URL
python3 preflight.py

if [[ "${SIMULATE:-NO}" == "YES" ]]; then
  : "${APTOS_ACCOUNT_ADDRESS:?Set APTOS_ACCOUNT_ADDRESS for aptos move simulate}"
  echo "[SIMULATE] aptos move simulate (read-only; requires an aptos CLI profile config with a funded sender)"
  aptos move simulate \
    --function-id 0xa9bb3bd182a7b4d632c24299cbd0435450aca66a2180c1617ee823a66ec37266::event_store::santa_points \
    --args 'u64:[1000000000]' 'string:["exp_evt_1"]' 'u8:[1]' 'u8:[1]' 'string:["browsing reward"]' "u64:[$(date +%s)000000]" 'string:["batch_1"]' \
    --sender-account "$APTOS_ACCOUNT_ADDRESS" --url "$APTOS_REST_URL" --assume-yes
fi

if [[ "${CONFIRM_BROADCAST:-NO}" == "YES" ]]; then
  echo "[EX-413] CONFIRM_BROADCAST=YES is set, but this is a NO-GO package with no permissionless payout path. Refusing to broadcast; use submit.sh only if you explicitly override with I_UNDERSTAND_NO_PAYOUT=YES."
else
  echo "[DRY-RUN] Preflight complete. No transaction built, signed, or broadcast. Ledger inflation yields 0 coins without an admin-signed/off-chain claim (NO-GO)."
fi
