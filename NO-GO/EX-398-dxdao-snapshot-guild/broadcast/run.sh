#!/usr/bin/env bash
# EX-398 — DXdao DXD Guild SnapshotERC20Guild takeover -> native xDAI drain (Gnosis chain id 100).
# VERDICT: NO-GO economically (one-shot gross 2.0499853 xDAI (~$2.05); after bridge/token round-trip < $5 threshold).
# Default mode: preflight + fork-test simulation (NO signing, NO broadcast).
# Broadcast requires --broadcast AND CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX398,
# PRIVATE_KEY, PRIVATE_RPC_URL (Gnosis direct validator/private-tx endpoint), STEP.
set -euo pipefail
cd "$(dirname "$0")"

MODE="dry-run"
if [ "${1:-}" = "--broadcast" ]; then MODE="broadcast"; else
  if [ "${1:-}" != "" ]; then echo "usage: $0 [--broadcast]" >&2; exit 2; fi
fi
STEP="${STEP:-open}"
: "${RPC_URL:?set RPC_URL to Gnosis read RPC}"

GUILD=0x99Fa013188d5f1dB6836Ee8805Ef37BE70ff10BE
TOKEN=0xb90D6bec20993Be5d72A5ab353343f7a0281f158
WXDAI=0xe91D153E0b41518A2Ce8Dd3D7944Fa863463a97d
PAIR=0xC0089390a8969330600bD9545897Dc8eb490Ef88
VAULT=0xcA85D6f8eDc4CEc0E92D3D4bE74aF569B5786eF6
PERMREG=0xAdCdEfa459168443b3667C2482ED8ECA8D1f2093
GUILD_HASH=0xa6fb0147a0a35f1c60b44cd2b68bff18cd42d1b32069f07a767b33b80a480032
MIN_LOCK=71000000000000000

