#!/usr/bin/env bash
# EX-61 guarded launcher: preflight + dry-run default + chain-id/codehash check +
# stale-state check + double confirmation gate.
# VERDICT NO-GO: fresh attacker path is net-negative at live gas; top-ranked
# account is a third-party EOA. Do not broadcast. Broadcast double-gated.
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:---dry-run}"
if [[ "$MODE" != "--dry-run" && "$MODE" != "--broadcast" ]]; then
  echo "Usage: $0 [--dry-run|--broadcast]" >&2
  exit 2
fi

MGR="0xd0cEFCeaa5743F8c5232A8BF03CdEfB72dA1310E"
TR="0x9b2AE23A9693475f0588E09e814d6977821c1492"
FACT="0xe68bf377f1F702c92e7104882d73Db7Ea94D9b45"
RANKER="0x0E36533C6ce1252F790d95e3EcA95Aa19518CaC9"
USDC="0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913"
TOP="0xCe700A0D5D4D423fcC1e7BE8faDd9025edFE45e3"
ETH_FEED="0x71041dddad3595F9CEd3DcCFBe3D1F4b0a16Bb70"
EXPECTED_TR_HASH="0x74549155f2e0086f925c1517dcb1e45e0f6c3e4d4f6204bdf32d3eb249b75df3"
EXPECTED_MGR_HASH="0x82ac721ec1079f1eee445bad0df0e6cca425ccf8e3155c470031ff7fe269dbba"
EXPECTED_FACT_HASH="0x71e307042c8e2735b7b5cb14551c2d711b8e7cc78d400a672bd4644bb24ecf15"
EXPECTED_RANKER_HASH="0x341fc73777f335f6939dd2a3bac3aa737b3bd294ec9d66edef0b6e1bb0f6b06f"

: "${RPC_URL:?set RPC_URL to a Base mainnet RPC (chain id 8453)}"
BROADCAST_RPC_URL="${BROADCAST_RPC_URL:-https://mainnet.base.org}"

chain_id=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$chain_id" != "8453" ]]; then
  echo "ABORT: RPC_URL chain id=$chain_id, expected 8453 (Base)" >&2
  exit 1
fi
block=$(cast block-number --rpc-url "$RPC_URL")

for pair in \
  "$TR:$EXPECTED_TR_HASH:treasury" \
  "$MGR:$EXPECTED_MGR_HASH:manager" \
  "$FACT:$EXPECTED_FACT_HASH:factory" \
  "$RANKER:$EXPECTED_RANKER_HASH:ranker"; do
  IFS=: read -r addr expected name <<<"$pair"
  actual=$(cast keccak "$(cast code "$addr" --rpc-url "$RPC_URL")")
  if [[ "$actual" != "$expected" ]]; then
    echo "ABORT: $name codehash mismatch expected=$expected actual=$actual" >&2
    exit 1
  fi
done

