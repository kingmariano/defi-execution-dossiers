# EX-240 Swing legacy `Switch` residual-balance sweep — guarded broadcast package (Polygon PoS, chain id 137)

**Verdict: NO-GO (`no_go`).** The bug is live and permissionless at fresh Polygon block **99,925,570** (2026-12-30T01:24:51Z, hash `0xec9864250efffe3191214f6ed4e87da561bda6b9ebf367c38444d9a998977552`), but the legacy contract `0xf663f00147b03487f94fD4a3DC4E76Fb6B2C7D85` holds exactly **1 MATIC** and no other real token. The optimal call returns **53,946 micro USDC.e = 0.053946 USDC.e**; after target-chain gas (~0.0728 MATIC worst-case node estimate = ~$0.00395) the on-chain net is **~$0.0500**, far below the **$5** GO threshold. It is a one-time sweep (second call reverts), non-loopable, and Cross-chain repatriation fixed fees exceed the gross value (net to ETH treasury ≤ $0). Package complete for audit/reproduction; do not broadcast for profit.

## Addresses (live at pin 99,925,570)

| Role | Address / value |
|---|---|
| Vulnerable legacy Switch | `0xf663f00147b03487f94fD4a3DC4E76Fb6B2C7D85` (runtime 13,015 B, keccak `0x8eaca21126763941dae59a0414aa16df41879ffa1bf6dfd6328779d5356c4ed5`, unverified, no owner/withdraw) |
| Native residual | `1,000,000,000,000,000,000` wei (1 MATIC) |
| USDC.e (dest token) | `0x2791Bca1f2de4661ED88A30C99A7a9449Aa84174` (6 decimals) |
| Native sentinel | `0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE` |
| Live optimal route at pin | `distribution = [1,0,0,0,0,0]` (QuickSwap direct; quote == swap output 53,946) |
| Dossier pin 99,800,000 | distribution was `[0,0,1,0,0,0]` (Sushi) and output 56,316; stale routing at fresh pin |
| Wrapped POL / Sushi pair (legacy) | WPOL `0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270`; QuickSwap pair `0x6e7a5FAFcec6BB1e78bAE2A1F0B612012BF14827` |

Explorer: `https://polygonscan.com/address/0xf663f00147b03487f94fD4a3DC4E76Fb6B2C7D85`

## Files

- `script/EX240Sweep.s.sol` — Foundry script: reads `PRIVATE_KEY` from env only in broadcast mode; calls `getExpectedReturn(ETH, USDC.e, contractBalance, 1, 0)` then `swap(ETH, USDC.e, 0, 0, distribution, 0)` from the sender EOA; asserts USDC.e balance gain equals returned amount and contract native balance becomes 0.
- `run.sh` — guarded launcher: dry-run default; chain id 137, target balance >0 and positive quote checks; broadcast requires `--broadcast` + `CONFIRM_BROADCAST=YES` + `PRIVATE_KEY` + sender ≥0.06 MATIC.
- `submit.sh` — wrapper to `run.sh`.
- `unsigned_txs.json` — unsigned calldata template for the single call (no key/signature).
- `foundry.toml`, `lib/forge-std/` (vendored, unlisted).

## Environment variables (names only; never write values in files)

- `RPC_URL` — Polygon PoS chain id 137 RPC endpoint.
- `SENDER_ADDRESS` — optional dry-run sender (default `0x…bEEF`, cheat-funded locally only).
- `MIN_OUT_USDC6` — optional minimum acceptable quote in USDC.e micro-units (default 0; e.g. 50000).
- `PRIVATE_KEY` — only for `--broadcast`, read from env inside script; never stored/passed on CLI.
- `CONFIRM_BROADCAST` — must be `YES` for live broadcast.

## Exact commands

```sh
cd execution-campaign/reports/EX-240-swing-legacy-switch-balance-sweep/broadcast
export RPC_URL=<Polygon chain id 137 RPC>
# 1) Dry-run (default): read-only simulation; no broadcast, no key needed
./run.sh

# 2) Deliberate live reproduction (NO-GO; needs funded EOA with ~0.073 MATIC gas)
export CONFIRM_BROADCAST=YES
export PRIVATE_KEY=<env only>
./run.sh --broadcast
```

## Expected output

- Preflight: `Preflight OK: chain=137 target_balance_wei=1000000000000000000 quote_usdc6=53946 gasPriceWei=...` (quote/balance move only if a third party sweeps first; block refused if balance 0).
- Dry-run: `getExpectedReturn quote (USDC.e 6dec) 53946`, `swept output (USDC.e 6dec) 53946`, `sender USDC.e gain 53946`, `contract native after 0`. Verified dry-run log: `../evidence/broadcast_dryrun.log` (exit 0).
- Broadcast: one tx to `0xf663…7D85`, gas ~186k–265k (`eth_estimateGas` at pin returned 264,850; fork measured 205,558 gas inside call), output 53,946 micro USDC.e to sender, target balance 0.

## Abort conditions

- `RPC_URL` chain id != 137; target `balance == 0` (already swept/front-run); quote == 0 or below `MIN_OUT_USDC6`.
- Sender MATIC balance <0.06 MATIC in broadcast mode; `PRIVATE_KEY` missing or `CONFIRM_BROADCAST != YES`.
- State changed: `getExpectedReturn` no longer returns a usable distribution, swap reverts, output != quote, USDC.e gain mismatch, target balance not zeroed, or contract has residual USDC.e (unexpected).
- RPC error/rate-limit; retry with alternate Polygon RPC or own node.

## Private mempool / ordering

Polygon PoS has no canonical permissionless Flashbots-Protect-style bundle relay on its public Bor mempool; MEV Blocker and Flashbots Protect are Ethereum-mainnet routes. Options: submit directly to an own Bor node or a validator/direct RPC, or use a private transaction endpoint such as bloXroute Protect for Polygon if you already have an enterprise account (API-key URL from env, never stored). Default public RPC submission is acceptable here only because value is ~$0.05: a copycat sees the calldata and can replicate the zero-capital call in the same/next block, but earns at most $0.05 gross and the tx is atomic. Worst case for the sender is lost gas (~$0.003) if front-run. The one-time residual is the only value; once swept the contract balance is 0 and the path is dead.

## Cross-chain funding / exit

- **ETH → Polygon:** Polygon PoS Bridge (`0xA0c68C638235ee32657e8f720a23ceC1bFc77C77`, deposit ETH, ~5–10 min), LI.FI/Jumper or Relay (fixed/percent fee), or CEX withdrawal on Polygon. Native POL/MATIC is the gas token; sending ETH via PoS bridge requires ~$1–$5 L1 gas plus destination gas, dwarfing the $0.05 gross.
- **Polygon → ETH:** USDC.e -> native USDC (Uniswap/Curve on Polygon, ~0.01–0.05% + gas) -> Circle CCTP or Polygon PoS Bridge withdrawal (L1 mint/claim gas + multi-hour checkpoint; fixed cost ~$1–$5), or CEX deposit/withdraw with minimum/withdrawal fee. For 0.054 USDC the fixed costs exceed the asset; net repatriated to ETH treasury is ≤ $0 (leave on Polygon only yields ~$0.050). No profitable bridge route exists.

## Rollback / exit plan

Single atomic call; if it reverts, only gas is spent. If it lands, the sender holds 53,946 micro USDC.e and the target balance is 0; no approvals, no escrow, no debt, no lock. Do not attempt a second call (reverts `UniswapV2: INSUFFICIENT_OUTPUT_AMOUNT`). Do not bridge $0.05 economically.
