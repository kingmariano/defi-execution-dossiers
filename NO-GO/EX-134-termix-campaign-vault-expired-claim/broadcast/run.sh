#!/usr/bin/env bash
# EX-134 TermiX CampaignVault post-expiry claim (Base chain id 8453) — guarded launcher.
# VERDICT NO-GO: fresh permissionless path pays 0.00001 USDC/slot (max 0.01 USDC all 1000 slots)
# vs measured gas $0.00364/slot / $2.62 all slots; bound-provider path (0.294 USDC gross) needs
# 3 existing provider keys we do not control and is griefable via reclaimAbandonedSlot.
# Default --dry-run simulates on fork, no key, no broadcast.
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:---dry-run}"
if [[ "$MODE" != "--dry-run" && "$MODE" != "--broadcast" ]]; then
  echo "Usage: $0 [--dry-run|--broadcast]" >&2
  exit 2
fi

VAULT="0x97d14D248d956148a34E4fe636CDdBa8BB80E551"
VAULT_USDT="0x911d5c2a20dDA9bE9daE53fE3AD9183e5b583D7f"
IMPL="0x8e245c4788545b8C94Cb44bcDbBAE6C56381E96f"
IDENTITY="0x8004A169FB4a3325136EB29fA0ceB6D2e539a432"
USDC="0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913"
EXPECTED_VAULT_HASH="0x864cc9ad53b338b82da1f7cab85ab0b3d5c8861acb422b6fec63cf36234f36a6"
EXPECTED_IMPL_HASH="0x8bd0defc67cd0af1b606d25415b9da03721794d6015c0d48ec598da288abcc0a"
EXPECTED_ID_HASH="0xd0e45b1d89fa9b6cc7e97c1f155d64180e5c232aaccf9900ef9d4fd738c02b41"
C_D27C="0xd27c01bbfb175a4ea843250133bf37f6852867d6fb6c1b3b2cf9749cdcf8fdfd"
FRESH_SLOTKEY=$(cast keccak "ex134-fresh-slot-1")

: "${RPC_URL:?set RPC_URL to a Base mainnet RPC (chain id 8453)}"
chain_id=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$chain_id" != "8453" ]]; then
  echo "ABORT: RPC_URL chain id=$chain_id, expected 8453 (Base)" >&2
  exit 1
fi

block=$(cast block-number --rpc-url "$RPC_URL")
vh=$(cast keccak "$(cast code "$VAULT" --rpc-url "$RPC_URL")")
ih=$(cast keccak "$(cast code "$IMPL" --rpc-url "$RPC_URL")")
idh=$(cast keccak "$(cast code "$IDENTITY" --rpc-url "$RPC_URL")")
if [[ "$vh" != "$EXPECTED_VAULT_HASH" || "$ih" != "$EXPECTED_IMPL_HASH" || "$idh" != "$EXPECTED_ID_HASH" ]]; then
  echo "ABORT: codehash mismatch vault=$vh impl=$ih identity=$idh" >&2
  exit 1
fi

implslot=$(cast storage "$VAULT" 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc --rpc-url "$RPC_URL")
vbal=$(cast call "$USDC" "balanceOf(address)(uint256)" "$VAULT" --rpc-url "$RPC_URL" | awk '{print $1}')
staking=$(cast call "$VAULT" "staking()(address)" --rpc-url "$RPC_URL" | awk '{print $1}')
gasprice=$(cast gas-price --rpc-url "$RPC_URL")
echo "EX-134 preflight (NO-GO)"
echo "  chain_id=8453 block=$block gasPrice=$gasprice wei"
echo "  vault=$VAULT impl=$IMPL implSlot=$implslot"
echo "  codehash vault=$vh impl=$ih identity=$idh (match pinned dossier code)"
echo "  vault_USDC_balance_raw=$vbal (0.31 USDC = 3x0.1 committed + 0.01 dust)"
echo "  vault_USDT_balance_raw=$(cast call 0xfde4C96c8593536E31F229EA8f37b2ADa2699bb2 "balanceOf(address)(uint256)" "$VAULT_USDT" --rpc-url "$RPC_URL" | awk '{print $1}')"
echo "  staking=$staking (zero => providerBond lock skipped)"
echo "  fresh slot campaign=0xd27c... slotKey=$FRESH_SLOTKEY"
echo "  fresh per-slot reward=10 raw (0.00001 USDC); measured gas ~396,080 incl register (~\$0.00364) => net negative"
echo "  fresh all 1000 slots reward=0.01 USDC vs gas ~\$2.62 => net ~-\$2.61; NO-GO"

