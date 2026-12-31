#!/usr/bin/env bash
# EX-204 death.fun (Abstract chain id 2741) guarded preflight/audit runner.
# VERDICT IS NO-GO: residual 0.0000624 ETH (~$0.095) and backend server signature gate dead.
# Default is preflight-only (no broadcast). Broadcasting requires --broadcast,
# CONFIRM_BROADCAST=YES, OVERRIDE_NOGO=YES, and PRIVATE_KEY from env (never in files).
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RPC_URL="${PRIVATE_RPC_URL:-${RPC_URL:-https://api.mainnet.abs.xyz}}"
OP="${OP:-preflight}"

CHAIN=$(cast chain-id --rpc-url "$RPC_URL")
if [[ "$CHAIN" != "2741" ]]; then echo "ABORT: chain id $CHAIN != 2741 (Abstract)" >&2; exit 3; fi
PROXY=0x27EDd16eE56958fddCBA08947f12C43DDeC2B20C
IMPL=0x2c133230CFca00b9bf78c46DAe03A97019D96551
PH=0x0b824fbd6e8d2aa9428e36782745c4341feedaaa2a10d9079d068f93190f747c
IH=0x776249852c643b542a05cb578cdcd5a7df214d43baafff84962354c8790c7a88
CH_P=$(cast code "$PROXY" --rpc-url "$RPC_URL" | cast keccak)
CH_I=$(cast code "$IMPL" --rpc-url "$RPC_URL" | cast keccak)
if [[ "$CH_P" != "$PH" ]]; then echo "ABORT: proxy code hash changed ($CH_P)" >&2; exit 4; fi
if [[ "$CH_I" != "$IH" ]]; then echo "ABORT: impl code hash changed ($CH_I)" >&2; exit 4; fi
BAL=$(cast balance "$PROXY" --rpc-url "$RPC_URL")
GAS_PRICE=$(cast gas-price --rpc-url "$RPC_URL")
echo "preflight: chain=2741 proxy_balance_wei=$BAL (0.0000624 ETH dust) proxy_hash=$CH_P impl_hash=$CH_I gasPriceWei=$GAS_PRICE"
echo "NO-GO: residual < \$0.10; increaseBet/cashOut require off-chain server signatures (historical sig expired; site shutdown)."

BROADCAST=0
for arg in "$@"; do if [[ "$arg" == "--broadcast" ]]; then BROADCAST=1; fi; done
if [[ "$BROADCAST" != "1" ]]; then
  echo "DRY-RUN: no transaction broadcast"
  export RPC_URL OP DRY_RUN=1
  cd "$SCRIPT_DIR"
  exec forge script script/DeathFunOps.s.sol:DeathFunOps --rpc-url "$RPC_URL" -vv
fi
if [[ "${CONFIRM_BROADCAST:-}" != "YES" ]]; then echo "ABORT: --broadcast requires CONFIRM_BROADCAST=YES" >&2; exit 7; fi
if [[ "${OVERRIDE_NOGO:-}" != "YES" && "${OVERRIDE_NOGO:-}" != "true" ]]; then echo "ABORT: NO-GO package; set OVERRIDE_NOGO=YES only for audited reproduction" >&2; exit 8; fi
if [[ -z "${PRIVATE_KEY:-}" ]]; then echo "ABORT: PRIVATE_KEY env required" >&2; exit 2; fi
if [[ "$OP" != "increaseBet" ]]; then echo "ABORT: only OP=increaseBet exists for audit reproduction; requires GAME_ID/AMOUNT/DEADLINE/SIG env" >&2; exit 2; fi
for v in GAME_ID AMOUNT DEADLINE SIG; do if [[ -z "${!v:-}" ]]; then echo "ABORT: missing env $v" >&2; exit 2; fi; done
if [[ "$RPC_URL" == *"dkey="* || "$RPC_URL" == *"apikey="* || "$RPC_URL" == *"/v2/"* ]]; then echo "ABORT: key-bearing URL refused" >&2; exit 7; fi
ADDR=$(cast wallet address --private-key "$PRIVATE_KEY")
echo "broadcast sender=$ADDR (NO-GO override active; expect revert SignatureExpired unless valid live signature)"
export RPC_URL OP DRY_RUN=0 OVERRIDE_NOGO=true
cd "$SCRIPT_DIR"
exec forge script script/DeathFunOps.s.sol:DeathFunOps --rpc-url "$RPC_URL" --broadcast --slow -vvvv
