# EX-94 Obyte Friends old-AA term-overflow + referral-mint — guarded broadcast package (Obyte DAG, non-EVM)

**Verdict: NO-GO · Category: `no_go` · Chain: Obyte mainnet (DAG, autonomous agents; no EVM).**
**Pinned state: MCI 12293812 (2026-12-24T20:23:04Z); fresh dry-run recheck MCI 12293843 shows identical balances/definitions.**
**Why NO-GO:** the term-overflow (`term=3650000` -> unlock date `+012020-05`, ASCII `+` sorts below `2026-...`) and
old-AA referral mint are real/live, but the only on-chain exit — Oswap old-FRD/GBYTE market
`RYD36EAZWEZVNZ6T2KJI4HJJH6ABYYI5` — holds just **16,624,573 raw FRD (0.016624573 FRD)** and
**27,503,727 bytes (0.027503727 GBYTE)** with **0 24h volume**. Gross realizable value is **~$0.111**; after 135
minting cycles net ~**$0.10**, far below the $5 GO floor, and Counterstake bridge/Oswap round-trip costs (~$2.8)
exceed it. Nominal AA balances (360.313771288 GBYTE / 332.106373065 FRD ≈ $1,455 / $2,224 at oracle marks) are
**not** extractable per-account and FRD has no observable buyer; do not count nominal value as cash.

**NEVER broadcast from this repo blindly. No WIF/private key is stored in any file.**
The dry-run mode is read-only and requires no key. Broadcast mode is gated by `CONFIRM_BROADCAST=YES` and
`CONFIRM_NO_GO_OVERRIDE=YES` and reads keys only from env. Obyte has **no private mempool**; see ordering notes.

## Addresses / state (verified live via hub `https://obyte.org/api`)

| Role | Address / value |
|---|---|
| Old vulnerable AA (`FRDOT...`) | `FRDOT24PXLEY4BRGC7WPMSKXUWUFMUMG` — definition nonce **271875**; no max term; ghost check after overwrite; base **360,313,771,288 bytes**; old FRD **332,106,373,065 raw**; `total_locked` 584,858,018,108 raw FRD; `total_locked_bytes` 360,311,482,000 bytes; `min_balance_instead_of_real_name` state override **5,000,000,000** raw (5 FRD); `ceiling_price` 1.970826445495247 |
| New fixed AA (`FRDOJX6...`) | `FRDOJX6EL3STQRKZVJ4V6E6L4TKBHAEA` — nonce **381562**; term max 3650 present; base **119,000,078,991 bytes**; same overflow term bounces `"minimum term is 365 days and maximum term is 3650 days"` |
| Old FRD asset (issuer = old AA) | `URuZVWATxJhy1mmlCbgbXBrPBH6xzbhTUJ0bmpLTtcw=` |
| Old governance AA | `TDPGEXEUNXQFV2SVTJEKGDTL4EDFS226` |
| Old rewards AA | `TU54DXPXLYIMRMKYURIIEYHVMBDBKOCD` |
| Oswap old FRD/GBYTE market | `RYD36EAZWEZVNZ6T2KJI4HJJH6ABYYI5` — reserves 16,624,573 raw FRD / 27,503,727 bytes (0.027503727 GBYTE) |
| Oswap GBYTE/ETH_2 pool | `AGGZ6CBX77BX2T353GEF765VBXF6ROWA` — 558,092,697,171 bytes / 145,390,177 ETH_2 raw; swap_fee 0.3% |
| Oswap GBYTE/USDC_2 pool | `WQA2UDP5R5FTHBNA5QMKW63QKSEMJM3G` — 1,561,991,805,176 bytes / 64,464,344 USDC_2 raw; swap_fee 0.3% |
| Counterstake ETH Ethereum→Obyte export | `0x1057ce85F19b1338E1ea0f18ab733F2191683456` (alternate `0x74aF8A878317E0F6e72e302FbcDF5f3009186398`); import AAs `HMB57L2KHMXHJ5OO7ZPTBP4AA3NAATOK`, `UUHRSJZOQK25ICZRLPN3I2TGSDZSUM2A` |
| Counterstake USDC Ethereum→Obyte export | `0x4ADD6AB943e7908Bb51e7878755D0CA322C898d6`; import AA `APK5BB3FHLOPEU45D6ACELSH4UI2MEHL` |
| Counterstake GBYTE Obyte→Ethereum export AA | `H2SVLDNYWYI3ISCQYH5VSTOTQBJ7PZSU` → Ethereum ERC-20 GBYTE `0x31F69dE127C8A0fF10819C0955490a4Ae46Fcc2a` |

