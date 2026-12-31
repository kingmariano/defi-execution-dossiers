#!/usr/bin/env bash
# EX-256 SuiDollar Basis claim runner. Default = READ-ONLY dry-run simulation.
# Broadcast only via submit.sh (which requires explicit env confirmations).
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TMP="${TMPDIR:-/tmp}/ex256-suidollar-sdk"
mkdir -p "$TMP"
if [ ! -d "$TMP/node_modules/@mysten/sui" ]; then
  cp "$DIR/package.json" "$TMP/package.json"
  (cd "$TMP" && npm install --no-audit --no-fund --loglevel=error)
fi
cp "$DIR/claim.mjs" "$TMP/claim.mjs"
cd "$TMP"
exec node claim.mjs "$@"
