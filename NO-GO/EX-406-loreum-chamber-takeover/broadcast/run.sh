#!/usr/bin/env bash
# EX-406 guarded wrapper — default is DRY-RUN. No transaction is signed/sent unless
# --broadcast AND CONFIRM_BROADCAST=YES_BROADCAST_EX406 are both supplied.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"; FORK_SIM=0
usage() {
  cat <<'USAGE'
Usage: ./run.sh [--dry-run | --broadcast] [--fork-sim] [--phase 1|2]
Env: RPC_URL (Ethereum mainnet RPC, chain id 1), PRIVATE_KEY (required only for broadcast/simulation from sender; read in script from env, never stored),
     EX406_PHASE=1|2, CONFIRM_BROADCAST=YES_BROADCAST_EX406 (mandatory with --broadcast), FORK_URL (optional for --fork-sim).
Default dry-run is read-only preflight (no key) or forge-script simulation without --broadcast when PRIVATE_KEY is set.
USAGE
}
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) MODE="dry-run" ;;
    --broadcast) MODE="broadcast" ;;
    --fork-sim) FORK_SIM=1 ;;
    --phase) shift; export EX406_PHASE="${1:-}" ;;
    --help|-h) usage; exit 0 ;;
    *) echo "ABORT: unknown argument $1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done

if [ "$FORK_SIM" = "1" ]; then
  echo "Running local fork simulation (no signing/broadcast; uses vm.prank and modeled LORE whale)"
  forge test -vv
  exit $?
fi

: "${RPC_URL:?ABORT: export RPC_URL (Ethereum mainnet; no keys stored in package)}"
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL" 2>/dev/null || true)"
[ "$CHAIN_ID" = "1" ] || { echo "ABORT: chain-id is '$CHAIN_ID', expected 1 (Ethereum mainnet)" >&2; exit 1; }
CHAMBER=0xe716690d6Ee06e83944B6eECE5ED7888c9dC692E
LORE=0x7756D245527F5f8925A537be509BF54feb2FdC99
VICTIM=0xE6fB99a9977E92d0608a7DD74795a7EFfb455611
PHASE_NUM="${EX406_PHASE:-1}"
case "$PHASE_NUM" in 1|2) ;; *) echo "ABORT: EX406_PHASE must be 1 or 2" >&2; exit 2;; esac
PHASE="phase$PHASE_NUM"

echo "Preflight: Ethereum chain id 1; Chamber=$CHAMBER phase=$PHASE"
VER="$(cast call --rpc-url "$RPC_URL" "$CHAMBER" 'VERSION()(bytes32)')"
PAUSED="$(cast call --rpc-url "$RPC_URL" "$CHAMBER" 'paused()(bool)')"
QUORUM="$(cast call --rpc-url "$RPC_URL" "$CHAMBER" 'getQuorum()(uint256)' | awk '{print $1}')"
VAULT="$(cast call --rpc-url "$RPC_URL" "$LORE" 'balanceOf(address)(uint256)' "$CHAMBER" | awk '{print $1}')"
VICTIM_BAL="$(cast call --rpc-url "$RPC_URL" "$LORE" 'balanceOf(address)(uint256)' "$VICTIM" | awk '{print $1}')"
echo "  VER=$VER paused=$PAUSED quorum=$QUORUM vaultLORE=$VAULT victimLORE=$VICTIM_BAL"
[ "${VER,,}" = "0x312e332e30000000000000000000000000000000000000000000000000000000" ] || { echo "ABORT: Chamber VERSION is not 1.3.0" >&2; exit 1; }
[ "${PAUSED,,}" = "false" ] || { echo "ABORT: Chamber is paused" >&2; exit 1; }
[ "$QUORUM" = "1" ] || { echo "ABORT: quorum != 1" >&2; exit 1; }
[ "$VAULT" != "0" ] || { echo "ABORT: vault is empty (already drained)" >&2; exit 1; }
[ "$VICTIM_BAL" != "0" ] || { echo "ABORT: victim balance is 0 (already drained)" >&2; exit 1; }

if [ "$MODE" = "dry-run" ]; then
  if [ -n "${PRIVATE_KEY:-}" ]; then
    echo "DRY-RUN: forge script simulation without --broadcast (no transaction sent)"
    EX406_PREFLIGHT_ONLY=0 EX406_PHASE="$PHASE" forge script script/Ex406LoreumTakeover.s.sol:Ex406LoreumTakeover --rpc-url "$RPC_URL" -vvvv
  else
    echo "DRY-RUN: PRIVATE_KEY not set -> read-only preflight-only simulation (no signing)"
    EX406_PREFLIGHT_ONLY=1 EX406_PHASE="$PHASE" forge script script/Ex406LoreumTakeover.s.sol:Ex406LoreumTakeover --rpc-url "$RPC_URL" -vvvv
  fi
else
  if [ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX406" ]; then
    echo "ABORT: set CONFIRM_BROADCAST=YES_BROADCAST_EX406 only when you intend to broadcast" >&2; exit 1
  fi
  : "${PRIVATE_KEY:?ABORT: export PRIVATE_KEY locally (never write it to disk)}"
  echo "BROADCASTING phase=$PHASE via RPC_URL (consider Flashbots Protect private RPC)"
  EX406_PREFLIGHT_ONLY=0 EX406_PHASE="$PHASE" forge script script/Ex406LoreumTakeover.s.sol:Ex406LoreumTakeover --rpc-url "$RPC_URL" --broadcast -vvvv
fi
