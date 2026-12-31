#!/usr/bin/env bash
# EX-100 Payy ZK verifier burn-proof — guarded reproduction wrapper (Ethereum mainnet, chain id 1).
# Default --dry-run: reads live state and proves verifyRollup reverts "You are not a prover" from an
# unprivileged contract. NO transaction is signed or sent.
# --broadcast: intentionally impossible (NO-GO). Requires explicit env confirmations and then aborts
# without broadcasting because onlyProver + validator signature gate blocks every unprivileged call.
set -euo pipefail
cd "$(dirname "$0")"

MODE="--dry-run"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) MODE="--dry-run"; shift ;;
    --broadcast) MODE="--broadcast"; shift ;;
    *) echo "Usage: $0 [--dry-run|--broadcast]" >&2; exit 2 ;;
  esac
done

DEFAULT_RPC="https://ethereum-rpc.publicnode.com"
RPC_URL="${RPC_URL:-$DEFAULT_RPC}"
BROADCAST_RPC_URL="${BROADCAST_RPC_URL:-$RPC_URL}"

PROXY="0x367C1eAF14AA06b78ce76bd0243297de79d85270"
IMPL="0x7d8837b547f4fea0053571cb149e845fc58e9b2d"
VERIFIER="0x14DACD534ddc676601B27f41Eb541a7951524a2F"
ADMIN="0xfe455bacaf1968f1ae6a322b8ffbe56840e2f590"
SAFE="0x230Dfb03F078B0d5E705F4624fCC915f3126B40f"
USDC="0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48"
KEY="0x0701c58cb73e870b8da74294bb1a820e346546e4d3cdca393aa84d3716d3787c"

EXPECT_PROXY="0x8568655fd9a85715edcfd5cc750e5c80aab3c5e1215677003f56f2d85cc4b8da"
EXPECT_IMPL="0x4d0ae128df2dcaae123f8802479fc3c4fcd4563b4caedb1ac14759f165323b73"
EXPECT_VERIFIER="0xda23a6ab8bd6575b7f8f06a10e7da972890b2bc19b833044fdfbef1bcc2ca6fb"
EXPECT_ADMIN="0x3df9e86dd3c9cbafa900817a50ca434fafe3b0467f0cf2d3c193cd37e548a2ea"
EXPECT_SAFE="0xb89c1b3bdf2cf8827818646bce9a8f6e372885f8c55e5c07acbd307cb133b000"

chain_id=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$chain_id" != "1" ]]; then echo "ABORT: RPC_URL chain id=$chain_id expected 1 (Ethereum mainnet)" >&2; exit 1; fi
block=$(cast block-number --rpc-url "$RPC_URL")
for pair in "$PROXY:$EXPECT_PROXY:proxy" "$IMPL:$EXPECT_IMPL:impl" "$VERIFIER:$EXPECT_VERIFIER:verifier" "$ADMIN:$EXPECT_ADMIN:admin" "$SAFE:$EXPECT_SAFE:safe"; do
  IFS=: read -r addr expect name <<<"$pair"
  got=$(cast keccak "$(cast code "$addr" --rpc-url "$RPC_URL")")
  if [[ "$got" != "$expect" ]]; then echo "ABORT: codehash mismatch $name $addr got=$got expected=$expect" >&2; exit 1; fi
done
IMPL_SLOT=$(cast storage "$PROXY" 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc --rpc-url "$RPC_URL" | awk '{print "0x"substr($1,length($1)-39)}')
ADMIN_SLOT=$(cast storage "$PROXY" 0xb53127684a568b3173ae13b9f8a6016e243e63b6e8ee1178d6a717850b5d6103 --rpc-url "$RPC_URL" | awk '{print "0x"substr($1,length($1)-39)}')
if [[ "${IMPL_SLOT,,}" != "${IMPL,,}" || "${ADMIN_SLOT,,}" != "${ADMIN,,}" ]]; then
  echo "ABORT: EIP1967 slots changed impl=$IMPL_SLOT admin=$ADMIN_SLOT" >&2; exit 1
fi
BAL=$(cast call "$USDC" "balanceOf(address)(uint256)" "$PROXY" --rpc-url "$RPC_URL" | awk '{print $1}')
VER=$(cast call "$PROXY" "version()(uint8)" --rpc-url "$RPC_URL" | awk '{print $1}')
HEIGHT=$(cast call "$PROXY" "blockHeight()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
OWNER=$(cast call "$PROXY" "owner()(address)" --rpc-url "$RPC_URL" | awk '{print $1}')
VERIF=$(cast call "$PROXY" "getZkVerifier(bytes32)(address,uint32)" "$KEY" --rpc-url "$RPC_URL" | head -n1 | tr -d '(),' )
THRESH=$(cast call "$SAFE" "getThreshold()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
echo "EX-100 preflight mode=$MODE chain=1 block=$block"
echo "  codehashes/EIP1967 OK; version=$VER height=$HEIGHT owner=$OWNER safeThreshold=$THRESH"
echo "  usdc_balance(proxy)=$BAL (710762302 expected); getZkVerifier=$VERIF (0x14DACD... expected); prover=0x5343B904Bf837Befb2f5A256B0CD5fbF30503D38"
if [[ "$BAL" != "710762302" || "$VER" != "2" || "$HEIGHT" != "33216759" || "${OWNER,,}" != "${SAFE,,}" || "$THRESH" != "2" || "${VERIF,,}" != "0x14dacd534ddc676601b27f41eb541a7951524a2f" ]]; then
  echo "ABORT: live state differs from pinned NO-GO state (re-check verdict before any action)" >&2; exit 1
fi

if [[ "$MODE" == "--dry-run" ]]; then
  echo "  mode=DRY_RUN (no broadcast); running gate probe (expect revert 'You are not a prover')..."
  DRY_RUN=1 forge script script/EX100Payy.s.sol:EX100Payy --rpc-url "$RPC_URL" -vv
  echo "DRY-RUN complete: unprivileged verifyRollup reverts 'You are not a prover'. NO-GO."
  exit 0
fi

# --broadcast: NO-GO. Require explicit confirmation then abort without sending any transaction.
: "${PRIVATE_KEY:?set PRIVATE_KEY only if you intentionally want the disabled broadcast path}"
if [[ "${CONFIRM_BROADCAST:-}" != "YES_I_UNDERSTAND" ]]; then
  echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND to invoke the disabled broadcast path" >&2; exit 1
fi
if [[ "${ACK_ONLY_PROVER_NO_GO:-}" != "YES_I_UNDERSTAND" ]]; then
  echo "ABORT: NO-GO blocker: verifyRollup is onlyProver (0x5343B904Bf837Befb2f5A256B0CD5fbF30503D38) + validator signature; prover service offline; no permissionless tx exists. Set ACK_ONLY_PROVER_NO_GO=YES_I_UNDERSTAND only to acknowledge that broadcast is disabled." >&2; exit 1
fi
echo "EX-100 is NO-GO: refusing to broadcast any transaction (onlyProver + validator gate, 710.762302 USDC remains frozen to unprivileged callers)." >&2
exit 1
