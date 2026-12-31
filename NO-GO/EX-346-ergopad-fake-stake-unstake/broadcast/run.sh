#!/usr/bin/env bash
# EX-346 ErgoPad — guarded wrapper. Default DRY-RUN (read-only preflight, no key, no tx).
# Modes: --dry-run (default), --simulate (offline exact-ErgoTree validation), --sign-dry-run, --broadcast.
set -euo pipefail
cd "$(dirname "$0")"
MODE="dry-run"
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) MODE="dry-run" ;;
    --simulate) MODE="simulate" ;;
    --sign-dry-run) MODE="sign-dry-run" ;;
    --broadcast) MODE="broadcast" ;;
    --help|-h)
      echo "Usage: ./run.sh [--dry-run|--simulate|--sign-dry-run|--broadcast]"
      echo "Default dry-run runs read-only preflight and prints NO-GO; no key needed."
      echo "--simulate runs cargo validator (ergopad-poc) on pinned live fixture data (no key)."
      echo "--sign-dry-run needs ATTACKER_MNEMONIC + ERGO_NODE_URL; builds/signs/validates 7 txs live, sends nothing."
      echo "--broadcast needs CONFIRM_BROADCAST=YES_EX346 + ALLOW_NOGO_EX346=YES + ATTACKER_MNEMONIC + ERGO_NODE_URL."
      echo "Env names only: ERGO_API_URL, ERGO_NODE_URL, ERGO_NODE_API_KEY, ATTACKER_MNEMONIC, CONFIRM_BROADCAST, ALLOW_NOGO_EX346."
      exit 0 ;;
    *) echo "ABORT: unknown argument $1" >&2; exit 2 ;;
  esac
  shift
done
if [ "$MODE" = "dry-run" ]; then
  exec python3 preflight_live.py
fi
if [ "$MODE" = "simulate" ]; then
  echo "OFFLINE SIMULATION against exact live ErgoTrees (pinned fixture) — no key, no tx"
  cd ergo_poc
  exec cargo run --bin ergopad-poc
fi
: "${ATTACKER_MNEMONIC:?ABORT: export ATTACKER_MNEMONIC in env only (never in a file)}"
: "${ERGO_NODE_URL:?ABORT: export ERGO_NODE_URL (your Ergo node REST URL)}"
if [ "$MODE" = "sign-dry-run" ]; then
  echo "LIVE SIGN DRY-RUN: building/signing/validating 7 txs against live state; NO submission"
  cd ergo_poc
  exec cargo run --bin signer -- live
fi
# broadcast hard gates (NO-GO double confirmation)
if [ "${CONFIRM_BROADCAST:-}" != "YES_EX346" ] || [ "${ALLOW_NOGO_EX346:-}" != "YES" ]; then
  echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES_EX346 AND ALLOW_NOGO_EX346=YES (NO-GO: net < \$1)" >&2
  exit 1
fi
python3 preflight_live.py
echo "BROADCAST ENABLED (NO-GO acknowledged): Ergo mainnet, 7 sequential txs via ERGO_NODE_URL"
cd ergo_poc
exec cargo run --bin signer -- live --broadcast
