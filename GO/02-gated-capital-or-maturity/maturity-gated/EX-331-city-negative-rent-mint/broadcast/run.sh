#!/usr/bin/env bash
# EX-331 City Obyte DAG — guarded wrapper. Default is read-only --dry-run.
set -euo pipefail
cd "$(dirname "$0")"

cmd="${1:---dry-run}"
case "$cmd" in
  --dry-run|--plan)
    node city_execute.cjs "$cmd"
    ;;
  --broadcast)
    step="${2:-}"
    if [[ -z "$step" ]]; then echo "usage: ./run.sh --broadcast {buy-plot-a|buy-plot-b|vote|commit|allocate|build-a|build-b|leave-a|leave-b} [arg]" >&2; exit 2; fi
    if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
      echo "ABORT: set CONFIRM_BROADCAST=YES only after reviewing REPORT.md" >&2; exit 2
    fi
    if [[ "${CONFIRM_MATURITY_LOCK:-}" != "YES" ]]; then
      echo "ABORT: EX-331 locks capital for 3 days in governance challenge; set CONFIRM_MATURITY_LOCK=YES" >&2; exit 2
    fi
    : "${NODE_PATH:=/tmp/ex331-tx/node_modules}"
    if [[ ! -d "$NODE_PATH/obyte" ]]; then
      echo "ABORT: obyte SDK not found at NODE_PATH=$NODE_PATH; install outside repo: npm install --prefix /tmp/ex331-tx obyte@0.2.1" >&2; exit 1
    fi
    NODE_PATH="$NODE_PATH" node city_execute.cjs --broadcast "$step" "${3:-}"
    ;;
  *)
    echo "usage: ./run.sh [--dry-run|--plan|--broadcast <step> [arg]]" >&2; exit 2
    ;;
esac
