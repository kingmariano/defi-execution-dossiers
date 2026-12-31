#!/usr/bin/env bash
# EX-241 Titan Exchange SponsorTipPayment over-credit - guarded launcher (Solana mainnet-beta)
# Default is read-only DRY-RUN simulation. Broadcast only with --broadcast + CONFIRM_BROADCAST=YES + key.
# NO-GO: sub-$5 value and onboarded-wallet/authority gate.
set -euo pipefail
cd "$(dirname "$0")"

: "${SOLANA_RPC_URL:?Set SOLANA_RPC_URL to a Solana mainnet-beta RPC endpoint (do not embed keys in files).}"
MODE="dry-run"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) MODE="dry-run"; shift ;;
    --broadcast) MODE="broadcast"; shift ;;
    *) echo "ABORT: unknown arg $1" >&2; exit 2 ;;
  esac
done

GENESIS="$(python3 - <<'PY'
import json, os, urllib.request
url=os.environ["SOLANA_RPC_URL"]
req=urllib.request.Request(url,data=json.dumps({"jsonrpc":"2.0","id":1,"method":"getGenesisHash","params":[]}).encode(),headers={"Content-Type":"application/json"})
print(json.load(urllib.request.urlopen(req,timeout=30))["result"])
PY
)"
[[ "$GENESIS" == "5eykt4UsFv8P8NJdTREpY1vzqKqZKvdpKuc147dw2N9d" ]] || { echo "ABORT: RPC genesis $GENESIS is not Solana mainnet-beta" >&2; exit 2; }

if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 2; }
  if [[ -z "${SOLANA_KEYPAIR_PATH:-}" && -z "${SOLANA_PRIVATE_KEY:-}" ]]; then
    echo "ABORT: broadcast requires SOLANA_KEYPAIR_PATH or SOLANA_PRIVATE_KEY in env" >&2; exit 2
  fi
  echo "LIVE BROADCAST MODE: signing with env key (never printed), sending batches sequentially." >&2
  python3 titan_sponsor_execute.py --broadcast
else
  if [[ -z "${SOLANA_USER_PUBKEY:-}" && -z "${SOLANA_KEYPAIR_PATH:-}" && -z "${SOLANA_PRIVATE_KEY:-}" ]]; then
    echo "ABORT: dry-run needs SOLANA_USER_PUBKEY (read-only onboarded wallet) or a key env" >&2; exit 2
  fi
  echo "DRY-RUN MODE: read-only simulateTransaction; no tx signed or sent." >&2
  python3 titan_sponsor_execute.py --dry-run
fi
