#!/usr/bin/env bash
# EX-79 guarded execution wrapper (Ethereum mainnet chain id 1). Default is DRY-RUN.
# No tx is signed/sent unless --broadcast AND CONFIRM_BROADCAST=YES_BROADCAST_EX79 AND PRIVATE_KEY.
set -euo pipefail
cd "$(dirname "$0")"
MODE="dry-run"; FORK_SIM=0; STAGE="${EX79_STAGE:-primary}"; CYCLES="${EX79_CYCLES:-4}"
usage() {
  cat <<'USAGE'
Usage: ./run.sh [--dry-run | --broadcast] [--fork-sim] [--stage primary|secondary] [--cycles 1..4]
Env: RPC_URL (required; chain id must be 1), PRIVATE_KEY (required for broadcast; optional dry-run),
     CONFIRM_BROADCAST=YES_BROADCAST_EX79 (required only with --broadcast),
     EX79_STAGE=primary|secondary (default primary), EX79_CYCLES=1..4 (default 4; cycle 5+ net-negative),
     EX79_MAX_BASEFEE_WEI (default 500000000 = 0.5 gwei), EX79_SWAP_FEE=3000 (guarded),
     EX79_SECONDARY_TOKEN_SEED (default 1e24), EX79_SECONDARY_WETH_SEED (default 0.01 ETH, <=0.05).
Dry-run with no key runs read-only preflight. Fork-sim runs local Foundry tests on RPC_URL fork.
USAGE
}
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) MODE="dry-run" ;;
    --broadcast) MODE="broadcast" ;;
    --fork-sim) FORK_SIM=1 ;;
    --stage) shift; STAGE="${1:-}" ;;
    --cycles) shift; CYCLES="${1:-}" ;;
    --help|-h) usage; exit 0 ;;
    *) echo "ABORT: unknown argument $1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done
case "$STAGE" in primary|secondary) ;; *) echo "ABORT: stage must be primary or secondary" >&2; exit 2;; esac
case "$CYCLES" in 1|2|3|4) ;; *) echo "ABORT: cycles must be 1..4 (5th cycle is net-negative)" >&2; exit 2;; esac
: "${RPC_URL:?ABORT: export RPC_URL (Ethereum mainnet RPC; no keys stored in this package)}"
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL" 2>/dev/null || true)"
[ "$CHAIN_ID" = "1" ] || { echo "ABORT: chain-id is '$CHAIN_ID', expected 1 (Ethereum mainnet)" >&2; exit 1; }
A125=0x1250160faC87d0a238dcE5933Cde9543962c5a7b
A0AAE=0x0aae21537320170A70833ad5863cDA7772e9FcCB
SW1=0xB650D70EE0F45F77b78D2620D093bcD4Ef1A9A6F
WETH=0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2
PEPE=0x6982508145454Ce325dDbE47a25d4ec3d2311933
XEN=0x06450dEe7FD2Fb8E39061434BAbCFC05599a6Fb8
RLB=0x046EeE2cc3188071C02BfC1745A6b17c656e3f3d
RNDR=0x6De037ef9aD2725EB40118Bb1702EBb27e4Aeb24
ROOM=7059689498325622784
H125="$(cast keccak "$(cast code --rpc-url "$RPC_URL" "$A125")")"
H0A="$(cast keccak "$(cast code --rpc-url "$RPC_URL" "$A0AAE")")"
[ "$H125" = "0xc57b818078f280d9c72174ea64062e2e6e2655fa9388ffea24b301749f6bccaa" ] || { echo "ABORT: 0x125016 codehash changed ($H125)" >&2; exit 1; }
[ "$H0A" = "0xf01cb2007e4bc103b771f497dc27b08d9b1c74c57ba8a5b71c26055d61f2d02e" ] || { echo "ABORT: 0x0aae codehash changed ($H0A)" >&2; exit 1; }
PAUSED="$(cast call --rpc-url "$RPC_URL" "$A125" 'paused()(bool)' | awk '{print $1}')"
[ "$PAUSED" = "false" ] || { echo "ABORT: 0x125016 paused ($PAUSED)" >&2; exit 1; }
SUPPLY="$(cast call --rpc-url "$RPC_URL" "$A125" 'sharesSupply(uint256)(uint256)' "$ROOM" | awk '{print $1}')"
[ "$SUPPLY" = "2" ] || { echo "ABORT: target room supply is $SUPPLY, expected 2 (already traded/exploited?)" >&2; exit 1; }
ROOMETH="$(cast call --rpc-url "$RPC_URL" "$A125" 'roomEthBalance(uint256)(uint256)' "$ROOM" | awk '{print $1}')"
[ "$ROOMETH" -ge 15000000000000000 ] 2>/dev/null || { echo "ABORT: target room ETH below guard ($ROOMETH)" >&2; exit 1; }
B_PEPE="$(cast call --rpc-url "$RPC_URL" "$SW1" 'getTokenPairBalance(uint256,address,address)(uint256)' "$ROOM" "$WETH" "$PEPE" | awk '{print $1}')"
B_XEN="$(cast call --rpc-url "$RPC_URL" "$SW1" 'getTokenPairBalance(uint256,address,address)(uint256)' "$ROOM" "$WETH" "$XEN" | awk '{print $1}')"
B_RLB="$(cast call --rpc-url "$RPC_URL" "$SW1" 'getTokenPairBalance(uint256,address,address)(uint256)' "$ROOM" "$WETH" "$RLB" | awk '{print $1}')"
B_RNDR="$(cast call --rpc-url "$RPC_URL" "$SW1" 'getTokenPairBalance(uint256,address,address)(uint256)' "$ROOM" "$WETH" "$RNDR" | awk '{print $1}')"
python3 - "$B_PEPE" "$B_XEN" "$B_RLB" "$B_RNDR" <<'PY' || exit 1
import sys
b=list(map(int,sys.argv[1:5])); mins=[3400000000000000000000000,200000000000000000000000,8000000000000000000,300000000000000000]
names=['PEPE','XEN','RLB','RNDR']
for n,v,m in zip(names,b,mins):
    if v<m: raise SystemExit(f"ABORT: room {n} balance {v} below guard {m} (already drained?)")
