#!/usr/bin/env bash
# EX-260 guarded launcher. Default = read-only --dry-run preflight (no key).
# NO-GO state at pin 198202797: target CW20 escrow balance is 0.
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:---dry-run}"
if [[ "$MODE" != "--dry-run" && "$MODE" != "--broadcast" ]]; then
  echo "Usage: $0 [--dry-run|--broadcast]" >&2
  exit 2
fi
export INJECTIVE_LCD="${INJECTIVE_LCD:-https://injective-rest.publicnode.com}"
export TARGET_CW20="${TARGET_CW20:-inj1zdj9kqnknztl2xclm5ssv25yre09f8908d4923}"
if [[ -z "${TARGET_CW20}" ]]; then echo "ABORT: TARGET_CW20 empty" >&2; exit 1; fi
if [[ "$MODE" == "--dry-run" ]]; then
  python3 execute.py --dry-run
  echo "DRY-RUN complete; no key loaded, nothing signed, nothing broadcast."
  exit 0
fi
if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND_EX260" ]]; then echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX260" >&2; exit 1; fi
if [[ "${ACKNOWLEDGE_NO_GO:-}" != "YES_I_ACCEPT_ZERO_ESCROW" ]]; then echo "ABORT: NO-GO package; set ACKNOWLEDGE_NO_GO=YES_I_ACCEPT_ZERO_ESCROW" >&2; exit 1; fi
if [[ -z "${PRIVATE_KEY:-}" && -z "${MNEMONIC:-}" ]]; then echo "ABORT: set PRIVATE_KEY or MNEMONIC env" >&2; exit 1; fi
python3 execute.py --broadcast
