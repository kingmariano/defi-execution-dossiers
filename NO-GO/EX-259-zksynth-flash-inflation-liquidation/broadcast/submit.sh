#!/usr/bin/env bash
# EX-259 ZKSynth - guarded launcher (verdict NO-GO on economics).
# Default = DRY-RUN (forge simulation only, no broadcast).
# Broadcast requires --broadcast AND CONFIRM_BROADCAST=YES_ZKSYNTH_NOGO AND Arbitrum RPC.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [[ "${1:-}" == "--broadcast" ]]; then MODE="broadcast"; shift || true
elif [[ "${1:-}" == "--dry-run" ]]; then shift || true; fi

[[ -n "${RPC_URL:-}" ]] || { echo "ABORT: RPC_URL env var required (Arbitrum One chain id 42161)" >&2; exit 2; }
[[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY env var required (env only; never commit)" >&2; exit 2; }

CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL" 2>/dev/null || true)"
[[ "$CHAIN_ID" == "42161" ]] || { echo "ABORT: RPC_URL chain id '$CHAIN_ID' != 42161 (Arbitrum One)" >&2; exit 2; }

POOL_C="0x8d6E834277E4f513BacF83B0A87524c913eF8691"
POOL_F="0x0546458d110Dff9D394C0F4621423Bc8f009A779"
CUSD="0x1F865DEAa119f67d480c1019DA71eD06Fab18cE4"
FUSD="0x8A9e7607635144e89Ca9424ff5B73390843217ab"
fee_c="$(cast call "$CUSD" 'flashLoanFee()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
fee_f="$(cast call "$FUSD" 'flashLoanFee()(uint256)' --rpc-url "$RPC_URL" | awk '{print $1}')"
[[ "$fee_c" == "0" && "$fee_f" == "0" ]] || { echo "ABORT: flash fee changed ($fee_c/$fee_f)" >&2; exit 2; }
echo "Preflight OK: chain=42161, cUSD/fUSD flashLoanFee=0; NOTE verdict is NO-GO (~$1.78 net < $5)"

SEED_WEI="${SEED_WEI:-4000000000000000}"
export SEED_WEI

if [[ "$MODE" == "broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-}" == "YES_ZKSYNTH_NOGO" ]] || { echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES_ZKSYNTH_NOGO (verdict is NO-GO)" >&2; exit 2; }
  if [[ -z "${PRIVATE_RPC_URL:-}" ]]; then
    [[ "${ALLOW_PUBLIC_RPC:-}" == "YES_I_UNDERSTAND_NO_PRIVATE_RELAY" ]] || { echo "ABORT: set PRIVATE_RPC_URL (bloXroute/Merkle/direct sequencer) or ALLOW_PUBLIC_RPC=YES_I_UNDERSTAND_NO_PRIVATE_RELAY" >&2; exit 2; }
  fi
  BRPC="${PRIVATE_RPC_URL:-$RPC_URL}"
  BRID="$(cast chain-id --rpc-url "$BRPC" 2>/dev/null || true)"
  [[ "$BRID" == "42161" ]] || { echo "ABORT: broadcast RPC chain id '$BRID' != 42161" >&2; exit 2; }
  echo "LIVE BROADCAST: deploying ZKSynthAttacker and executing on Arbitrum One (NO-GO economics; no keys printed)."
  forge script BroadcastZKSynth.s.sol:ZKSynthScript --rpc-url "$BRPC" --broadcast -vvvv
else
  echo "DRY-RUN: simulating BroadcastZKSynth.s.sol on Arbitrum One (no transaction sent)."
  forge script BroadcastZKSynth.s.sol:ZKSynthScript --rpc-url "$RPC_URL" -vvvv
fi
