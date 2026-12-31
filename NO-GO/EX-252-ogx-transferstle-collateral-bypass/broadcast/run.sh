#!/usr/bin/env bash
# EX-252 OGX (Organix) EOS core.ogx transferstle — guarded wrapper.
# VERDICT: NO-GO (no_go). Mainnet oracle rates are stale since 2024-07-28 (OGX since 2024-01-17)
# and only core.ogx authority can refresh them; no permissionless trigger exists. Even if refreshed,
# live DEX exit + EOS RAM cost make looping net negative (see ../REPORT.md).
# Default mode --dry-run is read-only live preflight. No secrets in this file.
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:---dry-run}"
EOS_RPC_URL="${EOS_RPC_URL:-https://eos.greymass.com}"
CHAIN_ID_EXPECTED=aca376f206b8fc25a6ed44dbdc66547c36c6c33e3a119ffbeaef943642f0e906
CORE_HASH=8056c9df22aad6e91cd65caa78281cd22983e9b022387d8e1e6ffbb9dabda0c7
LOG_HASH=0dfaa58e494cbfa40b06be5e8c06f18655a1380bc4c1075ab53fc6e7e4029bd6
POOLS_HASH=9a2026181fd8b863f580b8cd4c2dae5470c545b85097bc86a1652e7c3b902220
TOKEN_HASH=f6a2939074d69fc194d4b7b5a4d2c24e2766046ddeaa58b63ddfd579a0193623
SWITCH_HASH=3ecf74ec4ec73854930aa13246192013d9c3fb8aeb6c092ac4695511e673c375
STALE_PERIOD=604800

post() { curl -s --max-time 25 -X POST "$EOS_RPC_URL/v1/chain/$1" -H 'Content-Type: application/json' -d "$2"; }

preflight() {
  echo "== EX-252 OGX live EOS preflight (read-only) =="
  local info chain head htime id hexp
  info=$(post get_info '{}')
  chain=$(echo "$info" | jq -r .chain_id)
  if [ "$chain" != "$CHAIN_ID_EXPECTED" ]; then echo "ABORT: wrong EOS chain id $chain" >&2; exit 1; fi
  head=$(echo "$info" | jq -r .head_block_num)
  htime=$(echo "$info" | jq -r .head_block_time)
  local head_epoch; head_epoch=$(date -u -d "$htime" +%s)
  echo "chain_id=$chain head_block=$head head_time=$htime epoch=$head_epoch"

  for pair in core.ogx:$CORE_HASH log.ogx:$LOG_HASH pools.ogx:$POOLS_HASH organixtoken:$TOKEN_HASH switch.ogx:$SWITCH_HASH; do
    local acct=${pair%%:*} want=${pair##*:} got
    got=$(post get_code_hash "{\"account_name\":\"$acct\"}" | jq -r .code_hash)
    if [ "$got" != "$want" ]; then echo "ABORT: code hash mismatch $acct got=$got want=$want" >&2; exit 1; fi
    echo "code_hash_ok $acct $got"
  done

  local rates max_ts latest_sym
  rates=$(post get_table_rows '{"json":true,"code":"core.ogx","scope":"core.ogx","table":"currrundrate","limit":100}')
  max_ts=$(echo "$rates" | jq -r '[.rows[].timestamp]|max')
  latest_sym=$(echo "$rates" | jq -r --argjson m "$max_ts" '.rows[]|select(.timestamp==$m)|.sym' | paste -sd, -)
  local age=$((head_epoch - max_ts))
  echo "currrundrate_rows=$(echo "$rates" | jq '.rows|length') latest_rate_ts=$max_ts ($latest_sym) stale_period=${STALE_PERIOD}s age=${age}s"
  echo "$rates" | jq -r '.rows[]|select(.sym|endswith("OGX") or endswith("OUSD"))|"rate_row sym=\(.sym) rate=\(.rate) timestamp=\(.timestamp)"'
  if [ "$age" -gt "$STALE_PERIOD" ]; then
    echo "GATE: STALE — issurmsynths/issuesynths/exchange revert 'A synth or OGX rate is stale' (local exact-WASM control proof in ../evidence/local_exact_wasm_stale_rate_control.log)."
    echo "Authority: core.ogx active = threshold-1 key EOS5Fv... + core.ogx@eosio.code + pools.ogx@eosio.code; no public permission; setrate/uptratelist admin-only."
    echo "Exit economics: OUSD depegged ~\$0.0003 USDT (Defiswap 637 42.03 USDT/128,155 OUSD); OUSD->OGX->EOS route ~\$1.32 per 1,000 OUSD; EOS RAM cost ~1.018 EOS (~\$0.054) per fresh account vs ~0.44 EOS exit value per 16.78 OUSD hop => loop net negative even with fresh rates."
    echo "Live expected net now = \$0.00 (issuance blocked); NO-GO."
    return 1
  fi
  echo "Rates are fresh; execution still requires accepted economics and explicit NO-GO override."
  return 0
}

case "$MODE" in
  --dry-run|dry-run)
    set +e
    preflight
    rc=$?
    set -e
    echo "[dry-run] read-only preflight complete (gate exit code $rc); no wallet/key used, nothing signed or broadcast."
    echo "[dry-run] Reproduce exact-WASM exploit locally: ./local_poc.sh (fresh rates model); stale control: ./local_stale_control.sh."
    exit 0
    ;;
  --broadcast|broadcast)
    if [ "${CONFIRM_BROADCAST:-NO}" != "YES" ]; then echo "ABORT: set CONFIRM_BROADCAST=YES to broadcast" >&2; exit 1; fi
    if [ "${CONFIRM_NO_GO_OVERRIDE:-NO}" != "YES" ]; then echo "ABORT: EX-252 is NO-GO; set CONFIRM_NO_GO_OVERRIDE=YES only for research reproduction" >&2; exit 1; fi
    if [ -z "${EOS_PRIVATE_KEY:-}" ]; then echo "ABORT: EOS_PRIVATE_KEY env required (never pass keys on command line)" >&2; exit 1; fi
    if ! preflight; then echo "ABORTED as expected (NO-GO): stale oracle rates block issuance; no transaction broadcast." >&2; exit 1; fi
    echo "Rates fresh: delegating to chain-native ogx_attack.sh guard."
    exec ./ogx_attack.sh --broadcast
    ;;
  *)
    echo "usage: $0 [--dry-run|--broadcast] (env: EOS_RPC_URL; broadcast: EOS_PRIVATE_KEY, ATTACKER_ACCOUNT, CONFIRM_BROADCAST=YES, CONFIRM_NO_GO_OVERRIDE=YES)" >&2
    exit 2
    ;;
esac
