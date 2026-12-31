#!/usr/bin/env bash
# EX-106 OnyxDAO - guarded launcher (Arbitrum One / chain id 42161).
# Default = DRY-RUN simulation (no transaction broadcast).
# Live broadcast requires: --broadcast AND CONFIRM_BROADCAST=YES AND PRIVATE_RPC_URL.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [[ "${1:-}" == "--broadcast" ]]; then MODE="broadcast"; shift || true; elif [[ "${1:-}" == "--dry-run" ]]; then shift || true; fi
if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES" ]] || { echo "ABORT: live broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 2; }
  [[ -n "${PRIVATE_RPC_URL:-}" ]] || { echo "ABORT: live broadcast requires PRIVATE_RPC_URL (e.g. Arbitrum sequencer https://arb1.sequencer.arbitrum.io/rpc or private relay)" >&2; exit 2; }
fi
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env var required (never commit it)" >&2; exit 2; }
[[ -n "${RPC_URL:-}" ]] || { echo "ABORT: RPC_URL env var required for preflight/simulation" >&2; exit 2; }

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL")"
[[ "$CHAIN_ID" == "42161" ]] || { echo "ABORT: RPC_URL chain id is $CHAIN_ID, expected 42161 (Arbitrum One)" >&2; exit 2; }

SIGNER="$(cast wallet address --private-key "$PRIVATE_KEY")"
echo "Signer: $SIGNER"
ONYX2=0x8605B705159646D86C003E8Ebb171ef91b9b0B9B
VAULT2=0xAdF5863c964e78cebe93c201179923Bc957317dd
SUPPLY="$(cast call $ONYX2 'totalSupply()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
CAP="$(cast call $ONYX2 'cap()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
PAUSED="$(cast call $VAULT2 'paused()(bool)' --rpc-url "$RPC_URL")"
PAIR_WETH="$(cast call 0x82aF49447D8a07e3bd95BD0d56f35241523fBab1 'balanceOf(address)(uint256)' 0x4d3fa63b65A3d2C38ac1606718E55F7819ea0E2A --rpc-url "$RPC_URL" | awk '{print $1}')"
[[ "$PAUSED" == "false" ]] || { echo "ABORT: vault paused" >&2; exit 2; }
[[ "$SUPPLY" =~ ^[0-9]+$ && "$CAP" =~ ^[0-9]+$ ]] || { echo "ABORT: bad supply/cap read" >&2; exit 2; }
python3 -c "import sys; sys.exit(0 if int('$SUPPLY') < int('$CAP') else 1)" || { echo "ABORT: ONYX2 already at cap ($SUPPLY/$CAP); harvest already executed" >&2; exit 2; }
python3 -c "import sys; sys.exit(0 if int('$PAIR_WETH') > 0 else 1)" || { echo "ABORT: pair WETH liquidity is zero" >&2; exit 2; }
REMAIN="$(python3 -c "print(int('$CAP')-int('$SUPPLY'))")"
echo "Preflight OK: chain=42161 supply=$SUPPLY cap=$CAP remaining=$REMAIN vaultPaused=$PAUSED pairWETH=$PAIR_WETH"

if [[ "$MODE" == "broadcast" ]]; then
  PRIV_CHAIN="$(cast chain-id --rpc-url "$PRIVATE_RPC_URL")"
  [[ "$PRIV_CHAIN" == "42161" ]] || { echo "ABORT: PRIVATE_RPC_URL chain id $PRIV_CHAIN != 42161" >&2; exit 2; }
  echo "LIVE BROADCAST MODE via private RPC; keys are read from env only."
  DRY_RUN=0 CONFIRM_BROADCAST=YES forge script script/Execute.s.sol:Execute --rpc-url "$PRIVATE_RPC_URL" --broadcast --slow -vvvv
else
  echo "DRY-RUN MODE: simulating on RPC_URL; no transaction will be broadcast."
  DRY_RUN=1 CONFIRM_BROADCAST= forge script script/Execute.s.sol:Execute --rpc-url "$RPC_URL" -vvvv
fi
