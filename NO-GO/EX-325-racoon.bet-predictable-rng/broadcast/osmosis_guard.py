#!/usr/bin/env python3
"""EX-325 Racoon.Bet guarded Osmosis tool (read-only dry-run by default).

Default mode (--dry-run): reads live Osmosis state, re-computes the realizable
USD value of the Racoon.Bet Reserve, and simulates a `router.play` call against
the live chain through /cosmos/tx/v1beta1/simulate. It never signs or broadcasts.

Broadcast mode (--broadcast) requires CONFIRM_BROADCAST=YES, OSMOSIS_MNEMONIC
from the environment, and ALLOW_NO_GO_OVERRIDE=YES because the live economics
guard (realizable reserve value < $5) blocks this NO-GO path by default.
Keys are only read from environment variables and are never printed.
"""
import argparse
import base64
import json
import os
import sys
import urllib.error
import urllib.request

LCD = os.environ.get("OSMOSIS_LCD_URL", "https://osmosis-rest.publicnode.com").rstrip("/")
ROUTER = "osmo1j5fk4rqda4476jsj0z3tcjrzjpcakk9j00jrtjqdv3cwwkclamaqeck7se"
RESERVE = "osmo1gj90qp4yk75n45e4g86fvy3yfs9lwew6dvgx2mmfhsrkj7uyxv4qsveen3"
SNAPSHOT = "osmo1zcj8wvs4aw5r7khpnrjc7vw4wfysjrcatlgxy4fpl7cjdnsukzrswvxtqw"
GAME = "osmo1s6ktn5asdxevnysv9aax7m9hx5lkqj5qk8jgppgg65tyq78ppyfqqd0dn5"
PRICE = "osmo1ar4tuancmkserdmv6a2mptjtge4zmqgpgwy2m733pfkyqm7m3pys2dhmxr"
GRAC = "ibc/58E4261D2E21FE3A459C290A9F97F3DCD257B28F48AAE828298B38E048804829"
UDEC = "ibc/9BCB27203424535B6230D594553F1659C77EC173E36D9CF4759E7186EE747E84"
LOKI = "ibc/C360EF34A86D334F625E4CBB7DA3223AEA97174B61F35BB3758081A8160F7D9B"
USDC = "ibc/498A0751C798A0D9A389AA3691123DADA57DAA4FE165D5C75894505B876BA6E4"


def get(path):
    req = urllib.request.Request(
        LCD + path,
        headers={"User-Agent": "Mozilla/5.0", "Accept": "application/json"},
    )
    with urllib.request.urlopen(req, timeout=40) as r:
        return json.loads(r.read().decode())


def contract_query(addr, msg):
    b = base64.b64encode(json.dumps(msg, separators=(",", ":")).encode()).decode()
    return get(f"/cosmwasm/wasm/v1/contract/{addr}/smart/{b}")["data"]


def pool(pid):
    try:
        return get(f"/osmosis/gamm/v1beta1/pools/{pid}")["pool"]
    except Exception:
        return get(f"/osmosis/poolmanager/v1beta1/pools/{pid}")["pool"]


def assets(p):
    return {a["token"]["denom"]: int(a["token"]["amount"]) for a in p.get("pool_assets", [])}


