# EX-27 — Sparkswap sDAI burn/sync sandwich — guarded broadcast package (NO-GO)

**Verdict at 2026-12-22 / PulseChain block 28367912: NO-GO.** The bug is live and unguarded,
but the maximum extractable profit is **<$5** even with free SPARK inventory (max $3.25 gross /
$3.11 net at optimal 36.07M SPARK; $0.60 gross / $0.57 net at the dossier's 2.02M SPARK size),
and buying SPARK on-market to run it is loss-making. This package is complete and guarded; the
default preflight is designed to abort at the $5 profit threshold. No secrets live here.

## Files

| File | Purpose |
|---|---|
| `Ex27Sandwich.s.sol` | Standalone Foundry script, `vm.startBroadcast(PRIVATE_KEY)`; 2 approvals + 3 same-EOA calls (front-sell SPARK, call `0xe1423962`, buy back with all WPLS). No forge-std needed. |
| `run.sh` | Preflight (chain-id 369, code hash, pair not drained, sender balance, expected-profit gate) → dry-run by default → broadcast only with `CONFIRM_BROADCAST=YES` and nonzero min-outs. |
| `unsigned_txs.json` | Unsigned calldata templates for approvals + 3 exploit txs (placeholder recipient `0x...dEaD`). |
| `addresses.json` | Chain/contract/bridge addresses. |
| `foundry.toml` | Compiler config (solc 0.8.24, cancun). |

## Environment variables (names only; never commit values)

- `RPC_URL` — PulseChain RPC endpoint (public endpoint used for evidence: `https://rpc.pulsechain.com`; no key-bearing URL in files).
- `PRIVATE_KEY` — funded EOA key; read by script via `vm.envUint("PRIVATE_KEY")`, never written to files. For dry-run it only derives the sender and simulates; no tx is sent without `--broadcast`.
- `EXPLOIT_AMOUNT_SPARK` — wei of SPARK to front-sell. Dossier size: `2020758848898013800000000` (2,020,758.8488980138 SPARK). Fork-verified optimum is `36065269428826253442966831` (36,065,269.4288262534429668315 SPARK, ~$1,418).
- `MIN_PROFIT_USD` — preflight abort threshold (default `5`; live result is ~$0.60 so default aborts; set `0.01` only to inspect the simulation).
- `MIN_OUT_FRONT_WPLS`, `MIN_OUT_BACK_SPARK` — nonzero minimum outs required for broadcast (e.g. fork values `15000000000000000000000000` / `2000000000000000000000000`, adjust to live quote).
- `DEADLINE_SECONDS` — optional deadline offset, default 120.
- `CONFIRM_BROADCAST` — must equal `YES` to add `--broadcast`.

## Exact commands

```bash
cd execution-campaign/reports/EX-27-sparkswap-sdai-burn-sandwich/broadcast
export RPC_URL=<pulsechain-rpc-url>          # e.g. https://rpc.pulsechain.com
export PRIVATE_KEY=<funded-attacker-key>     # never commit; or use an env loader of your choice
export EXPLOIT_AMOUNT_SPARK=2020758848898013800000000

# Default: preflight + forge simulation only (no broadcast). Live state aborts at the $5 gate:
./run.sh

# To inspect the simulation despite the sub-$5 gate (sender must already hold SPARK):
MIN_PROFIT_USD=0.01 ./run.sh

# Guarded live broadcast (NOT recommended at current state; only if state changes and profit > gate):
export MIN_OUT_FRONT_WPLS=15000000000000000000000000
export MIN_OUT_BACK_SPARK=2000000000000000000000000
CONFIRM_BROADCAST=YES ./run.sh
```

## Addresses (PulseChain chain ID 369)

- Trigger (no access control): `0x99Af6805aE3facA9aEc1987b4ba75868291D0Dcf` (selector `0xe1423962`; runtime 4,289 B; sha256 of 0x-prefixed hex `52366ab65d5290e8344de992929b2d19dfc00bf986a75d8de6adac4f9ed97950`).
- Router `0x76C08825b4A675FD6a17A244660BabeB4ADA79d5` (EOA caller passes `msg.sender == tx.origin` gate).
- sDAI/SPARK pair `0x9095D464A29Abd1B840C1C5205FB602ae5b011FF` (pin reserves 723.091429452209598196 sDAI / 404,151.769779602760178365 SPARK).
- SPARK/WPLS pair `0x33208439e1B28B1d6fCfbB6334e9950027Ee3B52` (pin reserves 44,322,655.445592306579002479 SPARK / 365,029,453.095159824212528836 WPLS).
- SPARK `0x6386704cD6f7A584EA9D23cccA66aF7EBA5a727e`; WPLS `0xA1077a294dDE1B09bB078844df40758a5D0f9a27`; sDAI `0x30FCB23A906493371b1721C8feb8815804808D74`; DAI `0xefD766cCb38EaF1dfd701853BFCe31359239F305`.
- Fixed treasury recipient of trigger proceeds: `0x3CD924A1b850ecdB093D77B682150E29bE75C21e`.

## Expected output (at pinned state, A = dossier size)

Preflight reads pair reserves (`723.091...` sDAI, `404151.769...` SPARK), sender SPARK ≥ A, and
prints estimated gross profit ~`$0.60` (or ~`$3.25` at max size) then **aborts** at `MIN_PROFIT_USD=5`.
If overridden, dry-run simulation logs:

- `wplsOut = 15,840,618.920577677033080428` WPLS
- `finalSpark = 2,035,682.522402014002684977` SPARK
- net profit `14,923.673504000202684977` SPARK (treasury WPLS 3,003,915.303049307677860299 vs 3,282,065.150502914086868262 without sandwich)
- For max size A=36,065,269.428826253...: profit `80,717.575430890196557733` SPARK.

## Abort conditions (in `run.sh` / script)

- chain-id != 369; bytecode hash != expected; pair sDAI balance = 0 or drained/already triggered; sender SPARK < amount; estimated gross profit < `MIN_PROFIT_USD`; `CONFIRM_BROADCAST` != YES; missing/zero min-outs on broadcast; tx reverts (router caller/periphery whitelist, trigger burn/swap, deadline, min-out).
- After tx1 lands and tx2/3 fail: you are left holding WPLS (sold SPARK) or SPARK; recover by swapping WPLS→SPARK on the pair; no protocol lock; worst case price/slippage loss plus gas (~$0.002) and ~1% round-trip fees.

## Explorer / bridge / private-mempool

- Explorer: `https://otter.pulsechain.com/address/0x99Af6805aE3facA9aEc1987b4ba75868291D0Dcf` (and token/pair pages).
- Bridge: Official PulseChain Bridge (OmniBridge+AMB), ETH↔PulseChain; Ethereum token mediator `0x1715a3E4A142d8b698131108995174F37aEBA10D`, PulseChain token mediator `0x4fD0aaa7506f3d9cB8274bdB946Ec42A1b8751Ef`; 0% inbound / 0.30% outbound (pub. measurement; verify live), min 0.018 token, ~14–19 min. Details and UNVERIFIED caveats in `../evidence/cross_chain_routes.md`.
- Private mempool: **no Flashbots Protect / MEV Blocker / bloXroute / Merkle / Titan or documented sequencer private endpoint found for PulseChain 369.** The 3 calls are same-EOA nonce-ordered; submit all three together via a direct RPC/validator with tight min-outs and deadline, or pre-position private orderflow. Without a private route, a searcher could see the front-sell tx; the edge is sub-$5 so copycat risk is uneconomic, but do not assume privacy.
