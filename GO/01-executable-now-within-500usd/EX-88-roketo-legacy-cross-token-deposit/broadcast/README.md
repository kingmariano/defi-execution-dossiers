# EX-88 — Roketo legacy cross-token FT deposit drain (NEAR mainnet) — broadcast package

**Verdict:** GO · **Category:** `executable_within_budget` · **Contract:** `roketodapp.near`
**Pinned live state:** NEAR block `230537207` (hash `59DazUZGpX7t8sBjqiEHpHd3HWu4tsMPuGe9zB8ro8Uz`, timestamp `2026-12-24T21:52:21.573035Z`)
**Deployed WASM SHA-256:** `95d16dbed1813397473483c97cfd06d3765ea5aae8da90c5ca72339fdf8a7ba5` (code hash `B5py5CH9c25f6rEXC2CmRtnunkN9BMXjtXbbuSoqcEFn`, 346,199 bytes)

## What this does

`roketodapp.near`'s `ft_on_transfer(Deposit)` credits the raw `amount` of the **calling** FT to an existing stream's `balance` without checking that the calling FT equals the stream's target token. The stream keeps its target token (e.g. PARAS, DBIO, DAI). After the owner calls `start_stream`, the receiver's `update_account` pays out `min(stream.balance, tokens_per_tick * elapsed)` of the **target token** from `roketodapp.near`'s pooled balance, keeping the 10% commission. Repeating the cycle leaves 10% each time, so up to ~100% of each pooled target FT can be drained with cheap MYRIA as the source deposit.

At the pin the contract holds 8 drainable listed FTs with live value: DAI 6.459, REF 42.579, PARAS 1,016,066.52, DBIO 2,665,627.35, SKYWARD 0.02018, OCT 3.900, AURORA 0.0716, SHRM 32.17. Its 941.01 native NEAR is **not** reachable (FT deposit requires non-NEAR stream; native `deposit()` only accepts NEAR).

## Files

- `exploit.mjs` — guarded Node script. Default `--dry-run` performs read-only live preflight and prints the plan. `--broadcast` signs/sends transactions only after explicit env confirmation.
- `run.sh` — wrapper (`./run.sh --dry-run` default; `./run.sh --broadcast` requires env).
- `package.json` — optional `near-api-js@5.1.1` dependency for broadcast signing (`npm install --no-save`). Dry-run uses built-in `fetch` only.
- `exit_plan.json` — exact Ref Finance pools/amounts and NEAR Intents bridge quote for exiting drained tokens to ETH.

## Environment variables (values only in your shell; never write them into files or logs)

| Variable | Use |
|---|---|
| `NEAR_RPC_URL` | Optional; default `https://free.rpc.fastnear.com` (public, no key). Use your own node for broadcast. |
| `NEAR_SENDER_ACCOUNT` | Owner/sender NEAR account that holds source MYRIA and 1 raw unit of each target token. |
| `NEAR_SENDER_PRIVATE_KEY` | Sender full-access private key (ed25519:...). **Broadcast only; never commit/log.** |
| `NEAR_RECEIVER_ACCOUNT` | Distinct receiver NEAR account that receives drained tokens. |
| `NEAR_RECEIVER_PRIVATE_KEY` | Receiver private key. **Broadcast only; never commit/log.** |
| `CONFIRM_BROADCAST` | Must equal `YES_I_UNDERSTAND_LIVE_NEAR_TXS` for `--broadcast`. |
| `TOKEN_PLAN_JSON` | Optional override, e.g. `'{"PARAS":1,"DBIO":1}'`. Default gas-aware optimum at pin 230537207 is DAI 3, REF 2, PARAS 4, DBIO 4 passes (13 total). Dust targets SKYWARD/OCT/AURORA/SHRM are skipped because their entire pool value is below one pass of gas/commission. |

The default plan needs **4,090,415.90018545 MYRIA** (`4090415900185450292578763` raw) as source deposits, plus >=1 raw of each of the 4 target tokens (DAI/REF/PARAS/DBIO) for stream creation, plus ~0.46 NEAR gas/commission budget (modeled conservatively at 0.02 NEAR/pass + 0.20 NEAR base, including the 0.001 NEAR `operational_commission` per start/update). **Sender and receiver must be different accounts** (same-account sender=receiver triggers the legacy account-insertion panic).

## Commands

```bash
# 1) Read-only preflight + plan (no keys needed, never signs)
cd execution-campaign/reports/EX-88-roketo-legacy-cross-token-deposit/broadcast
./run.sh --dry-run

# 2) Acquire capital before broadcast (manual, from your funded NEAR/wNEAR wallet):
#    - Buy 4,090,416 MYRIA via Ref Finance pool 2448 (MYRIA/wNEAR), cost 25.5906 wNEAR (~$56) at pin.
#    - Buy a tiny amount (>=1 raw unit) of each target token (DAI, REF, PARAS, DBIO) via the Ref pools in exit_plan.json.
#    - Keep ~0.5 NEAR in the sender (and ~0.1 NEAR in receiver) for gas/commission (2 NEAR conservative budget).
# 3) Install the optional signing dependency once:
npm install --no-save

# 4) Broadcast ONLY when you intend to spend your own funds:
export NEAR_SENDER_ACCOUNT="your-sender.near"
export NEAR_RECEIVER_ACCOUNT="your-receiver.near"
export NEAR_SENDER_PRIVATE_KEY="<from your secret store>"
export NEAR_RECEIVER_PRIVATE_KEY="<from your secret store>"
CONFIRM_BROADCAST=YES_I_UNDERSTAND_LIVE_NEAR_TXS ./run.sh --broadcast
```

