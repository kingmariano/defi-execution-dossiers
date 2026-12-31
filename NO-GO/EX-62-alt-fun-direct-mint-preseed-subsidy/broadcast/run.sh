#!/usr/bin/env bash
# EX-62 guarded launcher: preflight + dry-run default + chain-id 999/codehash check +
# lifecycle/subsidy check + double confirmation gate.
# VERDICT NO-GO: no live Graduating token; max theoretical subsidy <$5; force-grad loss.
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:---dry-run}"
if [[ "$MODE" != "--dry-run" && "$MODE" != "--broadcast" ]]; then
  echo "Usage: $0 [--dry-run|--broadcast]" >&2
  exit 2
fi

BOND="0xb68811BcC0e4FcD825aA49F9453b065ddF752FcB"
BOND_IMPL="0xa86c98783D2ed24075BD22A699EFaf44941580Ec"
ZAP="0x693F12E9E6B35b34458793546065E8b08e0299d6"
ZAP_IMPL="0xf457a883284851b1d92C07A098c2903B4D86c571"
FACT="0xd5E5Fef4cFeFb67bbA0aA1dc74B2Cd196B4786AC"
ROUTER="0x70c7eC6f85B960379b7ee60Af72E0f419d915878"
GS="0xa07d06383c1863c8A54d427aC890643d76cc03ff"
NOPONS="0x56bef6fe79ea2F83D2b833f89E02594b62c00000"

EXP_BOND_PROXY="0x97b6d3ad5ef584c5c8217ce4bc96a2ec465791ca0480511a8d99c5ab39db72f4"
EXP_BOND_IMPL="0x0995ad17a6bbafa0cfc1a62b5063cc945e66f1928561655edf30ffb3aa838098"
EXP_ZAP_PROXY="0x97b6d3ad5ef584c5c8217ce4bc96a2ec465791ca0480511a8d99c5ab39db72f4"
EXP_ZAP_IMPL="0x940d48c048a20f6bf7acf7b9133fb0867e82562281589bf9f7181cc8daf25561"
EXP_FACT="0x413e5af3d3a4d5e48d82742be79c8a5a8599a22fdb8b159914a75d0b48bf8ff2"
EXP_ROUTER="0xdf8356069a01dfa565878f223193d545e37e40d04826667756e613b5afb9e8d5"

: "${RPC_URL:?set RPC_URL to a HyperEVM mainnet RPC (chain id 999)}"
BROADCAST_RPC_URL="${BROADCAST_RPC_URL:-https://rpc.hyperliquid.xyz/evm}"
TOKEN_ADDRESS="${TOKEN_ADDRESS:-}"

chain_id=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$chain_id" != "999" ]]; then
  echo "ABORT: RPC_URL chain id=$chain_id, expected 999 (HyperEVM)" >&2
  exit 1
fi
block=$(cast block-number --rpc-url "$RPC_URL")

check_hash() {
  local addr="$1" expected="$2" name="$3"
  local actual
  actual=$(cast keccak "$(cast code "$addr" --rpc-url "$RPC_URL")")
  if [[ "$actual" != "$expected" ]]; then
    echo "ABORT: $name codehash mismatch expected=$expected actual=$actual" >&2
    exit 1
  fi
}
check_hash "$BOND" "$EXP_BOND_PROXY" "BondingProxy"
check_hash "$BOND_IMPL" "$EXP_BOND_IMPL" "BondingImpl"
check_hash "$ZAP" "$EXP_ZAP_PROXY" "ZapProxy"
check_hash "$ZAP_IMPL" "$EXP_ZAP_IMPL" "ZapImpl"
check_hash "$FACT" "$EXP_FACT" "Factory"
check_hash "$ROUTER" "$EXP_ROUTER" "Router"

