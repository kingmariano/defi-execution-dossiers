#!/usr/bin/env bash
# EX-10 The Idols — guarded runner. Default is dry-run; never broadcasts without CONFIRM=YES.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CMD="${1:-dry-run}"
RPC_URL="${RPC_URL:-}"
[ -n "$RPC_URL" ] || { echo "ABORT: export RPC_URL (private/Flashbots Protect or node endpoint; no keys in files)" >&2; exit 2; }
IDOL="0x439cac149B935AE1D726569800972E1669d17094"
STETH="0xae7ab96520DE3A18E5e111B5EaAb095312D7fE84"
OLD_MP="0x0dD5A35fe4cd65FE7928c7b923902b43d6ea29E7"
TOKEN_ID="${TOKEN_ID:-521}"

preflight() {
  local chainid
  chainid="$(cast chain-id --rpc-url "$RPC_URL")"
  [ "$chainid" = "1" ] || { echo "ABORT: chain id $chainid != 1 (Ethereum mainnet)" >&2; return 3; }
  local codehash
  codehash="$(cast codehash "$IDOL" --rpc-url "$RPC_URL")"
  if [ "$codehash" != "0x50e83ed5daa99f894289865080daed9b0361e1f994eb2916f017dbe036180b65" ]; then
    echo "ABORT: IdolMain codehash changed: $codehash" >&2; return 4
  fi
  SHELL_PRE_RPC="$RPC_URL" TOKEN_ID="$TOKEN_ID" IDOL="$IDOL" STETH="$STETH" OLD_MP="$OLD_MP" python3 - <<'PY'
import os,subprocess,sys
rpc=os.environ['SHELL_PRE_RPC']; token=int(os.environ['TOKEN_ID'])
idol=os.environ['IDOL']; steth=os.environ['STETH']; oldmp=os.environ['OLD_MP']
def call(to,sig,*args):
    out=subprocess.check_output(['cast','call',to,sig,*map(str,args),'--rpc-url',rpc],text=True)
    return out.strip()
def uint(sig,*args):
    return int(call(idol,sig,*args).split()[0])
rpg=uint('rewardPerGod()(uint256)')
alloc=uint('allocatedStethRewards()(uint256)')
prin=uint('stethPrincipalBalance()(uint256)')
bal=int(call(steth,'balanceOf(address)(uint256)',idol).split()[0])
tot=uint('totalSupply()(uint256)')
upd=uint('updateCallerReward()(uint256)')
# listing
l=call(oldmp,'godListings(uint256)(address,uint256,address)',token).splitlines()
seller=l[0].split()[0]; price=int(l[1].split()[0]); only=l[2].split()[0]
owner=call(idol,'ownerOf(uint256)(address)',token).split()[0]
approved=call(idol,'isApprovedForAll(address,address)(bool)',seller,oldmp).split()[0]=='true'
try:
    appr_tok=call(idol,'getApproved(uint256)(address)',token).split()[0]
    approved = approved or appr_tok.lower()==oldmp.lower()
except Exception: pass
unalloc=bal-prin-alloc if bal>prin+alloc else 0
if unalloc>0:
    caller=unalloc*upd//10000; nr=unalloc-caller
    rpg1=rpg+nr//tot; alloc1=alloc+nr
else:
    rpg1=rpg; alloc1=alloc
snap=int(call(idol,'claimedSnapshots(address)(uint256)',seller).split()[0])
sbal=int(call(idol,'balanceOf(address)(uint256)',seller).split()[0])
pend1=sbal*(rpg1-snap) if rpg1>snap else 0
after=alloc1-pend1
ready = (price>0 and seller.lower()==owner.lower() and approved and unalloc>0 and after>rpg1)
print(f"preflight token={token} listed={price>0} priceWei={price} sellerMatchesOwner={seller.lower()==owner.lower()} sellerApprovedOld={approved}")
print(f"state rpg={rpg} alloc={alloc} stethBal={bal} principal={prin} unallocated={unalloc}")
print(f"postUpdate rpg1={rpg1} alloc1={alloc1} sellerPending1={pend1} allocAfterSeller={after} minClaims={after//rpg1 if rpg1 else 0}")
print("READY" if ready else "NOT_READY (wait for next Lido stETH oracle report; expected daily ~12:22 UTC)")
sys.exit(0 if ready else 10)
PY
}

run_dry() {
  echo "== EX-10 preflight (dry-run, no broadcast) =="
  set +e; preflight; rc=$?; set -e
  echo "== local fork simulation (simulates next oracle yield if not yet armed) =="
  (cd "$ROOT" && forge test --fork-url "$RPC_URL" --match-test test_package_sim -vv)
  echo "Dry-run complete (no transaction sent). rc_preflight=$rc"
}

run_submit() {
  [ "${CONFIRM:-NO}" = "YES" ] || { echo "ABORT: set CONFIRM=YES to broadcast" >&2; exit 2; }
  [ -n "${PRIVATE_KEY:-}" ] || { echo "ABORT: export PRIVATE_KEY (never commit/echo)" >&2; exit 2; }
  echo "== EX-10 submit preflight =="
  preflight
  echo "== broadcasting atomic exploit deployment (private RPC recommended) =="
  (cd "$ROOT" && forge script script/IdolsExploit.s.sol --rpc-url "$RPC_URL" --broadcast -vvv)
}

case "$CMD" in
  dry-run|--dry-run) run_dry ;;
  preflight) preflight ;;
  submit|--submit) run_submit ;;
  watch)
    echo "watching for READY (Ctrl-C to stop)..."
    while true; do
      if preflight; then
        if [ "${CONFIRM:-NO}" = "YES" ]; then run_submit; else echo "READY — re-run with CONFIRM=YES ./run.sh submit"; fi
        break
      fi
      sleep 15
    done ;;
  *) echo "usage: $0 [dry-run|preflight|watch|submit]" >&2; exit 2 ;;
esac
