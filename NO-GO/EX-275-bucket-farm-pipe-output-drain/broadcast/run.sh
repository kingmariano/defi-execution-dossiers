#!/usr/bin/env bash
# EX-275 Bucket Farm (Sui) guarded gate probe. Dry-run by default; never prints keys.
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:---dry-run}"
if [[ "$MODE" == "--broadcast" ]]; then
  if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then
    echo "REFUSING broadcast: export CONFIRM_BROADCAST=YES only if live simulation passes." >&2
    exit 2
  fi
  if [[ -z "${SUI_PRIVATE_KEY:-}" ]]; then
    echo "REFUSING broadcast: SUI_PRIVATE_KEY is not set in the environment." >&2
    exit 2
  fi
  if [[ ! -d node_modules/@mysten/sui ]]; then
    echo "ERROR: install dependency locally in broadcast/ (npm install --no-save @mysten/sui@3.2.0) — node_modules is not shipped." >&2
    exit 1
  fi
  exec node run.mjs
else
  if [[ "$MODE" != "--dry-run" ]]; then
    echo "Usage: ./run.sh [--dry-run|--broadcast]" >&2
    exit 64
  fi
  if [[ ! -d node_modules/@mysten/sui ]]; then
    echo "ERROR: install dependency locally in broadcast/ (npm install --no-save @mysten/sui@3.2.0) — node_modules is not shipped." >&2
    exit 1
  fi
  echo "Dry-run EX-275 gate probe on Sui mainnet (no transactions sent)." >&2
  node run.mjs
fi
