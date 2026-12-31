#!/usr/bin/env bash
# EX-362 LoTerra governance -> ALTE jackpot — guarded runner (Terra Classic columbus-5).
# Default: DRY-RUN (preflight + message plan only; no key read for dry-run, no signing, no broadcast).
# Broadcast requires --broadcast AND CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX362 AND PRIVATE_KEY or MNEMONIC in env.
set -euo pipefail
cd "$(dirname "$0")"
STAGE="${1:-}"; shift || true
if [ -z "$STAGE" ]; then echo "usage: ./run.sh <acquire-lota|setup|present|play1|register|play2|claim|collect|swap> [--broadcast]"; exit 2; fi
MODE="dry-run"; ARGS=()
for a in "$@"; do
  if [ "$a" = "--broadcast" ]; then MODE="broadcast"; ARGS+=("--broadcast"); else ARGS+=("$a"); fi
done
if [ ! -d node_modules ]; then
  echo "ERROR: Node dependencies not installed in this directory. Run: npm install (needs network)." >&2
  exit 1
fi
if [ "$MODE" = "broadcast" ]; then
  [ "${CONFIRM_BROADCAST:-}" = "YES_I_UNDERSTAND_EX362" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX362"; exit 1; }
  [ -n "${PRIVATE_KEY:-}${MNEMONIC:-}" ] || { echo "ABORT: set PRIVATE_KEY or MNEMONIC in env (never echo); not read in dry-run"; exit 1; }
  echo "BROADCAST MODE: stage=$STAGE (key from env, not printed)"
else
  : "${SENDER:?set SENDER to your Terra Classic address for dry-run (or set PRIVATE_KEY and use --broadcast)}"
  echo "DRY-RUN MODE: stage=$STAGE (no signing, no broadcast)"
fi
export TERRA_RPC_URL="${TERRA_RPC_URL:-https://terra-classic-rpc.publicnode.com}"
export TERRA_LCD_URL="${TERRA_LCD_URL:-https://terra-classic-lcd.publicnode.com}"
exec node main.mjs "$STAGE" "${ARGS[@]:-}"