print(f"Preflight: room token pair balances intact PEPE={b[0]} XEN={b[1]} RLB={b[2]} RNDR={b[3]}")
PY
BASEFEE_HEX="$(cast block latest --rpc-url "$RPC_URL" --json | jq -r '.data.baseFeePerGas')"
BASEFEE=$((BASEFEE_HEX))
MAXBF="${EX79_MAX_BASEFEE_WEI:-500000000}"
python3 - "$BASEFEE" "$MAXBF" <<'PY' || exit 1
import sys
bf,mx=int(sys.argv[1]),int(sys.argv[2])
print(f"Preflight: baseFee={bf} wei ({bf/1e9:.6f} gwei) max={mx} wei; supply=2; room tokens intact")
if bf>mx: raise SystemExit(f"ABORT: basefee {bf/1e9:.4f} gwei > guard {mx/1e9:.4f} gwei (gas eats profit; break-even ~0.70 gwei)")
PY
if [ "$FORK_SIM" = "1" ]; then
  echo "Running local fork proof/negative controls (no broadcast; test funds only)"
  forge test --fork-url "$RPC_URL" --match-contract EX79ForkTest -vv
  exit $?
fi
if [ "$MODE" = "dry-run" ]; then
  if [ -n "${PRIVATE_KEY:-}" ]; then
    echo "DRY-RUN: forge script simulation without --broadcast (stage=$STAGE cycles=$CYCLES)"
    EX79_PREFLIGHT_ONLY=0 EX79_STAGE="$STAGE" EX79_CYCLES="$CYCLES" forge script script/EX79T2T2.s.sol:EX79T2T2 --rpc-url "$RPC_URL" -vvvv
  else
    echo "DRY-RUN: PRIVATE_KEY not set -> read-only preflight-only forge script"
    EX79_PREFLIGHT_ONLY=1 EX79_STAGE="$STAGE" EX79_CYCLES="$CYCLES" forge script script/EX79T2T2.s.sol:EX79T2T2 --rpc-url "$RPC_URL" -vvvv
  fi
  exit 0
fi
if [ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX79" ]; then echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES_BROADCAST_EX79" >&2; exit 1; fi
: "${PRIVATE_KEY:?ABORT: export PRIVATE_KEY locally for broadcast (never put it in a file)}"
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
BAL="$(cast balance --rpc-url "$RPC_URL" "$SENDER" | awk '{print $1}')"
python3 - "$BAL" "$STAGE" <<'PY' || exit 1
import sys
bal=int(sys.argv[1]); stage=sys.argv[2]
need=12_000_000_000_000_000 if stage=='primary' else 25_000_000_000_000_000
if bal < need: raise SystemExit(f"ABORT: sender ETH balance {bal} wei < {need} wei guard for {stage} (buy price 0.010455 ETH + gas/seed)")
print(f"Broadcast preflight OK: sender balance {bal} wei >= {need} wei")
PY
echo "BROADCAST ENABLED: chain=1 stage=$STAGE cycles=$CYCLES sender=$SENDER; submit via private RPC"
EX79_PREFLIGHT_ONLY=0 EX79_STAGE="$STAGE" EX79_CYCLES="$CYCLES" forge script script/EX79T2T2.s.sol:EX79T2T2 --rpc-url "$RPC_URL" --broadcast --slow -vvvv