def preflight():
    latest = get("/cosmos/base/tendermint/v1beta1/blocks/latest")
    height = int(latest["block"]["header"]["height"])
    reserve = {b["denom"]: int(b["amount"]) for b in get(f"/cosmos/bank/v1beta1/balances/{RESERVE}")["balances"]}
    router_cfg = contract_query(ROUTER, {"get_config": {}})
    game_cfg = contract_query(GAME, {"get_config": {}})
    snap_cfg = contract_query(SNAPSHOT, {"get_config": {}})
    price_uosmo = float(contract_query(PRICE, {"get_price": {"denom": "uosmo"}}))
    poolid_grac = contract_query(PRICE, {"get_pool_id": {"denom": GRAC}})

    # OSMO value from pool 1464 spot price and querier price (both agree).
    p1464 = pool(1464)
    sp = float(p1464["current_sqrt_price"])
    osmo_usd_pool = sp * sp
    p2372 = assets(pool(2372))
    udec_per_usd = p2372[UDEC] / (p2372[USDC] / 1e6)
    p741 = assets(pool(741))
    p777 = assets(pool(777))
    loki_osmo_per_raw = max(p741["uosmo"] / p741[LOKI], p777["uosmo"] / p777[LOKI])

    val_osmo = reserve.get("uosmo", 0) / 1e6 * osmo_usd_pool
    val_udec = reserve.get(UDEC, 0) / udec_per_usd
    val_loki = reserve.get(LOKI, 0) * loki_osmo_per_raw / 1e6 * osmo_usd_pool
    grac_exit = 0.0  # no Osmosis pool (price querier pool id 0); Migaloo endpoints dead
    total = val_osmo + val_udec + val_loki + grac_exit
    return {
        "height": height,
        "time": latest["block"]["header"]["time"],
        "reserve_balances_raw": reserve,
        "router_config": router_cfg,
        "game_config": game_cfg,
        "snapshot_config": snap_cfg,
        "price_uosmo_usd": price_uosmo,
        "pool1464_osmo_usd": osmo_usd_pool,
        "price_querier_grac_pool_id": poolid_grac,
        "grac_reserve_units": reserve.get(GRAC, 0) / 1e6,
        "grac_realizable_usd": grac_exit,
        "osmo_realizable_usd": round(val_osmo, 6),
        "udec_realizable_usd": round(val_udec, 8),
        "loki_realizable_usd": round(val_loki, 8),
        "total_realizable_usd": round(total, 6),
        "shortfall_to_5_usd": round(5.0 - total, 6),
    }


def _varint(n):
    out = b""
    while True:
        b = n & 0x7F
        n >>= 7
        if n:
            out += bytes([b | 0x80])
        else:
            out += bytes([b])
            break
    return out


def _fb(num, b):
    return _varint(num << 3 | 2) + _varint(len(b)) + b


def _fs(num, s):
    return _fb(num, s.encode())


def _fv(num, v):
    return _varint(num << 3 | 0) + _varint(v)


def _seq(addr):
    try:
        a = get(f"/cosmos/auth/v1beta1/accounts/{addr}")["account"]
        a = a.get("base_account", a)
        return int(a.get("sequence", 0))
    except Exception:
        return 0


def simulate_play(sender, funds_uosmo):
    specific_b64 = base64.b64encode(json.dumps({"coin_flip": {"side": "head"}}).encode()).decode()
    msg = {"play": {"game": "coin_flip", "specific": specific_b64}}
    mb = json.dumps(msg, separators=(",", ":")).encode()
    mc = _fs(1, sender) + _fs(2, ROUTER) + _fb(3, mb)
    mc += _fb(5, _fs(1, "uosmo") + _fs(2, str(funds_uosmo)))
    any_msg = _fs(1, "/cosmwasm.wasm.v1.MsgExecuteContract") + _fb(2, mc)
    body = _fb(1, any_msg)
    pk = b"\x02" + b"\x01" * 32
    pub_any = _fs(1, "/cosmos.crypto.secp256k1.PubKey") + _fb(2, _fb(1, pk))
    signer_info = _fb(1, pub_any) + _fb(2, _fb(1, _fv(1, 2))) + _fv(3, _seq(sender))
    fee = _fb(1, _fs(1, "uosmo") + _fs(2, "10000")) + _fv(2, 4000000)
    auth = _fb(1, signer_info) + _fb(2, fee)
    txraw = _fb(1, body) + _fb(2, auth) + _fb(3, b"\x00" * 64)
    payload = json.dumps({"tx_bytes": base64.b64encode(txraw).decode()}).encode()
    req = urllib.request.Request(
        LCD + "/cosmos/tx/v1beta1/simulate",
        data=payload,
        headers={"Content-Type": "application/json", "User-Agent": "Mozilla/5.0"},
    )
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return json.loads(r.read().decode())
    except urllib.error.HTTPError as e:
        return {"http_error": e.code, "body": e.read().decode()[:4000]}