Explorer links: https://explorer.obyte.org/address/FRDOT24PXLEY4BRGC7WPMSKXUWUFMUMG ·
https://explorer.obyte.org/address/RYD36EAZWEZVNZ6T2KJI4HJJH6ABYYI5 ·
https://oswap.io/#/swap/RYD36EAZWEZVNZ6T2KJI4HJJH6ABYYI5 ·
https://counterstake.org/audit

## Files

| File | Purpose |
|---|---|
| `obyte_execute.cjs` | Chain-native Node script: read-only preflight/plan via HTTP hub (no deps needed); optional gated broadcast path using `obyte` SDK `client.post.message` + hub response polling. No keys inside; reads env only. |
| `run.sh` | Guarded wrapper: defaults to `--dry-run`; broadcast enforces `CONFIRM_BROADCAST=YES`, `CONFIRM_NO_GO_OVERRIDE=YES`, R/F WIF/address env vars, and `NODE_PATH` with `obyte@0.2.1`. |
| `package.json` | Declares `obyte@0.2.1` (install outside repo; no `node_modules` committed). |

## Exact commands

```bash
cd execution-campaign/reports/EX-94-obyte-friends-term-overflow-referral-mint/broadcast

# 1) Read-only dry-run / preflight / plan (NO key needed; no transaction):
./run.sh --dry-run

# Optional deps only for the gated broadcast path (outside repo):
npm install --prefix /tmp/ex94-tx obyte@0.2.1

# 2) DANGER: broadcast is NO-GO. Requires attested R and F accounts and env keys only.
#    R = normal referrer (term=365, >=5 FRD-equivalent deposit); F = farmer (term=3650000, ref=R).
export CONFIRM_BROADCAST=YES
export CONFIRM_NO_GO_OVERRIDE=YES
export NODE_PATH=/tmp/ex94-tx/node_modules
export OBYTE_ADDRESS_R="<R attested Obyte address>"
export OBYTE_ADDRESS_F="<F attested Obyte address>"
export OBYTE_WIF_R="<env only; never commit>"
export OBYTE_WIF_F="<env only; never commit>"
# Step order (each waits for AA response):
./run.sh --broadcast deposit-r
./run.sh --broadcast deposit-f
./run.sh --broadcast withdraw-f
./run.sh --broadcast cycle-f 99          # 99+ cycles to mint >=5.000000001 FRD to R
./run.sh --broadcast replace-r 5000000001
# Exit (manual; economically irrational): mint extra FRD and swap via Oswap pool RYD36EA...; NO-GO.
```

Env vars (names only): `OBYTE_ADDRESS_R`, `OBYTE_ADDRESS_F`, `OBYTE_WIF_R`, `OBYTE_WIF_F`, `OBYTE_DEPOSIT_BYTES`
(default 10,000,000,000 bytes = 10 GBYTE > 9,854,142,228 minimum at ceiling 1.9708), `OBYTE_CYCLES` (default 99),
`OBYTE_REPLACE_FRD_RAW` (default 5,000,000,001), `NODE_PATH`, `CONFIRM_BROADCAST`, `CONFIRM_NO_GO_OVERRIDE`,
`OBYTE_HUB_WS` (default `wss://obyte.org/bb`). Never store WIFs in files or shell history.

## Preflight checks, expected output, abort conditions

`./run.sh --dry-run` performs live hub reads and prints JSON:
- `old_definition_nonce_271875: true`, `old_has_minimum_term_365: true`, `old_max_term_absent: true`;
- `new_definition_nonce_381562: true`, `new_has_max_term_3650: true`;
- `old_base_bytes: 360313771288`, `old_frd_raw: 332106373065`, `new_base_bytes: 119000078991`;
- `pool_frd_raw: 16624573`, `pool_gbyte_bytes: 27503727`, `pool_gbyte_usd` ≈ `$0.1111`;
- `min_balance_instead_of_real_name_raw: 5000000000`; `verdict: NO-GO`, `warning: DO NOT BROADCAST`.

Abort conditions (wrapper/script): unknown mode; missing confirmation or override env; missing/invalid R/F
address/WIF; missing `obyte` lib; preflight definition/balance check false; `OBYTE_DEPOSIT_BYTES` < 9.86e9
(threshold ~9,854,142,228 bytes); missing referenced user/attestation or bounce from AA (script logs response and exits
non-zero); `cycle-f` out of range 1..1000; any AA bounce (e.g. referrer not eligible, already paid, etc.).

## Ordering / private mempool (non-EVM Obyte DAG)

