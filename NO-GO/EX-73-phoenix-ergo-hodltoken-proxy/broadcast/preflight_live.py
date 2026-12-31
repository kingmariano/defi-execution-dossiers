#!/usr/bin/env python3
"""EX-73 Phoenix Ergo hodlToken proxy — read-only live preflight.

Checks Ergo mainnet state via the public explorer API (stdlib only), verifies the
hodlCOMET10 bank singleton and the shared hodlToken proxy address, and aborts
unless a pending user proxy box exists. No key or mnemonic is read or printed.

Live state at pinned Ergo height 1,943,443 has ZERO unspent boxes at the proxy
address Eusy..., so the exploit gate (a victim's pending mint/burn proxy box)
is absent and the script exits 2 with an explicit ABORT.
"""
import argparse
import json
import os
import sys
import time
import urllib.parse
import urllib.request

API = os.environ.get("ERGO_API_URL", "https://api.ergoplatform.com/api/v1").rstrip("/")
BANK_BOX_ID = "9214b56aec284b3356e7901c8d8608b89d3122639bc8eef08f9d4c63f3558820"
BANK_ADDRESS = "GAcYf419hptD3JU2y3dB1RYkDpWov3xyy26sQdMy6XTy85zBWZ4XfA3a2QcZM4GZngKnTjTkc8C7atWmFRdQukJaAsQDaVABV4hp8KNu1YugZuYQreB8EYE4QUuGq2ciQeg9ovSPzb4auxAmBHXFR23242nEf2Z7sWrbJr8iwvbcC1uBPd6dsnhSYo6toWX163LWYK1oSgC3sfdi8f5jFTvq4jBVNSQZn4nWtfJbtdPEAtqZ3Qo1GTSknnXhttAUBHvC2qjXDxS68GpWBQtozYPzgdB3beVD1vSJ3QNFzK7uwqoWgNJEtNm3w3cuc56Hi8HoiV2Fdzz327VnXqqscwkMt4yQ2XdxCD6ypGy2K3X46g1n2CWq278THp5TRRxgpnxY3cnA5jeEq9ab6szbS168Y2w7xTUkRuoZUCqaGsP7xwecYXjdiN6nvqyMXSbZstUG2wrnkvZTHizCtLBKrxyHd44g2WUvsRMN7oubsPtFN7LBwVGmbJ3B4XDmwRgY7zLSsdzUP9BeSVFGNVHoEhB9TxDdNz9dhoDLuwZMnubzmCpfMv9nyAf9CieXrNoandWnP6m7z4dg1oWgmNNksHvFc6dsDa2hyUEAeVuPY62qWYcCoC1Mwvx7fAKELocs3a5b3FZ4wQrNVfr2wHeeeH5qWY3Ef3JVpPwyiAqRku9jVn6FNtcy2nqmvyMrykzZdgZkNnbwKe7c5WRJoDkY7aJk7FJ8PgHtYw4nz4zbsFkpFkbq3ZGAeki6BHzaTq7rYEBAus9g8xYBnrYT1XDzDkrKPkqnEgnfNsPnS7XK7D4eGGQgHwKn4SwrdCcyenC7m717Q56WkZFtrPXw13woZ6fNVN8nVsXCU1oEpUXy14pJxoEhyJgEzVzZCYJ6RSQEg7HKdCvLbEBZR4GRtDhhjxZmVD4Mc7gUHo7ZoJ3CXdB6ooEz4NupZyBwS83SkH1Bcb7m3R2qz35E1MRPVA4W2YgpVjj9kvNTr8w6734bVUR2Wp1WYbu3GYDjP2LYteANmaymmGkN1YF799tRBr8mNLVfbdJyBquMmX1eSNg1QFXZNbDihJb5WVYSRNMfC2M9zZfzVN9YN8NbSGdzXg8Nu8UDEYTLJFCdX6hZfjDatNuKwKUi4k5QQY4fhqovHR6DHK9T7vYi9AQFv5AiKVSE7pVeQy7Xuus6zv1ZQTa2RDeFQLpsEXvniPKK5jZZQXNGNTXzawmJnXiRnsj8J3gFm4MydM6XeT3xYR3hTotR4Z6a8K7X1fkXw2ej8UPoR9HXDPJA8Xcapn3TRyd4uc88FHDjbtoc6mZ8d9hERdWvuuXJ1HGTxADfNkjzmnDbFYZ9zqyRWv7hMu7rcJnJNuDKvv5iWzKE8zXxCXBFXxTcoCkWhyz6UHtyEiGiLJ1xmV4dN2rct9NaUAvUZnX61h6xRny9NqKSM9EyvMMdqZWPCGa2JcZojFi5CPWmgwXvMnTDFZ1UfzVXsxjvB5e5tSh84b9k6Ay96SQ2DvDcUD3BGcTCUMQShaxUydSYS3T91J4qhaqZFaXQqe7dXk4XMEwHreTWwRcsnL4pTXtDcCVSfVhZ7GCyC3HEV5Hwb1KGbfhgWED2XD12R6UaDdgnDxjBj9FQ3sBHTFaH1PJwV1MC2ovFDoZJundrVb4hhyVD9GTsw9bmSHUdiB7S8mB"
PROXY_ADDRESS = "Eusy4qFM78PjbgGpkRiAQejEQShmfpK9ajU62VpZsnFUm3xrqQ9hezcxSFJdWQRY44V9C7d4KCfRJTqCGmoDGVxbPkQCA5FrwxWKBotkULjDyVEAdYikb3yjhhMSbcUppkQmbLdLrbVR42HRSFCBNJQWhuY5PgCvtE1fv6Bucc6GdaLv7gzMDpSTJUvE6fvgT7SmmsLu1ituufwUz4ZRVBbv8EUHd2XVzikir6bHuhUnpn4i8yMSaidRsHNQL2y7owtRjbJoStf7h5zu9TCnspw8xewGPPxdHHp1p9Spxb4vSEG5Fni328JVGUEBTvc5qW3GmngUeADZLvv6m9B5M1ucWFGeTa8BcnH9FwyxC5cszyyQz3jzsBh1CrhxvhRKsfjz783Vy1Li7CZcJj6c5MUdXiCH52QTm6DV5Bb4MjWD27CC6f9gp5gcBtTHfeXWe3ao5TwcCtfuJTHugrbj7pTE7ZF92mVeyzBLSkxemb3ArG5zWMC4D1XRDWQjXUNd9GAsdeu1Vk438WmCa3bJ4isNbRxqKdoBQdxTdoTnT6C9MWLNLVYTpy98TuDuWmWsm1eJghAnabYEBnBfvoDExi5bEAZdtwx3iHRY4XBy6MvsNiyLB2Q9Qv2gBXffs6ExaKAWLjGj8XAEkm1ASM6kN14YyecjVpXuFUbro46tkGVD8zk4cqhGD8CQkHrsmowU314jbaDZA2cwk2PZcyHgfDgqeZxYcLryLeBPwkwgkUbBRf1r4owAe4c4CrVGieB7d36ZNtsGHaP6MipuWjEEFyezxLbMw31QEtHdm"
SINGLETON = "0a9a8f5e7226222af86769e0a6a0455e53b9295f600a3e8a6107bca1d6aaf35d"
HODL_COMET = "2e59555f055c1341e64d51267a381f6dbbe572cb725cfc471b35e84bbc258b75"
COMET = "0cd8c9f416e5b1ca9f986a7f10a84191dfb85941619e49e53c0dc30ebf83324b"
EXPECTED_BANK = {SINGLETON: 1, HODL_COMET: 20675038144, COMET: 333439390}


