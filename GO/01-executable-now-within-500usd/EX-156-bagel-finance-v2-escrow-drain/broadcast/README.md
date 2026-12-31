# EX-156 Bagel Finance V2 (TON) — guarded broadcast package

**Verdict: GO (`executable_within_budget`), razor-thin margin — expected net now ~$5.13**
(raw live economic calculation in `../evidence/economics.json`).
**Default mode is DRY-RUN: nothing is signed or sent unless you pass `--broadcast` AND set
`CONFIRM_BROADCAST=YES` AND provide `TON_MNEMONIC` in env.**

## What this does
From your own TON wallet, sends two internal messages per exploited escrow:
1. `REGISTER_DEPOSIT` (`0x3a8f7c12`) with queryId, public lock hash (`cell("ton")`), amount `1`.
2. `WITHDRAW_JETTON` (`0x1f045490`) with queryId, lock preimage `cell("ton")`, destination/response
   = your wallet, and caller-chosen payout amounts equal to the escrow basket wallets' full balances.

Targets (fresh pinned state masterchain seqno **113972725**, code/data hashes unchanged from dossier):
| Role | Friendly address | Raw address | Code hash (base64) |
|---|---|---|---|
| TDI_Es (`TDI_ESC`, 3 baskets) | `EQBRBreA0bxgUMSzl-C4mWMaEMlne4R1e3ne8TlBcn2Eq8SY` | `0:5106b780d1bc6050c4b397e0b899631a10c9677b84757b79def13941727d84ab` | `O2U2xKVFwfah/k8bcOkIcBL1aq0CjmLG68bqLRjjlak=` |
| Hidden Escrow-001 | `EQAKnUqMsh3P2bOjJZiiPXlQiJVlBwE5vjNRjbtWx-8snmXf` | `0:0a9d4a8cb21dcfd9b3a32598a23d7950889565070139be33518dbb56c7ef2c9e` | `thxhyO+HgYr7+CikAyaIF36DmOpzUPvzKuJbjMPMzAk=` |
| Hidden Escrow-002 | `EQAmXbOJ1TLcRxiG9Wk_ikBq4MrMKy5S4Z9jn6s7uS-nc4mX` | `0:265db389d532dc471886f5693f8a406ae0cacc2b2e52e19f639fab3bb92fa773` | `thxhyO+HgYr7+CikAyaIF36DmOpzUPvzKuJbjMPMzAk=` |

Skipped: `TOI_Es` (`EQCMGkRrPf_v_ocdlR2b-M1YEPT2VEnOY1bwYRbPj50MsQtH`, 5 dust baskets worth
~$0.072; swapping them costs ~0.30 TON / $0.22 > value) and `TONP_Es` (empty).
`TOI_Es` was also the source of a dossier entry-order error: its basket index 2 is REDO and index 4
is CATS (dossier had them swapped), proven by fresh execution and owner mappings.

Payout entries used (raw jetton units, all 9 decimals):
- `TDI_ESC`: i0 `8519551749` STON, i1 `4260690925` DUST, i2 `413370137867` STORM.
- `ESC001`: i0 `1495987495` DUST.
- `ESC002`: i0 `1291191642` STON, i1 `859162717` DUST.

Registration value `0.02 TON` (fresh sandbox proves `0.005` and `0.008 TON` fail/bounce; `0.009 TON`
is the tested minimum; `0.02` is safe and excess is refunded when all baskets are processed).
Withdrawal values `0.35 / 0.20 / 0.30 TON` refund excess to your wallet.

## Requirements
- Node.js >= 18 + npm.
- `TON_RPC_URL` in env: Toncenter v2 JSON-RPC endpoint (`https://toncenter.com/api/v2/jsonRPC` or your
  own endpoint). Optional `TON_API_KEY` for the `X-API-Key` header; keep key in env only.
- For broadcast only: `TON_MNEMONIC` (24 words, env only), optional `TON_WALLET_VERSION` (`v4r2` default
  or `v5r1`), optional `TON_QUERY_BASE` (64-bit base queryId, default `4558313536000000`).
- Wallet must hold at least **0.70 TON** (`MIN_WALLET_BUFFER = 700000000` nanoton). Fund ~1 TON if you
  want headroom; see REPORT §2 for ETH→TON funding. TON public keys/keys never touch this file.
- `run.sh` installs `@ton/ton @ton/core @ton/crypto` into `${EX156_DEPS_DIR:-/tmp/ex156-tx-deps}`.