Expected dry-run output (abridged): `code_sha256_verified: true`, `code_hash: B5py5CH9...`, 4 targets (DAI 3, REF 2, PARAS 4, DBIO 4), `plannedSourceMyriaRaw: 4090415900185450292578763`. Expected net at pinned state after source acquisition, 0.46 NEAR gas budget, live CP exit math and 1Click bridge spread: **≈ $388.00** (expected final 0.291069 ETH = $449.98 quote USD vs $61.98 min capital; ~6.26× on capital; see `evidence/economics_calculations.json`).

## Preflight / abort conditions

The script aborts (before any signing in dry-run; before any transaction in broadcast) if:
- `roketodapp.near` code hash or WASM SHA-256 differs from the pinned values;
- any planned target token is missing/inactive or its legacy balance is zero or decimals != 18;
- sender holds less MYRIA than the planned raw source or less than 1 raw of a target token;
- sender == receiver;
- `CONFIRM_BROADCAST` is absent/wrong (broadcast mode).
During broadcast, stop immediately if any RPC/transaction fails or legacy balance is unexpectedly reduced; do not re-run blindly.

## Private mempool / ordering / copycat risk

NEAR mainnet has **no private mempool or builder relay** like Flashbots; all transactions are gossiped/public and ordered by the block producer. Mitigations: (1) pre-fund source MYRIA and prepare/execute quickly; (2) run one target token at a time (not all inflated at once) so copycat loss is bounded; (3) use your own or a dedicated RPC (`NEAR_RPC_URL`) rather than a shared public endpoint; (4) streams are owned by `NEAR_SENDER_ACCOUNT` and pay only `NEAR_RECEIVER_ACCOUNT`, so a copycat cannot steal an inflated stream's payout — the worst case is a copycat draining the legacy pooled target token first, leaving our already-deposited MYRIA donation stranded (loss bounded by source MYRIA spent for that target, max ~$56 total + ~$4 gas if all front-run). Check legacy balances in preflight and after each pass.

## Exit / repatriation plan

After broadcast, `NEAR_RECEIVER_ACCOUNT` holds the target tokens (`exit_plan.json` lists payout amounts, pool IDs, expected wNEAR out, and 2%-slippage minimums):
- PARAS -> wNEAR: Ref pool `377` (expected 113.94382 wNEAR)
- DBIO -> wNEAR: Ref pool `1371` (85.88902 wNEAR)
- DAI -> wNEAR: Ref pool `2` (2.93570 wNEAR) (or stable pool `1910`)
- REF -> wNEAR: Ref pool `79` (0.69068 wNEAR)
- dust (SKYWARD/OCT/AURORA/SHRM) is intentionally not farmed (all <$0.003 total vs per-pass gas)
Use Ref Finance (`https://app.ref.finance`) or a Ref swap script; total expected ~203.45923 wNEAR.
Then bridge **wNEAR -> ETH on Ethereum** via NEAR Intents 1Click (`https://1click.chaindefuser.com/v0/quote`; live exact quote 205.46880222150191 wNEAR -> `0.291069198863987646` ETH, `minAmountOut 0.288158506875347769`, ETA ~27 s, ~$0.05 withdraw fee; save request before sending). At pin the 1Click ETH->wNEAR route for funding was 0.04 ETH -> `28.060152570719240352610878` wNEAR (minOut 27.779551 wNEAR, ETA ~45 s, spread ~$0.43). Fallback repatriation: unwrap wNEAR -> NEAR via `wrap.near` and send NEAR to a CEX (Binance/Coinbase/Kraken NEAR deposit, sell to USD, withdraw ETH/stablecoin; KYC/account-tier fees apply); fallback funding: 1Click USDC.e route or CEX NEAR deposit. Verify the 1Click quote is still valid immediately before sending (quotes are short-lived).

Explorer links: `https://nearblocks.io/address/roketodapp.near`, `https://nearblocks.io/address/<sender>`, `https://nearblocks.io/txns/<tx_hash>`, `https://app.ref.finance`, `https://explorer.near-intents.org`.

## Rollback / failure handling

Each pass spends only the source MYRIA deposited into the target stream (donation to legacy contract) plus gas. If `start_stream`/`update_account` fails after the MYRIA deposit, the inflated stream remains owned by sender and can be started then withdrawn by receiver once the issue is resolved (stream state can be read via `get_stream` with the stream id). If a later pass fails, already-drained target tokens remain in receiver and can be sold via `exit_plan.json`; remaining pools stay exposed. Do not retry a pass after the legacy target balance has been drained by someone else (deposit would be wasted). All keys stay in env; rotate/withdraw remaining funds from the two hot accounts after exit.