def get(path):
    req = urllib.request.Request(API + path, headers={"User-Agent": "ex73-preflight/1.0"})
    with urllib.request.urlopen(req, timeout=40) as resp:
        return json.load(resp)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--status", action="store_true", help="report state and exit 0 even if no pending proxy box")
    ap.add_argument("--preflight", action="store_true", help="default: abort (exit 2) if no pending proxy box")
    args = ap.parse_args()

    info = get("/info")
    block = get("/blocks?limit=1")["items"][0]
    height = info.get("height")
    if not isinstance(height, int) or height < 1_000_000:
        print(f"ABORT: unexpected Ergo mainnet height {height!r}")
        return 1
    ts = block.get("timestamp", 0) / 1000.0
    print(f"Ergo mainnet API={API} height={height} blockId={block.get('id')} "
          f"blockTime={time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime(ts))}")

    bank_resp = get("/boxes/" + BANK_BOX_ID)
    bank = bank_resp
    if bank.get("spentTransactionId") not in (None, ""):
        print("ABORT: hodlCOMET10 bank box is spent; bank state changed")
        return 1
    toks = {a["tokenId"]: a["amount"] for a in bank.get("assets", [])}
    if toks != EXPECTED_BANK:
        print(f"ABORT: bank token state changed {toks} != {EXPECTED_BANK}")
        return 1
    regs = {k: v.get("renderedValue") for k, v in bank.get("additionalRegisters", {}).items()}
    if regs.get("R4") != "21000000000" or regs.get("R5") != "1" or regs.get("R6") != "1" or regs.get("R7") != "30" or regs.get("R8") != "100":
        print(f"ABORT: bank register state changed {regs}")
        return 1
    print(f"bankBox={BANK_BOX_ID} value={bank.get('value')} tokens={toks} regs={regs} treeBytes={len(bank.get('ergoTree',''))//2}")

    unspent = get(f"/boxes/unspent/byAddress/{urllib.parse.quote(PROXY_ADDRESS)}?limit=20")
    total = unspent.get("total", len(unspent.get("items", [])))
    txs = get(f"/addresses/{urllib.parse.quote(PROXY_ADDRESS)}/transactions?limit=1&offset=0")
    latest_height = txs.get("items", [{}])[0].get("inclusionHeight") if txs.get("items") else None
    print(f"proxyAddress={PROXY_ADDRESS[:24]}... unspentBoxes={total} totalProxyTxs={txs.get('total')} latestProxyTxHeight={latest_height}")

    if total == 0:
        msg = ("ABORT: no pending hodlToken proxy box at Eusy... (unspent=0). "
               "The exploit is conditional on a victim pending mint/burn proxy box; "
               "it cannot be manufactured permissionlessly. Live extractable value now = $0.")
        if args.status:
            print(msg.replace("ABORT: ", "STATUS: "))
            return 0
        print(msg)
        return 2

    for b in unspent.get("items", []):
        tmap = {a["tokenId"]: a["amount"] for a in b.get("assets", [])}
        print(f"PENDING_CANDIDATE boxId={b['boxId']} value={b['value']} tokens={tmap}")
    print("GATE PRESENT: pending proxy box(es) found. Set PENDING_BOX_ID, BANK_BOX_ID, BUYER_ADDRESS and run guarded broadcast.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
