#!/usr/bin/env bash
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FORGE="${FORGE:-forge}"
C=$'\033[1;33m'; R=$'\033[0m'
STEP="${1:-dry-run}"
MODE="${2:-}"

if [[ "$STEP" == "dry-run" || "$STEP" == "-h" || "$STEP" == "--help" ]]; then
  echo "${C}EX-385 dry-run / preflight (no signing, no broadcast)${R}"
  (cd "$DIR" && "$FORGE" build)
  if [[ -n "${MOONBEAM_RPC_URL:-}" ]]; then
    echo "Moonbeam preflight:"
    echo -n "  NetworkV2 BEPRO balance (must be 2382591733174064684127764): "
    cast call --rpc-url "$MOONBEAM_RPC_URL" 0x4EdF8E0778967012D46968ceadb75436d0426f88 \
      "balanceOf(address)(uint256)" 0xa9938c8712552Fe0b5312547fA96Ad9f14d58d3C || true
    echo -n "  Moonbeam bridge paused (must be false): "
    cast call --rpc-url "$MOONBEAM_RPC_URL" 0xc9796B65555B18Fe06a071B9F1ff26b76A4823eC "paused()(bool)" || true
    echo -n "  Moonbeam bridge fee to Ethereum (70 GLMR): "
    cast call --rpc-url "$MOONBEAM_RPC_URL" 0xc9796B65555B18Fe06a071B9F1ff26b76A4823eC "getFee(uint8)(uint256)" 1 || true
  else
    echo "Set MOONBEAM_RPC_URL for live preflight reads."
  fi
  if [[ -n "${ETH_RPC_URL:-}" ]]; then
    echo "Ethereum preflight:"
    echo -n "  Meter bridge paused (must be false): "
    cast call --rpc-url "$ETH_RPC_URL" 0xa7E2cE557980618253D9dafdEDb27ecCe2F82167 "paused()(bool)" || true
    echo -n "  Meter bridge fee to Moonbeam (0.0008 ETH): "
    cast call --rpc-url "$ETH_RPC_URL" 0xa7E2cE557980618253D9dafdEDb27ecCe2F82167 "getFee(uint8)(uint256)" 9 || true
    echo -n "  Ethereum handler BEPRO balance: "
    cast call --rpc-url "$ETH_RPC_URL" 0xCF3C8Be2e2c42331Da80EF210e9b1b307C03d36A "balanceOf(address)(uint256)" 0xEa31ca828F53A41bA2864FA194bb8A2d3f11C0C0 || true
  else
    echo "Set ETH_RPC_URL for Ethereum preflight reads."
  fi
  cat <<'TXT'

Steps (see README.md):
  bash run.sh step1            # simulate Step1 Ethereum buy+bridge
  CONFIRM_BROADCAST=YES bash run.sh step1 --broadcast
  bash run.sh step2            # simulate Step2 Moonbeam exploit+bridge back
  bash run.sh step0b           # optional Moonbeam USDC.wh -> GLMR funding swap
  bash run.sh step3            # simulate Step3 Ethereum exit sale
No transaction is signed or broadcast by this dry-run command.
TXT
  exit 0
fi

case "$STEP" in
  step0b) SCRIPT="script/Step0b_SwapUsdcToGlmr.s.sol"; RPC="${MOONBEAM_RPC_URL:?set MOONBEAM_RPC_URL}" ;;
  step1)  SCRIPT="script/Step1_BuyAndBridgeBepro.s.sol"; RPC="${ETH_RPC_URL:?set ETH_RPC_URL}" ;;
  step2)  SCRIPT="script/Step2_ExploitAndBridgeBack.s.sol"; RPC="${MOONBEAM_RPC_URL:?set MOONBEAM_RPC_URL}" ;;
  step3)  SCRIPT="script/Step3_SellBepro.s.sol"; RPC="${ETH_RPC_URL:?set ETH_RPC_URL}" ;;
  *) echo "unknown step: $STEP"; exit 2 ;;
esac

if [[ "$MODE" == "--broadcast" ]]; then
  [[ "${CONFIRM_BROADCAST:-NO}" == "YES" ]] || { echo "ABORT: set CONFIRM_BROADCAST=YES to broadcast"; exit 3; }
  [[ -n "${PRIVATE_KEY:-}" ]] || { echo "ABORT: PRIVATE_KEY must be in env"; exit 3; }
  if [[ "$STEP" == "step1" || "$STEP" == "step3" ]]; then
    RPC="${PRIVATE_RPC_URL:-$RPC}"
  fi
  echo "BROADCASTING $STEP via $SCRIPT (chain RPC from env; private mempool preferred on Ethereum)"
  (cd "$DIR" && "$FORGE" script "$SCRIPT" --rpc-url "$RPC" --private-key "$PRIVATE_KEY" --broadcast --slow)
else
  echo "SIMULATION ONLY (no broadcast). Set CONFIRM_BROADCAST=YES and pass --broadcast to sign/broadcast."
  (cd "$DIR" && "$FORGE" script "$SCRIPT" --rpc-url "$RPC" --sender "${ATTACKER_ADDRESS:?set ATTACKER_ADDRESS}")
fi
