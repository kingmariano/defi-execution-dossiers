#!/usr/bin/env bash
# EX-243 guarded launcher. Default = read-only dry-run simulation. NO-GO package.
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:---dry-run}"
if [[ "$MODE" != "--dry-run" && "$MODE" != "--broadcast" ]]; then
  echo "Usage: $0 [--dry-run|--broadcast]" >&2; exit 2
fi
: "${RECIPIENT:?set RECIPIENT to your receiving address}"
export VECHAIN_RPC_URL="${VECHAIN_RPC_URL:-https://mainnet.vechain.org}"
echo "EX-243 preflight: reading VeChainThor mainnet $VECHAIN_RPC_URL (no key needed for dry-run)"
echo "WARNING: NO-GO package. Fresh gross 0.02988 VET ~ \$0.000121 vs gas ~1.13 VTHO ~ \$0.000414 => negative net; no live funded approvals (0 pairs)."
if [[ "$MODE" == "--dry-run" ]]; then
  python3 script/vetrade_execute.py --dry-run
  exit 0
fi
: "${VECHAIN_PRIVATE_KEY:?set VECHAIN_PRIVATE_KEY env for --broadcast}"
[[ "${CONFIRM_BROADCAST:-}" == "YES_I_UNDERSTAND_EX243" ]] || { echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX243" >&2; exit 1; }
[[ "${ACKNOWLEDGE_NO_GO:-}" == "YES_I_ACCEPT_NEGATIVE_NET" ]] || { echo "ABORT: NO-GO package; set ACKNOWLEDGE_NO_GO=YES_I_ACCEPT_NEGATIVE_NET" >&2; exit 1; }
python3 script/vetrade_execute.py --broadcast
