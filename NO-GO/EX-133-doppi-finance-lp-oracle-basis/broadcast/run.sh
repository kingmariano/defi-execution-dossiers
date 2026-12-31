#!/usr/bin/env bash
# EX-133 Doppi Finance basis extraction (BSC chain id 56) — guarded launcher.
# VERDICT NO-GO: live max on-chain net ~$0.031 at $1M deposit; at $500 budget net ~-$0.0015;
# theoretical gross ceiling $0.0814 < $5 and cross-chain roundtrip fixed fees >$4.2.
# Default --dry-run simulates with no key and broadcasts nothing.
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:---dry-run}"
if [[ "$MODE" != "--dry-run" && "$MODE" != "--broadcast" ]]; then
  echo "Usage: $0 [--dry-run|--broadcast]" >&2
  exit 2
fi

LP="0x9CaA7f14aafC28Ab6e3e2b47362211c1862D30C6"
ROUTER="0xE3aA45a906e19Ca2cE501eb6932f45832d30fc81"
USDT="0x55d398326f99059fF775485246999027B3197955"
BTCB="0x7130d2A12B9BCbFAe4f2634d864A1Ee1Ce3Ead9c"
FEED_BTC="0x264990fbd0A4796A3E3d8E37C4d5F87a3aCa5Ebf"
FEED_BNB="0x0567F2323251f0Aab15c8dFb1967E4e8A7D42aeE"
PCS_POOL="0x46Cf1cF8c69595804ba91dFdd8d6b960c9B0a7C4"
QUOTER="0xB048Bbc1Ee6b733FFfCFb9e9CeF7375518e25997"
EXPECTED_LP_HASH="0x46377a8104bca29ae324bf3bba732c3c285ef3fcfff24761759aeb796a9590b7"
EXPECTED_ROUTER_HASH="0x120dba3670dd6cf5e2d4b1131bc0b9ae2fdf3043fda8846484106af6b8f1b0c8"

: "${RPC_URL:?set RPC_URL to a BSC mainnet RPC (chain id 56)}"
chain_id=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$chain_id" != "56" ]]; then
  echo "ABORT: RPC_URL chain id=$chain_id, expected 56 (BSC)" >&2
  exit 1
fi

block=$(cast block-number --rpc-url "$RPC_URL")
lpcode=$(cast code "$LP" --rpc-url "$RPC_URL")
rtcode=$(cast code "$ROUTER" --rpc-url "$RPC_URL")
lh=$(cast keccak "$lpcode")
rh=$(cast keccak "$rtcode")
if [[ "$lh" != "$EXPECTED_LP_HASH" || "$rh" != "$EXPECTED_ROUTER_HASH" ]]; then
  echo "ABORT: codehash mismatch LP=$lh router=$rh" >&2
  exit 1
fi

paused=$(cast call "$LP" "paused()(bool)" --rpc-url "$RPC_URL" | awk '{print $1}')
locked=$(cast call "$LP" "entryPointsLocked()(bool)" --rpc-url "$RPC_URL" | awk '{print $1}')
if [[ "$paused" != "false" ]]; then
  echo "ABORT: LP paused=$paused" >&2
  exit 1
fi
price=$(cast call "$LP" "getPrice()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
lpusdt=$(cast call "$USDT" "balanceOf(address)(uint256)" "$LP" --rpc-url "$RPC_URL" | awk '{print $1}')
lpbtcb=$(cast call "$BTCB" "balanceOf(address)(uint256)" "$LP" --rpc-url "$RPC_URL" | awk '{print $1}')
poolusdt=$(cast call "$USDT" "balanceOf(address)(uint256)" "$PCS_POOL" --rpc-url "$RPC_URL" | awk '{print $1}')
bnbprice=$(cast call "$FEED_BNB" "latestRoundData()(uint80,int256,uint256,uint256,uint80)" --rpc-url "$RPC_URL" | sed -n '2p' | awk '{print $1}')
gasprice=$(cast gas-price --rpc-url "$RPC_URL")
quote=$(cast call "$QUOTER" "quoteExactInputSingle((address,address,uint256,uint24,uint160))(uint256,uint160,uint32,uint256)" "($BTCB,$USDT,$lpbtcb,500,0)" --rpc-url "$RPC_URL" | head -1 | awk '{print $1}')

echo "EX-133 preflight (NO-GO)"
echo "  chain_id=56 block=$block gasPrice=$gasprice wei"
echo "  LP=$LP router=$ROUTER"
echo "  codehash LP=$lh router=$rh (match pinned dossier code)"
echo "  paused=$paused entryPointsLocked=$locked"
echo "  oracle_BTC_USD_8dec=$price LP_USDT=$lpusdt LP_BTCB=$lpbtcb"
echo "  PCS_pool_USDT=$poolusdt quote_LP_BTCB_USDT_out=$quote"
echo "  BNB_USD_8dec=$bnbprice"

if [[ "$MODE" == "--dry-run" ]]; then
  echo "  mode=DRY_RUN (no broadcast; no key). Running forge script fork simulation..."
  DEPOSIT="${DEPOSIT_USDT:-1000000000000000000000}"
  DRY_RUN=1 DEPOSIT_USDT="$DEPOSIT" forge script script/EX133DoppiBasis.s.sol:EX133DoppiBasis \
    --rpc-url "$RPC_URL" -vv
  echo "DRY-RUN complete. No transaction broadcast."
  echo "NO-GO reminder: theoretical gross ceiling \$0.0814; fork D=1000 net ~\$0.008; D=500 net negative; bridge roundtrip >\$4.2."
  exit 0
fi

# Broadcast gates
: "${PRIVATE_KEY:?set PRIVATE_KEY for --broadcast (never commit/paste)}"
if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND" ]]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND to broadcast" >&2
  exit 1
fi
if [[ "${ACKNOWLEDGE_NO_GO:-}" != "YES_I_UNDERSTAND_MAX_BASIS_0_08_USD" ]]; then
  echo "ABORT: EX-133 is NO-GO. Max gross ceiling \$0.0814, at \$500 budget net negative, bridge roundtrip >\$4.2." >&2
  echo "Set ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_MAX_BASIS_0_08_USD AND CONFIRM_BROADCAST=YES_I_UNDERSTAND to override (NOT RECOMMENDED)." >&2
  exit 1
fi
DEPOSIT="${DEPOSIT_USDT:-1000000000000000000000}"
signer=$(cast wallet address --private-key "$PRIVATE_KEY")
sbal=$(cast call "$USDT" "balanceOf(address)(uint256)" "$signer" --rpc-url "$RPC_URL" | awk '{print $1}')
bbal=$(cast balance "$signer" --rpc-url "$RPC_URL")
if (( sbal < DEPOSIT )); then
  echo "ABORT: signer $signer USDT balance $sbal < DEPOSIT_USDT=$DEPOSIT" >&2
  exit 1
fi
echo "  signer=$signer USDT=$sbal BNB=$bbal DEPOSIT_USDT=$DEPOSIT"
echo "  broadcasting sequentially: approve/deposit/redeem/Pancake swap (EOA txs; not atomic across txs)."
DRY_RUN=0 DEPOSIT_USDT="$DEPOSIT" forge script script/EX133DoppiBasis.s.sol:EX133DoppiBasis \
  --rpc-url "$RPC_URL" --broadcast -vv
echo "BROADCAST complete. If deposit landed but later tx fails, redeem LP shares via router getWithdrawableAmount+redeem."