THRESH=$(cast call "$BOND" "graduationThresholdUsd()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
BPS=$(cast call "$BOND" "DIRECT_MINT_PRESEED_BPS()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
PAIRS=$(cast call "$FACT" "pairCount()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
ZMIN=$(cast call "$ZAP" "minUsdcAmount()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
BMIN=$(cast call "$GS" "minTransactionSize()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
if [[ "$THRESH" != "9000000000000000000000" ]]; then
  echo "ABORT: threshold=$THRESH expected 9000000000000000000000" >&2
  exit 1
fi
if [[ "$BPS" != "1" ]]; then
  echo "ABORT: DIRECT_MINT_PRESEED_BPS=$BPS expected 1 (band changed)" >&2
  exit 1
fi

echo "EX-62 preflight"
echo "  chain_id=999 block=$block gas_price_wei=$(cast gas-price --rpc-url "$RPC_URL")"
echo "  pairCount=$PAIRS threshold=$THRESH DIRECT_MINT_PRESEED_BPS=$BPS"
echo "  zap_minUsdcAmount=$ZMIN bounce_minTransactionSize=$BMIN"
python3 - <<'PY'
print("  NO-GO: max theoretical subsidy at $9,000 graduation = 0.0001*9000 = $0.90 (<$5);")
print("         live Graduating tokens=0 (API live); max curve value NOPONS ~$1,119.66 << $9,000;")
print("         latest graduation 2026-12-15; force-graduation of NOPONS costs ~$7,940/loses ~$2,300.")
PY

if [[ -n "$TOKEN_ADDRESS" ]]; then
  GRAD=$(cast call "$BOND" "isGraduating(address)(bool)" "$TOKEN_ADDRESS" --rpc-url "$RPC_URL" | awk '{print $1}')
  TRADING=$(cast call "$BOND" "isTrading(address)(bool)" "$TOKEN_ADDRESS" --rpc-url "$RPC_URL" | awk '{print $1}')
  if [[ "$GRAD" == "true" ]]; then
    PEND=$(cast call "$BOND" "pendingGraduation(address)(uint256,uint256,uint256,uint256)" "$TOKEN_ADDRESS" --rpc-url "$RPC_URL")
    echo "  token=$TOKEN_ADDRESS status=Graduating pending=$PEND"
    python3 - "$PEND" <<'PY'
import sys,re
nums=[int(x) for x in re.findall(r'\d+', sys.argv[1])]
if len(nums)>=2:
    tfl,ltf=nums[0],nums[1]
    print(f"  tokensForLP={tfl} ltFromPair={ltf} max_sub_lt_1bp={tfl//10000} tokens reserveLT=1 wei")
PY
  else
    echo "  token=$TOKEN_ADDRESS isGraduating=$GRAD isTrading=$TRADING"
    if [[ "$GRAD" != "true" ]]; then
      echo "  NOTE: not Graduating; preseed/finalize require Graduating (current state has no live Graduating tokens)."
    fi
  fi
else
  echo "  TOKEN_ADDRESS unset (expected at current state: no live Graduating token)."
fi

if [[ "$MODE" == "--dry-run" ]]; then
  echo "  mode=DRY_RUN (no broadcast). Running forge script plan (read-only)..."
  DRY_RUN=1 ACTION=plan TOKEN_ADDRESS="$TOKEN_ADDRESS" forge script script/EX62AltFunPreseed.s.sol:EX62AltFunPreseed \
    --rpc-url "$RPC_URL" -vvv
  echo "DRY-RUN complete. No transaction broadcast. Current state NO-GO."
  exit 0
fi

# Broadcast gates
: "${PRIVATE_KEY:?set PRIVATE_KEY for --broadcast}"
: "${TOKEN_ADDRESS:?set TOKEN_ADDRESS for --broadcast}"
: "${ACTION:?set ACTION=preseed|trigger|finalize|burn|full for --broadcast}"
case "$ACTION" in preseed|trigger|finalize|burn|full) ;; *) echo "ABORT: bad ACTION=$ACTION" >&2; exit 2;; esac
if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND" ]]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND to broadcast" >&2
  exit 1
fi
if [[ "${ACKNOWLEDGE_NO_GO:-}" != "YES_I_UNDERSTAND_NO_GO" ]]; then
  echo "ABORT: NO-GO dossier. Set ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NO_GO in addition to CONFIRM_BROADCAST (NOT RECOMMENDED)." >&2
  exit 1
fi
bcast_chain=$(cast chain-id --rpc-url "$BROADCAST_RPC_URL")
if [[ "$bcast_chain" != "999" ]]; then
  echo "ABORT: BROADCAST_RPC_URL chain id=$bcast_chain expected 999" >&2
  exit 1
fi
echo "  broadcast_rpc=$BROADCAST_RPC_URL (HyperEVM; no public mempool)"
echo "  CONFIRM_BROADCAST accepted; ACTION=$ACTION token=$TOKEN_ADDRESS"
DRY_RUN=0 ACTION="$ACTION" TOKEN_ADDRESS="$TOKEN_ADDRESS" forge script script/EX62AltFunPreseed.s.sol:EX62AltFunPreseed \
  --rpc-url "$BROADCAST_RPC_URL" --broadcast -vvv
echo "BROADCAST action=$ACTION complete. WARNING: NO-GO current state / subsidy <$5."