T=$(cast call "$MGR" "totalRankSum()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
TOP_SCORE=$(cast call "$MGR" "getTraderScore(address)(uint256)" "$TOP" --rpc-url "$RPC_URL" | awk '{print $1}')
BAL=$(cast balance "$TR" --rpc-url "$RPC_URL")
SUPPLY=$(cast call "$TR" "totalSupply()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
ETH_ANS=$(cast call "$ETH_FEED" "latestRoundData()(uint80,int256,uint256,uint256,uint80)" --rpc-url "$RPC_URL" | sed -n '2p' | awk '{print $1}')
GAS_PRICE=$(cast gas-price --rpc-url "$RPC_URL")

if (( TOP_SCORE <= T )); then
  echo "ABORT: topScore=$TOP_SCORE <= totalRankSum=$T; stale-state defect no longer present" >&2
  exit 1
fi
if (( BAL == 0 )); then
  echo "ABORT: treasury ETH balance is zero" >&2
  exit 1
fi

echo "EX-61 preflight"
echo "  chain_id=8453 block=$block gas_price_wei=$GAS_PRICE"
echo "  totalRankSum=$T topScore=$TOP_SCORE topAccount=$TOP stale=true"
echo "  treasury_eth_wei=$BAL wedt_supply_wei=$SUPPLY eth_usd_answer_1e8=$ETH_ANS"
python3 - "$BAL" "$T" "$TOP_SCORE" "$ETH_ANS" "$GAS_PRICE" <<'PY'
import sys
bal,T,score,ans,gp=map(int,sys.argv[1:])
eth_usd=ans/1e8
print(f"  treasury_usd~={bal/1e18*eth_usd:.5f} (ETH=${eth_usd:.2f})")
fresh_score=4516896  # measured at pin 73555784 for a fresh 10-point Pro portfolio
ratio=0.9*fresh_score/T
if ratio>1:
    x=bal*T/fresh_score
    gross=0.9*bal-x
    gas=20003768*gp
    net=gross-gas
    print(f"  fresh_score_est~={fresh_score} gross_est_wei={int(gross)} gross_usd~={gross/1e18*eth_usd:.5f}")
    print(f"  fresh_setup_gas_est=20003768 gas_cost_wei={gas} gas_cost_usd~={gas/1e18*eth_usd:.5f}")
    print(f"  fresh_net_signed_usd~={net/1e18*eth_usd:.5f}")
print("  NO-GO: fresh path net-negative at live gas; top account is third-party EOA;")
print("         total Base+Ethereum+Arbitrum treasury ETH ~0.00008935 ETH (~$0.132) < $5.")
PY

if [[ "$MODE" == "--dry-run" ]]; then
  echo "  mode=DRY_RUN (no broadcast). Running forge script local fork simulation..."
  DRY_RUN=1 ACTION=simulate forge script script/EX61WeDefinOvermint.s.sol:EX61WeDefinOvermint \
    --rpc-url "$RPC_URL" -vvv
  echo "DRY-RUN complete. No transaction broadcast. Expected fresh net is negative; NO-GO."
  exit 0
fi

# Broadcast gates
: "${PRIVATE_KEY:?set PRIVATE_KEY for --broadcast}"
: "${ACTION:?set ACTION=setup|deposit|rank|extract for --broadcast}"
if [[ "$ACTION" != "setup" && "$ACTION" != "deposit" && "$ACTION" != "rank" && "$ACTION" != "extract" ]]; then
  echo "ABORT: ACTION must be one of setup|deposit|rank|extract" >&2
  exit 2
fi
if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND" ]]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND to broadcast" >&2
  exit 1
fi
if [[ "${ACKNOWLEDGE_NO_GO:-}" != "YES_I_UNDERSTAND_NO_GO" ]]; then
  echo "ABORT: NO-GO dossier. Set ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NO_GO in addition to CONFIRM_BROADCAST (NOT RECOMMENDED)." >&2
  exit 1
fi
SENDER=$(cast wallet address --private-key "$PRIVATE_KEY")
if [[ -n "${IDENTITY_ADDRESS:-}" && "${IDENTITY_ADDRESS,,}" != "${SENDER,,}" ]]; then
  echo "ABORT: IDENTITY_ADDRESS does not match PRIVATE_KEY address" >&2
  exit 1
fi
bcast_chain=$(cast chain-id --rpc-url "$BROADCAST_RPC_URL")
if [[ "$bcast_chain" != "8453" ]]; then
  echo "ABORT: BROADCAST_RPC_URL chain id=$bcast_chain expected 8453" >&2
  exit 1
fi
echo "  broadcast_rpc=$BROADCAST_RPC_URL (Base direct sequencer; no public mempool)"
echo "  sender=$SENDER action=$ACTION CONFIRM_BROADCAST accepted; broadcasting..."
DRY_RUN=0 ACTION="$ACTION" forge script script/EX61WeDefinOvermint.s.sol:EX61WeDefinOvermint \
  --rpc-url "$BROADCAST_RPC_URL" --broadcast -vvv
echo "BROADCAST action=$ACTION complete. WARNING: fresh path is net-negative; NO-GO."
