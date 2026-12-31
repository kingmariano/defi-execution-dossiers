#!/usr/bin/env bash
# EX-94 Obyte Friends (Obyte DAG, non-EVM) — guarded read-only/executor wrapper.
# Default = --dry-run (read-only hub calls, no key needed). NO-GO package.
set -euo pipefail
cd "$(dirname "$0")"

cmd="${1:---dry-run}"
case "$cmd" in
  --dry-run|preflight)
    node obyte_execute.cjs --dry-run
    ;;
  --broadcast)
    step="${2:-}"
    if [[ ! "$step" =~ ^(deposit-r|deposit-f|withdraw-f|cycle-f|replace-r)$ ]]; then
      echo "ABORT: usage: ./run.sh --broadcast {deposit-r|deposit-f|withdraw-f|cycle-f|replace-r} [arg]" >&2; exit 1
    fi
    if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
      echo "ABORT: set CONFIRM_BROADCAST=YES (EX-94 is NO-GO; expected realizable value ~\$0.10)" >&2; exit 2
    fi
    if [[ "${CONFIRM_NO_GO_OVERRIDE:-}" != "YES" ]]; then
      echo "ABORT: EX-94 is a NO-GO package; set CONFIRM_NO_GO_OVERRIDE=YES only for audit reproduction" >&2; exit 2
    fi
    for v in OBYTE_WIF_R OBYTE_WIF_F OBYTE_ADDRESS_R OBYTE_ADDRESS_F; do
      [[ -n "${!v:-}" ]] || { echo "ABORT: env $v required (never stored in files)" >&2; exit 2; }
    done
    : "${NODE_PATH:=/tmp/ex94-tx/node_modules}"
    if [[ ! -d "$NODE_PATH/obyte" ]]; then
      echo "ABORT: obyte library not found at NODE_PATH=$NODE_PATH" >&2
      echo "Install outside repo: npm install --prefix /tmp/ex94-tx obyte@0.2.1" >&2
      exit 1
    fi
    NODE_PATH="$NODE_PATH" node obyte_execute.cjs --broadcast "$step" "${3:-}"
    ;;
  *)
    echo "ABORT: unknown mode $cmd (use --dry-run or --broadcast <step>)" >&2; exit 2
    ;;
esac