def broadcast(args, pf):
    if os.environ.get("CONFIRM_BROADCAST", "NO") != "YES":
        raise SystemExit("ABORT: set CONFIRM_BROADCAST=YES to enable broadcast")
    if os.environ.get("ALLOW_NO_GO_OVERRIDE", "NO") != "YES":
        raise SystemExit(
            "ABORT: live economics preflight is NO-GO "
            f"(realizable reserve ${pf['total_realizable_usd']} < $5). "
            "Set ALLOW_NO_GO_OVERRIDE=YES only for a deliberate test."
        )
    mnemonic = os.environ.get("OSMOSIS_MNEMONIC", "").strip()
    if not mnemonic:
        raise SystemExit("ABORT: OSMOSIS_MNEMONIC must be supplied via environment")
    try:
        from cosmpy.aerial.client import LedgerClient, NetworkConfig
        from cosmpy.aerial.contract import LedgerContract
        from cosmpy.aerial.wallet import LocalWallet
    except Exception as e:
        raise SystemExit(f"ABORT: cosmpy required for signing/broadcast: {e}")

    cfg = NetworkConfig(
        chain_id=os.environ.get("OSMOSIS_CHAIN_ID", "osmosis-1"),
        fee_minimum_gas_price=float(os.environ.get("OSMOSIS_MIN_GAS_PRICE", "0.0025")),
        fee_denomination="uosmo",
        staking_denomination="uosmo",
        url=LCD,
    )
    client = LedgerClient(cfg)
    wallet = LocalWallet.from_mnemonic(mnemonic, prefix="osmo")
    print("Broadcast sender:", wallet.address())
    contract = LedgerContract(None, client, address=ROUTER)
    specific_b64 = base64.b64encode(json.dumps({"coin_flip": {"side": "head"}}).encode()).decode()
    msg = {"play": {"game": "coin_flip", "specific": specific_b64}}
    funds = f"{args.funds}uosmo"
    tx = contract.execute(msg, sender=wallet, funds=funds)
    print("Broadcast submitted tx:", getattr(tx, "tx_hash", tx))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true", default=True)
    ap.add_argument("--broadcast", action="store_true")
    ap.add_argument("--funds", default=os.environ.get("PLAY_FUNDS_UOSMO", "1000000"))
    ap.add_argument("--sim-sender", default=os.environ.get("SIM_SENDER", "osmo1rycp8emmuvsctu5nzmc33p0j8wfs6n7rghz0t6"))
    args = ap.parse_args()

    pf = preflight()
    print(json.dumps({"preflight": pf, "verdict": "NO-GO" if pf["total_realizable_usd"] < 5 else "CHECK"}, indent=2))

    if args.broadcast:
        broadcast(args, pf)
        return 0

    # Default read-only dry-run: simulate a direct router.play (no signing, no state change).
    print(f"Simulating router.play from {args.sim_sender} with {args.funds} uosmo via {LCD} ...")
    r = simulate_play(args.sim_sender, args.funds)
    if "result" in r:
        print(json.dumps({
            "simulate_ok": True,
            "gas_used": r.get("gas_info", {}).get("gas_used"),
            "event_count": len(r.get("result", {}).get("events", [])),
            "note": "Direct play is NOT the selective-revert exploit and has negative expected value; no broadcast.",
        }, indent=2))
    else:
        print(json.dumps({"simulate_ok": False, "response": r}, indent=2)[:4000])
    if pf["total_realizable_usd"] < 5:
        print(f"ECONOMIC_GUARD: realizable reserve ${pf['total_realizable_usd']} < $5 (shortfall ${pf['shortfall_to_5_usd']}); NO-GO.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