if [[ "${BOUND_MODE:-0}" == "1" ]]; then
  case "${BOUND_CAMPAIGN:-0}" in
    0) BC="0x566110a5d57f3827ee709a23295ee67ad31001d2f6078f5a13fa0a8045b78eae"; BK="0x2bb9df5f93ebcfb7fdf63c18a4543815509386c1d788316cae1070b7724a13f5"; BP="0x80d3A05D7A82aF3dB1d2F4Eb53C367c0B26D2b7b";;
    1) BC="0xcf68ddf1ea656bdcc2bcbbb100c4ffa35c2b3bbab1307ca4523b208f24ade588"; BK="0x2ae69c67e1babd3fc67fb2b2af51c1c85ba2e8863600f236eb0bd66f6a5077cd"; BP="0x482F6d9E7933a9C45CB2DDEA789C48746Aa842fD";;
    2) BC="0x2fdf0eb0719d3a29dbfe404c1ab918e5a8c151ba8440e4b1fb224cc99ef756e1"; BK="0xdd977a154068255ee3ffa1b898d4cd3e9e92c39f00f4297c9cc7e269fc7dc4b5"; BP="0x610A2d8d9cf26B27d243e0c44202e6389565ac52";;
    *) echo "ABORT: BOUND_CAMPAIGN must be 0,1,2" >&2; exit 1;;
  esac
  echo "  bound mode: campaign=$BC provider=$BP (requires provider key; 0.098 USDC gross; griefable via reclaimAbandonedSlot)"
fi

if [[ "$MODE" == "--dry-run" ]]; then
  echo "  mode=DRY_RUN (no broadcast; no key). Running forge script fork simulation..."
  DRY_RUN=1 BOUND_MODE="${BOUND_MODE:-0}" BOUND_CAMPAIGN="${BOUND_CAMPAIGN:-0}" \
    forge script script/EX134TermixClaim.s.sol:EX134TermixClaim --rpc-url "$RPC_URL" -vv
  echo "DRY-RUN complete. No transaction broadcast."
  echo "NO-GO reminder: fresh path reward 0.00001 USDC/slot vs ~\$0.00364 gas; all-1000 max 0.01 USDC vs ~\$2.62 gas."
  exit 0
fi

: "${PRIVATE_KEY:?set PRIVATE_KEY for --broadcast (never commit/paste)}"
if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND" ]]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND to broadcast" >&2
  exit 1
fi
if [[ "${ACKNOWLEDGE_NO_GO:-}" != "YES_I_UNDERSTAND_DUST_ONLY_OR_BOUND_PROVIDER" ]]; then
  echo "ABORT: EX-134 is NO-GO (fresh path dust/negative, bound path requires provider keys)." >&2
  echo "Set ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_DUST_ONLY_OR_BOUND_PROVIDER AND CONFIRM_BROADCAST=YES_I_UNDERSTAND to override (NOT RECOMMENDED)." >&2
  exit 1
fi
signer=$(cast wallet address --private-key "$PRIVATE_KEY")
if [[ "${BOUND_MODE:-0}" == "1" && "$signer" != "$BP" ]]; then
  echo "ABORT: signer $signer != bound provider $BP for selected campaign" >&2
  exit 1
fi
echo "  signer=$signer BOUND_MODE=${BOUND_MODE:-0}"
DRY_RUN=0 BOUND_MODE="${BOUND_MODE:-0}" BOUND_CAMPAIGN="${BOUND_CAMPAIGN:-0}" \
  forge script script/EX134TermixClaim.s.sol:EX134TermixClaim --rpc-url "$RPC_URL" --broadcast -vv
echo "BROADCAST complete."
