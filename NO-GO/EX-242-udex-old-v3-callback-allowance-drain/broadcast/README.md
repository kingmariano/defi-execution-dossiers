# EX-242 — uDEX legacy SpotSwapRouter / SpotLimitOrderRouter callback drain (Polygon) — NO-GO guarded package

> **Verdict: NO-GO (`no_go`).** The unauthenticated V3 swap callback is live in two
> legacy Polygon contracts at pinned block **99,925,701**. Fresh drainable standing
> approvals total **$0.504846 gross** across 23 token-owner pairs (11 value-bearing
> calls). After 2.5M gas ($0.037110), 0.30% non-stable swap fee ($0.000062), and the
> live LI.FI/Relay 0.5-USDC Polygon→Ethereum bridge cost (4.74% ratio, $0.023716),
> all-in net is **$0.443958** — below the **$5** GO minimum. One-shot mutable state, no
> loop, no lock. **Do not broadcast unless you accept sub-$5 dust profit.**

## Files

- `script/EX242Drain.s.sol` — Foundry script; `DRY_RUN=1` default simulates only;
  broadcast requires `PRIVATE_KEY` env and calls `vm.startBroadcast(pk)`.
- `test/EX242Fresh.t.sol` — fresh-pin fork test (4/4 PASS at block 99,925,701):
  old swap drain, old limit drain, current-router rejection (negative control), code hashes.
- `run.sh` — chain-id 137, codehash/size checks, dry-run default, broadcast requires
  `PRIVATE_KEY` + `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX242` +
  `ACKNOWLEDGE_NO_GO=YES_I_ACCEPT_SUB5_PROFIT` + `BROADCAST_RPC_URL` chain check.
- `submit.sh` — wrapper to `run.sh --broadcast`.
- `unsigned_tx.json` / `calldata.txt` — unsigned primary drain tx (167,405 raw native USDC
  from `0xbA41…bD6A` via old swap router) and calldata.
- `foundry.toml` — local build config; `out`/`cache` redirected to `/tmp/opencode` so no
  build artifacts remain in the package (no vendored libs).

## Live targets at pin 99,925,701 (hash 0x1d905b69fcc889afa3a5df0ac78eec4098159d3c22adb18b4741061f5308e87d)

| Contract | Address | Code | Status |
|---|---|---:|---|
| Old SpotSwapRouter (vulnerable) | `0xc6C4013D6f7D4313634798D6E516ef72D1912915` | 15,927 B, keccak `0x911e0611…03c7ea` | live; 18 active approvals |
| Old SpotLimitOrderRouter-family (vulnerable, fork-proven) | `0x34fF34C39DE27Cabf1Ed8976C3C7D4E2d6bb7C3F` | 15,581 B | live; 8 active approvals |
| Old SpotLimitOrderRouter (no approvals) | `0xedebfa40113748b2a3b4b7f5ba509550411b1bb0` | 15,624 B | live; 0 approvals |
| Current SpotSwapRouter proxy (fixed; rejects direct callback) | `0x464599BDaC77E8e5843D5BbC531EC8aD75d3F7b1` | 2,434 B | negative control PASS |

Tokens: native USDC `0x3c499c542cEF5E3811e1192ce70d8cC03d5c3359`, bridged USDC.e
`0x2791Bca1f2de4661ED88A30C99A7a9449Aa84174`, DAI
`0x8f3Cf7ad23Cd3CaDbD9735AFf958023239c6A063`, WPOL
`0x0d500B1D8E8eF31E21C99d1Db9A6444d3ADf1270`, WETH
`0x7ceB23fD6bC0adD59E62ac25578270cFf1b9f619`, USDT0
`0xc2132D05D31c914a87C6611C10748AEb04B58e8F`.

Explorer: https://polygonscan.com/address/0xc6C4013D6f7D4313634798D6E516ef72D1912915 ·
https://polygonscan.com/address/0x34fF34C39DE27Cabf1Ed8976C3C7D4E2d6bb7C3F

## Environment variables (names only; no secrets stored here)

```
RPC_URL                 # Polygon mainnet read RPC
RECIPIENT               # receiving address (broadcast proceeds)
PRIVATE_KEY             # broadcast only; read from env by forge script; never commit/log
BROADCAST_RPC_URL       # optional private RPC for broadcast; defaults to RPC_URL
CONFIRM_BROADCAST       # must equal YES_I_UNDERSTAND_EX242
ACKNOWLEDGE_NO_GO       # must equal YES_I_ACCEPT_SUB5_PROFIT
DRY_RUN                 # set by run.sh; script default 1
```

## Exact commands (from this `broadcast/` directory)

```bash
# Dry-run (default; no key, no broadcast)
RPC_URL="https://polygon.drpc.org" RECIPIENT="0xYourAddress" ./run.sh --dry-run

# Fresh fork test at pin 99925701
POLYGON_RPC_URL="https://polygon.drpc.org" forge test -vv

# Broadcast (NOT RECOMMENDED: NO-GO, sub-$5 dust; requires key in env)
export PRIVATE_KEY="<your-key>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND_EX242"
export ACKNOWLEDGE_NO_GO="YES_I_ACCEPT_SUB5_PROFIT"
RPC_URL="https://polygon.drpc.org" RECIPIENT="0xYourAddress" ./submit.sh
```

Expected dry-run output: preflight chain=137, latest block, code_ok=true; Foundry
logs 11 `drained token` / `amount` pairs and `DRY_RUN complete; no transaction broadcast.`

## Preflight / abort conditions

1. `RPC_URL` or `RECIPIENT` missing -> abort.
2. chain id != 137 -> abort.
3. Old router code hash != `0x911e06118206df29c1f095781702d3c841c8fec7b346d621f15ec7e79703c7ea`
   or old limit code size != 15,581 -> abort (upgrade/fix).
4. Broadcast: missing `PRIVATE_KEY`, wrong confirmations, or broadcast RPC chain != 137 -> abort.
5. Any callback reverts for a pair (revoked/zero balance) -> script skips zero amounts;
   unexpected revert reverts the whole transaction, loss = gas only.
6. Post-run verify victim allowances decreased and `RECIPIENT` token balances increased.

## Private mempool / ordering

Polygon PoS is EVM with a public Bor/validator mempool and **no Flashbots Protect or
MEV Blocker mainnet endpoint**. Use a private submission path: bloXroute BDN
(`polygon` network private tx / `blxr_submit_tx` via authenticated endpoint), an
own/private Polygon node, or a direct validator/sequencer-adjacent RPC; never expose
the callback calldata in a public mempool. To be first: preflight at latest block, pack
all 11 drains into one atomic transaction, submit privately with adequate priority fee.
Copycat: any observer can decode the calldata and replace `msg.sender`/recipient by
calling the same public callback with the same victim (attacker gets tokens), so public
mempool risks theft of the entire ~$0.50; worst-case loss is gas (~$0.037) if privately
included but front-run, or reverted.

## Rollback / exit plan

No principal is supplied; each callback atomically pulls `min(balance, allowance)` from
the victim to `msg.sender`. If the first tx fails, state is unchanged (loss gas only);
re-run preflight only while `drained calls > 0`. After draining on Polygon: swap WPOL
and WETH to native USDC (Uniswap/QuickSwap, ~$0.012 value, price impact negligible),
keep USDC/USDC.e/DAI/USDT0, then bridge native USDC to Ethereum via LI.FI/Relay
(0.5 USDC quote: 0.000307898 ETH, 4.74% cost, ~4 s) or Circle CCTP standard; fallback
CEX or retain on Polygon. If bridging fails, tokens remain in `RECIPIENT` on Polygon.