CHAIN_ID=$(cast chain-id --rpc-url "$RPC_URL")
[ "$CHAIN_ID" = "100" ] || { echo "ABORT: chain id $CHAIN_ID != 100"; exit 1; }
BLOCK=$(cast block-number --rpc-url "$RPC_URL")
CODE=$(cast code "$GUILD" --rpc-url "$RPC_URL")
GUILD_RUNTIME_HASH=$(cast keccak "$CODE")
TOTAL_LOCKED=$(cast call "$GUILD" "getTotalLocked()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
GUILD_NATIVE=$(cast balance "$GUILD" --rpc-url "$RPC_URL")
GUILD_WXDAI=$(cast call "$WXDAI" "balanceOf(address)(uint256)" "$GUILD" --rpc-url "$RPC_URL" | awk '{print $1}')
VAULT_TOKEN=$(cast call "$TOKEN" "balanceOf(address)(uint256)" "$VAULT" --rpc-url "$RPC_URL" | awk '{print $1}')
ACTIVE=$(cast call "$GUILD" "getActiveProposalsNow()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
MAX_ACTIVE=$(cast call "$GUILD" "getMaxActiveProposals()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
VOTING_PCT_EXEC=$(cast call "$GUILD" "votingPowerPercentageForProposalExecution()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
VOTING_PCT_CREATE=$(cast call "$GUILD" "votingPowerPercentageForProposalCreation()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
LOCK_TIME=$(cast call "$GUILD" "lockTime()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
PROPOSAL_TIME=$(cast call "$GUILD" "proposalTime()(uint256)" --rpc-url "$RPC_URL" | awk '{print $1}')
PAIR_T0=$(cast call "$PAIR" "token0()(address)" --rpc-url "$RPC_URL")
PAIR_T1=$(cast call "$PAIR" "token1()(address)" --rpc-url "$RPC_URL")
R_TOKEN=$(cast call "$PAIR" "getReserves()(uint112,uint112,uint32)" --rpc-url "$RPC_URL" | sed -n '1p' | awk '{print $1}')
R_WXDAI=$(cast call "$PAIR" "getReserves()(uint112,uint112,uint32)" --rpc-url "$RPC_URL" | sed -n '2p' | awk '{print $1}')
GLOBAL_PERM=$(cast call "$PERMREG" "ethPermissions(address,address,bytes4)(uint256,uint256,uint256,uint256)" "$GUILD" 0x0000000000000000000000000000000000000000 0x00000000 --rpc-url "$RPC_URL" | sed -n '3p' | awk '{print $1}')
PERM_FROMTIME=$(cast call "$PERMREG" "ethPermissions(address,address,bytes4)(uint256,uint256,uint256,uint256)" "$GUILD" 0x0000000000000000000000000000000000000000 0x00000000 --rpc-url "$RPC_URL" | sed -n '4p' | awk '{print $1}')
WXDAI_TRANSFER_PERM=$(cast call "$PERMREG" "getETHPermission(address,address,bytes4)(uint256,uint256)" "$GUILD" "$WXDAI" 0xa9059cbb --rpc-url "$RPC_URL" | sed -n '1p' | awk '{print $1}')

LOCK_AMOUNT=$(python3 -c "print($TOTAL_LOCKED + 1)")
AMOUNT_IN=$(python3 -c "print(($R_WXDAI * $LOCK_AMOUNT * 1000) // (($R_TOKEN - $LOCK_AMOUNT) * 997) + 10**6)")

echo "PREFLIGHT chain=$CHAIN_ID block=$BLOCK step=$STEP guild=$GUILD"
echo "PREFLIGHT guild_runtime_hash=$GUILD_RUNTIME_HASH totalLocked=$TOTAL_LOCKED lockAmount=$LOCK_AMOUNT"
echo "PREFLIGHT guildNative=$GUILD_NATIVE guildWxdai=$GUILD_WXDAI vaultToken=$VAULT_TOKEN"
echo "PREFLIGHT activeProposals=$ACTIVE/$MAX_ACTIVE lockTime=$LOCK_TIME proposalTime=$PROPOSAL_TIME"
echo "PREFLIGHT pair=$PAIR token0=$PAIR_T0 token1=$PAIR_T1 rToken=$R_TOKEN rWxdai=$R_WXDAI amountIn=$AMOUNT_IN"
echo "PREFLIGHT globalNativeAllowed=$GLOBAL_PERM globalFromTime=$PERM_FROMTIME wxDaiTransferAllowed=$WXDAI_TRANSFER_PERM"

[ "$GUILD_RUNTIME_HASH" = "$GUILD_HASH" ] || { echo "ABORT: guild codehash changed"; exit 1; }
[ "$PAIR_T0" = "$TOKEN" ] && [ "$PAIR_T1" = "$WXDAI" ] || { echo "ABORT: pair tokens mismatch"; exit 1; }
[ "$TOTAL_LOCKED" -gt 0 ] || { echo "ABORT: totalLocked is zero"; exit 1; }
[ "$GUILD_NATIVE" -gt 0 ] || { echo "ABORT: guild native balance zero"; exit 1; }
[ "$ACTIVE" -lt "$MAX_ACTIVE" ] || { echo "ABORT: max active proposals reached"; exit 1; }
[ "$VOTING_PCT_EXEC" = "5000" ] && [ "$VOTING_PCT_CREATE" = "500" ] || { echo "ABORT: guild voting percentages changed"; exit 1; }
[ "$LOCK_TIME" = "14400" ] && [ "$PROPOSAL_TIME" = "300" ] || { echo "ABORT: guild timing parameters changed"; exit 1; }
python3 -c "import sys; sys.exit(0 if int('$GLOBAL_PERM') >= int('$GUILD_NATIVE') else 1)" || { echo "ABORT: global native permission cap below guild balance"; exit 1; }
[ "$PERM_FROMTIME" -lt "$(date +%s)" ] || { echo "ABORT: global permission not active"; exit 1; }
[ "$WXDAI_TRANSFER_PERM" = "0" ] || { echo "ABORT: unexpected WXDAI transfer permission"; exit 1; }

SENDER=""
if [ -n "${PRIVATE_KEY:-}" ]; then
  SENDER=$(cast wallet address --private-key "$PRIVATE_KEY")
  SENDER_XDAI=$(cast balance "$SENDER" --rpc-url "$RPC_URL")
  echo "PREFLIGHT sender=$SENDER xdai_wei=$SENDER_XDAI required_min_wei=$((AMOUNT_IN + 1000000000000000))"
fi

cat <<'WARN'
WARNING (NO-GO): EX-398 drains 2.0499853 xDAI gross from DXD Guild. At fresh pin 50049288
minimum lock 0.071 xDXD costs 0.0461556653 xDAI; immediate net 2.0038296347 xDAI;
round-trip token recovery after 14400s gives 2.0497561859 xDAI before bridge.
Relay Gnosis->Ethereum live quote (2.049756 WXDAI) outputs ~0.0012785 ETH ($1.9928), total impact -$0.0565.
Net all-in to ETH treasury ~$1.99 (< $5 GO threshold). One-shot, not loopable.
Sequence: STEP=open -> STEP=propose -> fetch PROPOSAL_ID -> STEP=vote -> wait >300s -> STEP=end.
WARN

if [ "$MODE" = "broadcast" ]; then
  [ "${CONFIRM_BROADCAST:-NO}" = "YES_I_UNDERSTAND_EX398" ] || { echo "ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX398"; exit 1; }
  : "${PRIVATE_KEY:?set PRIVATE_KEY in env}"
  : "${PRIVATE_RPC_URL:?set PRIVATE_RPC_URL to Gnosis direct validator/private endpoint}"
  [ -n "$SENDER" ] || { echo "ABORT: sender derivation failed"; exit 1; }
  [ "${SENDER_XDAI:-0}" -ge $((AMOUNT_IN + 1000000000000000)) ] || { echo "ABORT: sender xDAI $SENDER_XDAI < required $((AMOUNT_IN + 1000000000000000)) wei"; exit 1; }
  BCAST_CHAIN=$(cast chain-id --rpc-url "$PRIVATE_RPC_URL")
  [ "$BCAST_CHAIN" = "100" ] || { echo "ABORT: broadcast RPC chain id $BCAST_CHAIN != 100"; exit 1; }
  if [ "$STEP" = "vote" ] || [ "$STEP" = "end" ]; then
    : "${PROPOSAL_ID:?set PROPOSAL_ID to the proposal id emitted by STEP=propose}"
  fi
  echo "BROADCASTING STEP=$STEP from $SENDER"
  STEP="$STEP" PROPOSAL_ID="${PROPOSAL_ID:-}" forge script script/Dxdao.s.sol:Dxdao --rpc-url "$PRIVATE_RPC_URL" --broadcast -vvvv
else
  echo "DRY-RUN (no signing, no broadcast): running fork simulation at pinned Gnosis block 50049288."
  forge test --match-path test/Ex398Fork.t.sol -vv --fuzz-runs 1000
  echo "DRY-RUN complete: no transaction signed or broadcast."
fi