**No private mempool exists on Obyte; there are no miners and no EVM builders/Flashbots/MEV Blocker/bloXroute.**
Transactions are DAG units signed by the author and propagated to hub/peers; they are public once posted and
trigger AAs deterministically. Mitigation: preflight at fresh MCI, keep R/F keys separate and local, submit
directly to a trusted hub over TLS, space triggers by waiting for AA response, and never use OTS broadcast.
Copycat risk: the bug is already public/exploited historically (2026-06-08 deposit `5G8BZM...` paid 47.405066935
FRD and withdrew 6400 GBYTE in 5 min); a copycat can run the same mint loop, but the DEX exit is already
capped at 0.0275 GBYTE — copycats only dilute an already dust exit. No sticky MEV/sandwich on Obyte.

## Cross-chain funding and repatriation (ETH treasury)

**ETH → Obyte (primary: Counterstake Bridge; live UI/audit data from counterstake.org web index 2026-12-24,
direct API returned 403/JS shell so current live quote is UNVERIFIED):**
1. Send ETH on Ethereum to Counterstake export contract `0x1057ce85F19b1338E1ea0f18ab733F2191683456`
   (fallback `0x74aF8A878317E0F6e72e302FbcDF5f3009186398`; live export balances 5.41811 / 3.00115 ETH in audit table).
   Assistant reward shown on live widget: **0.001 ETH** (~$1.54 at ETH $1538.24), 2 active assistants; docs
   describe 1% assistant reward; transfer ~20–30 min (10 min wait + 10–20 min claim), no protocol fee beyond assistant.
   Destination import AA `HMB57L2KHMXHJ5OO7ZPTBP4AA3NAATOK` (alternate `UUHRSJZOQK25ICZRLPN3I2TGSDZSUM2A`).
2. Swap ETH_2 → GBYTE on Oswap pool `AGGZ6CBX77BX2T353GEF765VBXF6ROWA` (swap_fee 0.3%; reserves 558.093 GBYTE /
   1.4539 ETH_2 derived; buying the 19.708 GBYTE needed for R+F costs ~0.05338 ETH ≈ $82.12 incl. 0.3% fee and
   ~$3.14 price impact vs $79.60 spot). Alternative USDC route: Counterstake USDC export `0x4ADD...` (3,997.26
   USDC live) → Obyte import AA `APK5BB...` → Oswap GBYTE/USDC_2 `WQA2...` (1,561.99 GBYTE / 6,446.43 USDC).
   Fallback CEX: Biconomy GBYTE/USDT 24h volume ~$1,012 (CoinGecko), withdrawal fee/min UNVERIFIED; Ethereum
   Uniswap V3 GBYTE/WBTC/USDT pools only ~$3.19/day volume (too thin); then bridge via Counterstake GBYTE export AA.
   Gas token: GBYTE is native Obyte gas; acquired in the same Oswap swap; trigger fees ~10,000 bytes each (~$0.00004).
3. All-in funding to get 19.708 GBYTE for both accounts: ~$82.12 swap + $1.54 assistant + $0.008 L1 gas ≈ **$83.67**;
   two-account spot value $79.60 => funding slippage/fee ~$4.07 plus $1.54 reward.

**Obyte → ETH (return):**
- Export GBYTE via Counterstake AA `H2SVLDNYWYI3ISCQYH5VSTOTQBJ7PZSU` (export balance 9,745.34 GBYTE) to Ethereum
  ERC-20 GBYTE `0x31F69dE127C8A0fF10819C0955490a4Ae46Fcc2a` (issued 9,669.33 GBYTE). Reward ~1% + Ethereum claim
  gas; 20–30 min; exact current min/reward UNVERIFIED. Then sell GBYTE on Uniswap V3 (thin ~$3/day) or swap back
  through Oswap GBYTE→ETH_2 and export ETH via Counterstake. Round-trip principal cost (0.6% Oswap fees + ~1%
  bridge back ≈ $1.29) plus outbound assistant $1.54 means even recovering principal loses ~$2.8; the $0.11
  exploit exit cannot cover bridge/withdrawal minimums. **Net repatriated exploit value: ≤ ~$0.10 on-Obyte,
  effectively $0 to ETH treasury (negative after fixed cross-chain costs).**

## Rollback / exit plan

- No transaction is needed for the recommended NO-GO path. If reproducing: if an AA bounces, no state changed
  for that trigger; confirm R/F `unlock_date` and balances via dry-run before continuing. If `deposit-f` succeeds
  and you stop, F principal is withdrawable immediately via overflow withdraw (minus ~10,000 bytes fee); R's
  principal remains locked with term=365 until `replace-r` is sent with enough FRD (~5.000000001 FRD) or the
  1-year date passes. Never send WIF/seed to untrusted scripts. Exit via Oswap/ Counterstake is irreversible;
  verify pool reserves and bridge quote at execution time (both likely uneconomic for $0.11).