## Commands (from repo root)
```bash
export TON_RPC_URL="<Toncenter v2 JSON-RPC endpoint>"
# optional: export TON_API_KEY="<key>"          # env only
# optional only for wallet dry-run: export TON_MNEMONIC="<24 words>"
bash execution-campaign/reports/EX-156-bagel-finance-v2-escrow-drain/broadcast/run.sh
```
Dry-run performs live preflight (masterchain seqno, escrow code/data hashes, six basket-wallet
code/data hashes, your wallet balance/seqno if mnemonic present), prints all 3 registrations + 3
withdrawals with exact base64 BOC bodies and expected net, and ends with
`[DRY-RUN OK] Preflight passed; no transaction signed or sent.` It never calls `sendTransfer`.

Broadcast only after reviewing dry-run:
```bash
export TON_MNEMONIC="<24 words>"               # env only; never write to a file
CONFIRM_BROADCAST=YES bash execution-campaign/reports/EX-156-bagel-finance-v2-escrow-drain/broadcast/run.sh --broadcast
```
Expected log: `[BROADCAST] TDI_ESC register...`, `[BROADCAST] TDI_ESC withdraw...`,
`[BROADCAST] ESC001 ...`, `[BROADCAST] ESC002 ...`, then
`result: BROADCAST_COMPLETE` with `finalWalletBalance` and basket-wallet changed checks.
Explorer: https://tonviewer.com/EQBRBreA0bxgUMSzl-C4mWMaEMlne4R1e3ne8TlBcn2Eq8SY ,
https://tonviewer.com/EQAKnUqMsh3P2bOjJZiiPXlQiJVlBwE5vjNRjbtWx-8snmXf ,
https://tonviewer.com/EQAmXbOJ1TLcRxiG9Wk_ikBq4MrMKy5S4Z9jn6s7uS-nc4mX , and your wallet address.

## Abort conditions (enforced; do not bypass)
- `TON_RPC_URL` missing; `--broadcast` without `CONFIRM_BROADCAST=YES` or `TON_MNEMONIC`.
- Any escrow/wallet account not `active`, or code/data hash differs from the pinned hashes
  (`code_hash`/`data_hash` are checked live before every escrow; after registration, escrow data
  must change before withdrawal; after withdrawal, each basket wallet data hash must change).
- Wallet balance < `0.70 TON`.
- Timeout >90s waiting for wallet seqno increment; registration did not change escrow data hash.
- Stop on any error; do not resend a registration blindly (it may consume a new queryId).

## Private mempool / ordering
TON has **no EVM-style public mempool and no Flashbots Protect/MEV Blocker/bloXroute/Merkle/Titan
private builder relay**. External messages go to liteservers/validators; ordering is by seqno and
validator policy. Mitigation: keep the wallet pre-funded/pre-deployed, use a low-latency RPC or own
liteserver, send each `REGISTER` then immediately `WITHDRAW`, and poll seqno (~1s). A copycat sees
the public escrow call in blocks, but cannot withdraw your registered queryId (owner check error
411/413); they can only race other escrows. Worst-case if you are front-run on all escrows is gas
spent (~0.05 TON) with no principal at risk.

## Rollback / exit plan
- TON messages are irreversible. If register lands but withdraw fails/times out, the escrow record
  remains owned by your wallet: retry the withdraw body with the same queryId (or this script's
  plan) while keeping the registry entry. If a basket wallet transfer fails after some succeeded,
  create a fresh registration/queryId for remaining baskets.
- After the 6 baskets land in your wallet, swap the three combined jetton balances to TON:
  STON.fi router for **STON** (quoted `3.950242651 TON`) and **STORM** (`1.130216667 TON`);
  DeDust Router v2 for **DUST** (`2.631744473 TON`, pool `EQDcm06RlreuMurm-yik9WbL6kI617B77OrSRF_ZjoCYFuny`)
  = **7.712203791 TON** gross before swap gas (~0.22 TON budgeted).
- Repatriate TON to Ethereum ETH via **NEAR Intents 1Click** (`POST https://1click.chaindefuser.com/v0/quote`,
  `originAsset=nep245:v2_1.omni.hot.tg:1117_`, `destinationAsset=nep141:eth.omft.near`,
  deposit TON through the returned intent address with the wallet memo; quote at 7.8356 TON gave
  ~0.003656 ETH ≈ **$5.648 expected** / $5.592 min at 1% slippage, est. 19s). Fallback: OKX/Binance
  TON→ETH sale, or TON→USDT on DEX then USDT0 (~0.03% + gas, ~1 day). See REPORT §2.
