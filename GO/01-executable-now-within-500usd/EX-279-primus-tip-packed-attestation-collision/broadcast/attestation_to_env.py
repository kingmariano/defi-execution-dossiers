#!/usr/bin/env python3
"""Read a Primus attestation response JSON and print shell export lines for run.sh.
Expected JSON object fields (from Primus zkTLS SDK result):
{
  "recipient": "0x...",
  "request": {"url":"...", "header":"...", "method":"GET", "body":""},
  "responseResolve": [{"keyName":"...", "parseType":"...", "parsePath":"$[2]"}],
  "data": "...",
  "attConditions": "[...]",
  "timestamp": 1798506629808,
  "additionParams": "{\"a\":...}",
  "signature": "0x..."
}
Also accepts the SDK field name `reponseResolve` (typo used on-chain).
"""
import json, shlex, sys
p = sys.argv[1] if len(sys.argv) > 1 else "attestation.json"
d = json.load(open(p))
a = d.get("attestation") if isinstance(d.get("attestation"), dict) else d
req = a.get("request")
if isinstance(req, list):
    if len(req) != 1:
        raise SystemExit("only single-request attestations are supported for this exploit")
    req = req[0]
rr = a.get("responseResolve") or a.get("reponseResolve")
if not rr or len(rr) != 1:
    raise SystemExit("attestation must contain exactly one responseResolve")
sig = a.get("signature") or (a.get("signatures") or [None])[0]
if not sig:
    raise SystemExit("missing signature")
vals = {
    "ATT_RECIPIENT": a["recipient"],
    "ATT_REQUEST_URL": req["url"],
    "ATT_REQUEST_HEADER": req.get("header", ""),
    "ATT_REQUEST_METHOD": req.get("method", "GET"),
    "ATT_REQUEST_BODY": req.get("body", ""),
    "ATT_RESP_KEY": rr[0].get("keyName", ""),
    "ATT_RESP_PARSE_TYPE": rr[0].get("parseType", ""),
    "ATT_RESP_PARSE_PATH": rr[0]["parsePath"],
    "ATT_DATA": a.get("data", ""),
    "ATT_CONDITIONS": a.get("attConditions", ""),
    "ATT_TIMESTAMP": str(int(a["timestamp"])),
    "ATT_ADDITION_PARAMS": a.get("additionParams", ""),
    "ATT_SIGNATURE": sig,
}
for k, v in vals.items():
    print(f"export {k}={shlex.quote(str(v))}")
