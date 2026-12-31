#!/usr/bin/env bash
# EX-80 guarded execution wrapper (Polygon PoS, chain id 137). Default is DRY-RUN.
# No transaction is signed or sent unless --broadcast AND CONFIRM_BROADCAST=YES_BROADCAST_EX80
# AND PRIVATE_KEY are all supplied.
set -euo pipefail
cd "$(dirname "$0")"
MODE="dry-run"; FORK_SIM=0
usage() {
  cat <<'USAGE'
Usage: ./run.sh [--dry-run | --broadcast] [--fork-sim]
Env: RPC_URL (required; chain id must be 137), PRIVATE_KEY (required for broadcast; optional dry-run),
     CONFIRM_BROADCAST=YES_BROADCAST_EX80 (required only with --broadcast),
     EX80_PREFLIGHT_ONLY (set internally to 1 when no PRIVATE_KEY in dry-run),
     FORK_BLOCK (optional numeric fork block for --fork-sim; default latest).
Dry-run with no key runs read-only preflight. Fork-sim runs local Foundry test with test funds (no key).
USAGE
}
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) MODE="dry-run" ;;
    --broadcast) MODE="broadcast" ;;
    --fork-sim) FORK_SIM=1 ;;
    --help|-h) usage; exit 0 ;;
    *) echo "ABORT: unknown argument $1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done
: "${RPC_URL:?ABORT: export RPC_URL (Polygon PoS RPC; no keys are stored in this package)}"
CHAIN_ID="$(cast chain-id --rpc-url "$RPC_URL" 2>/dev/null || true)"
if [ "$CHAIN_ID" != "137" ]; then echo "ABORT: chain-id is '$CHAIN_ID', expected 137 (Polygon PoS)" >&2; exit 1; fi
LEGACY=0xBc452fdC8F851d7c5B72e1Fe74DFB63bb793D511
USDC=0x3c499c542cEF5E3811e1192ce70d8cC03d5c3359
WPOL=0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270
USDT=0xc2132D05D31c914a87C6611C10748AEb04B58e8F
CODE="$(cast code --rpc-url "$RPC_URL" "$LEGACY")"
HASH="$(cast keccak "$CODE")"
if [ "$HASH" != "0x725bc4ce48b9a71a4fd491b1f7bdcf29c772d92f8ee7a5cd6c3264f570f70db4" ]; then
  echo "ABORT: legacy codehash changed ($HASH)" >&2; exit 1
fi
R_U="$(cast call --rpc-url "$RPC_URL" "$USDC" 'balanceOf(address)(uint256)' "$LEGACY" | awk '{print $1}')"
R_W="$(cast call --rpc-url "$RPC_URL" "$WPOL" 'balanceOf(address)(uint256)' "$LEGACY" | awk '{print $1}')"
R_T="$(cast call --rpc-url "$RPC_URL" "$USDT" 'balanceOf(address)(uint256)' "$LEGACY" | awk '{print $1}')"
echo "Preflight: chain=137 legacy=$LEGACY USDC_residual=$R_U WPOL_residual=$R_W USDT_residual=$R_T"
python3 - "$R_U" "$R_W" "$R_T" <<'PY' || exit 1
import sys
u,w,t=map(int,sys.argv[1:4])
if not (u>0 and w>0 and t>0):
    raise SystemExit("ABORT: residual already drained/zero; state changed")
if not (u<=1_000_000 and w<=10**18 and t<=1_000_000):
    raise SystemExit("ABORT: residual above dust caps (USDC<=1, WPOL<=1, USDT<=1); do not drain unexpected balances")
PY
GASPRICE="$(cast gas-price --rpc-url "$RPC_URL" 2>/dev/null || echo 0)"
python3 - "$GASPRICE" <<'PY' || exit 1
import sys
gp=int(sys.argv[1])
# 3-token path break-even ≈521 gwei; abort above conservative 400 gwei
if gp > 400_000_000_000:
    raise SystemExit(f"ABORT: gas price {gp/1e9:.1f} gwei > 400 gwei guard (net would be near/negative; gross only $0.0555)")
PY
if [ "$FORK_SIM" = "1" ]; then
  echo "Running local fork proof (no broadcast; test funds only)"
  if [ -n "${FORK_BLOCK:-}" ]; then
    forge test --fork-url "$RPC_URL" --fork-block-number "$FORK_BLOCK" --match-contract EX80ForkTest -vv
  else
    forge test --fork-url "$RPC_URL" --match-contract EX80ForkTest -vv
  fi
  exit $?
fi
if [ "$MODE" = "dry-run" ]; then
  if [ -n "${PRIVATE_KEY:-}" ]; then
    echo "DRY-RUN: forge script simulation without --broadcast (needs sender to already hold residual tokens)"
    EX80_PREFLIGHT_ONLY=0 forge script script/EX80Hedgey.s.sol:EX80Hedgey --rpc-url "$RPC_URL" -vvvv
  else
    echo "DRY-RUN: PRIVATE_KEY not set -> read-only preflight-only forge script"
    EX80_PREFLIGHT_ONLY=1 forge script script/EX80Hedgey.s.sol:EX80Hedgey --rpc-url "$RPC_URL" -vvvv
  fi
  exit 0
fi
if [ "${CONFIRM_BROADCAST:-}" != "YES_BROADCAST_EX80" ]; then echo "ABORT: broadcast requires CONFIRM_BROADCAST=YES_BROADCAST_EX80" >&2; exit 1; fi
: "${PRIVATE_KEY:?ABORT: export PRIVATE_KEY locally for broadcast (never put it in a file)}"
SENDER="$(cast wallet address --private-key "$PRIVATE_KEY")"
POL_BAL="$(cast balance --rpc-url "$RPC_URL" "$SENDER" | awk '{print $1}')"
B_U="$(cast call --rpc-url "$RPC_URL" "$USDC" 'balanceOf(address)(uint256)' "$SENDER" | awk '{print $1}')"
B_W="$(cast call --rpc-url "$RPC_URL" "$WPOL" 'balanceOf(address)(uint256)' "$SENDER" | awk '{print $1}')"
B_T="$(cast call --rpc-url "$RPC_URL" "$USDT" 'balanceOf(address)(uint256)' "$SENDER" | awk '{print $1}')"
python3 - "$SENDER" "$POL_BAL" "$B_U" "$B_W" "$B_T" "$R_U" "$R_W" "$R_T" <<'PY' || exit 1
import sys
sender=sys.argv[1]; pol=int(sys.argv[2]); bu,bw,bt,ru,rw,rt=map(int,sys.argv[3:9])
if pol < 1_000_000_000_000_000: raise SystemExit("ABORT: sender POL balance < 0.001 POL; acquire gas token first")
if bu < ru or bw < rw or bt < rt: raise SystemExit("ABORT: sender lacks temporary residual-sized token balance for deposit (need USDC/WPOL/USDT >= residual)")
print(f"Broadcast preflight OK: sender={sender} POL={pol} token_balances=({bu},{bw},{bt}) residuals=({ru},{rw},{rt})")
PY
echo "BROADCAST ENABLED: chain=137 sender=$SENDER residual tokens returned by cancel; submit via private RPC if available"
EX80_PREFLIGHT_ONLY=0 forge script script/EX80Hedgey.s.sol:EX80Hedgey --rpc-url "$RPC_URL" --broadcast --slow -vvvv
