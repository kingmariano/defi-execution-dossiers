#!/usr/bin/env bash
# EX-420 ZNS Connect exact-expiry duplicate registration — guarded launcher (Base 8453).
# VERDICT: NO-GO (no observable exit/bid; floor listing net ~$0.12/name, 24h sales/volume none).
# Default --dry-run: read-only preflight + fork simulation at pin (no key, no tx).
# Broadcast lives ONLY in submit.sh with explicit NO-GO acknowledgment gate.
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:---dry-run}"
if [[ "$MODE" != "--dry-run" && "$MODE" != "--preflight" ]]; then
  echo "Usage: $0 [--dry-run|--preflight]" >&2
  exit 2
fi

BASE_RPC_URL="${BASE_RPC_URL:-https://base-rpc.publicnode.com}"
PINNED_BLOCK="${PINNED_BLOCK:-77432694}"
FORK_BLOCK="${FORK_BLOCK:-$PINNED_BLOCK}"
LABEL="${LABEL:-t}"
TARGET_TOKEN_ID="${TARGET_TOKEN_ID:-3085}"

REG="0x55B867a955e4384bcAc03eF7F2E492F68016C152"
ORACLE="0xc11eE6C94A86e18481d9206c29ECDd3B40C59898"
GIFT="0xFb2Cd41a8aeC89EFBb19575C6c48d872cE97A0A5"

EXPECT_REG="0x444965db2b1dfc76097e91b976baba5c0e577cccdb2d6a070bf25593dda4fc10"
EXPECT_ORACLE="0xb9aa094d887eed9fc01f2cc366d6a3bf1206b1afac74c95dc7546b386b138f69"
EXPECT_GIFT="0x8dc91411f2a60bd15478efe1bd7a753fb7c723f48d69eca429f1ea7946ab2401"

chain_id=$(cast chain-id --rpc-url "$BASE_RPC_URL")
if [[ "$chain_id" != "8453" ]]; then
  echo "ABORT: chain id=$chain_id expected 8453 (Base)" >&2
  exit 1
fi
head=$(cast block-number --rpc-url "$BASE_RPC_URL")
for pair in "$REG:$EXPECT_REG:registry" "$ORACLE:$EXPECT_ORACLE:oracle" "$GIFT:$EXPECT_GIFT:giftcard"; do
  IFS=: read -r addr expect label <<<"$pair"
  code=$(cast code "$addr" --block "$FORK_BLOCK" --rpc-url "$BASE_RPC_URL")
  actual=$(cast keccak "$code")
  if [[ "$actual" != "$expect" ]]; then
    echo "ABORT: $label codehash $actual expected $expect at block $FORK_BLOCK" >&2
    exit 1
  fi
done

paused=$(cast call "$REG" "paused()(bool)" --block "$FORK_BLOCK" --rpc-url "$BASE_RPC_URL")
token_id=$(cast call "$REG" "tokenID()(uint256)" --block "$FORK_BLOCK" --rpc-url "$BASE_RPC_URL" | awk '{print $1}')
price=$(cast call "$REG" "priceToRegister(uint16)(uint256)" 1 --block "$FORK_BLOCK" --rpc-url "$BASE_RPC_URL" | awk '{print $1}')
status=$(cast call "$REG" "checkDomainStatus(uint256)(uint8)" "$TARGET_TOKEN_ID" --block "$FORK_BLOCK" --rpc-url "$BASE_RPC_URL" | awk '{print $1}')
# decode registryLookupById via cast JSON output
lookup_json=$(cast call "$REG" "registryLookupById(uint256)((address,string,uint16,uint256))" "$TARGET_TOKEN_ID" --block "$FORK_BLOCK" --rpc-url "$BASE_RPC_URL" --json)
read owner label_len expiry <<<"$(LOOKUP_JSON="$lookup_json" python3 -c 'import os,json; j=json.loads(os.environ["LOOKUP_JSON"]); x=j[0]; print(x[0],x[2],x[3])')"

echo "EX-420 preflight (Base chain_id=$chain_id latest_block=$head fork_block=$FORK_BLOCK)"
echo "  REG=$REG paused=$paused tokenID=$token_id target=$LABEL tokenId=$TARGET_TOKEN_ID status=$status"
echo "  target owner=$owner len=$label_len expiry=$expiry priceToRegister(1)=$price wei"
if [[ "$paused" != "false" ]]; then
  echo "ABORT: registry paused" >&2; exit 1
fi
if [[ "$status" != "1" ]]; then
  echo "ABORT: target status is not REGISTERED ($status) — already expired/available or burned" >&2; exit 1
fi
if [[ "$price" != "1763341067285382" ]]; then
  echo "ABORT: len1 price changed: $price wei (expected 1763341067285382 at pin)" >&2; exit 1
fi
echo "  ECONOMICS: registration 0.001763341067285382 ETH (~\$2.85 market / \$3.80 ZNS oracle) + ~\$0.03 gas; Element floor ask 0.002 ETH listing, 24h sales none, total volume '-'; 7% fees -> ~\$0.12 net if instantly sold at ask; no bid => realizable value \$0. NO-GO."

if [[ "$MODE" == "--preflight" ]]; then
  exit 0
fi

echo "  mode=DRY_RUN: simulating exact-expiry registerDomains at fork block $FORK_BLOCK (warps to expiry inside local EVM)"
FOUNDRY_OUT="${TMPDIR:-/tmp}/ex420_forge_out" FOUNDRY_CACHE_PATH="${TMPDIR:-/tmp}/ex420_forge_cache" \
  PHASE=dryrun LABEL="$LABEL" TARGET_TOKEN_ID="$TARGET_TOKEN_ID" \
  forge script src/EX420Expiry.s.sol:EX420Expiry --fork-url "$BASE_RPC_URL" --fork-block-number "$FORK_BLOCK" -vv
echo "DRY-RUN complete. No transaction signed or broadcast."
