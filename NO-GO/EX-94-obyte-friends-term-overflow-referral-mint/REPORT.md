# EX-94 — Obyte Friends old-AA term-overflow + referral FRD mint — Obyte

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:23:04Z / MCI **12,293,812** (fresh dry-run recheck MCI 12,293,843)
**Dossier:** `extractables/executable_now/EX-94-obyte-friends-term-overflow-referral-mint.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The old Obyte Friends AA `FRDOT24PXLEY4BRGC7WPMSKXUWUFMUMG` (definition nonce **271875**) has `require($term >= 365)` with **no upper bound**, so `term=3650000` makes `timestamp_to_string(...,'date')` return extended-year **`+012020-05`**; the withdraw check compares date strings lexicographically (`"2026-..." >= "+0120..."` is true because `'2'(0x32) > '+'(0x2B)`), bypassing the 1-year lock. Every deposit also pays an uncapped referral reward in old FRD (1% of base bytes / `ceiling_price`) to an eligible referrer, and the AA is the FRD issuer so it can mint new FRD. Fresh dry-run confirms the overflow deposit is accepted (`+012020-05`, user base 9,999,990,000 bytes) while the fixed new AA `FRDOJX6...` (nonce **381562**) bounces the same term and a normal locked user's early withdraw bounces.
- **Decisive live blocker — no economically realizable exit.** The only Oswap old-FRD/GBYTE market `RYD36EAZWEZVNZ6T2KJI4HJJH6ABYYI5` holds **16,624,573 raw FRD (0.016624573 FRD)** and **27,503,727 bytes (0.027503727 GBYTE)** with **zero 24h volume**; gross realizable GBYTE cap is **$0.111087** at GBYTE $4.038976. Minting ~1.65 FRD to take 99% of the pool takes ~135 cycles (101 to unlock R + 34 extra), costing ~0.0027 GBYTE (~$0.0109) → best-case on-Obyte net **~$0.099** (still **<$5**). Nominal AA balances (360.313771288 GBYTE = $1,455.30; 332.106373065 FRD oracle mark = $2,224.33) are **not** stealable (per-account accounting; `replace` only own base) and old FRD has no observable OTC bid/CEX market; they cannot be counted as cash.
- Cross-chain ETH treasury funding/repatriation via Counterstake + Oswap costs ~$83.67 to acquire the 19.708 GBYTE two-account working capital (~$79.60 spot) and loses ~$2.8 on round-trip fees/bridge back, dwarfing the ~$0.10 exit; all-in expected net now = **$0** (realizable value capped at ~$0.11 gross, <$5).
- **NO-GO (`no_go`)**: realizable exit cap $0.111 gross, zero DEX volume, no other market/buyer, cross-chain fixed costs exceed exit; nominal value excluded. Complete guarded broadcast package included for auditability/reproduction.

## 1. Dossier re-derivation against live state

- **Live old AA state/definitions (hub `https://obyte.org/api`; raw collection `evidence/fresh_pin_collection.json`, `live_old_definition.json`, `live_old_balances.json`, `live_old_state_vars.json`):**
  - Old AA `FRDOT24PXLEY4BRGC7WPMSKXUWUFMUMG` definition nonce **271875**; deposit case contains `require($term >= 365, "minimum term is 365 days")` and **no max**; ghost/accept ordering has `$friendship[$index] = {first…}` before `require(!$friendship[$index].accept_ts)` (secondary ghost-repeat bug present).
  - Old AA balances: base **360,313,771,288 bytes = 360.313771288 GBYTE**; old FRD asset `URuZVWATxJhy1mmlCbgbXBrPBH6xzbhTUJ0bmpLTtcw=` **332,106,373,065 raw = 332.106373065 FRD**; `total_locked = 584,858,018,108 raw FRD`, `total_locked_bytes = 360,311,482,000 bytes`; `constants.asset` `URuZ...`; `constants.governance_aa` `TDPGEXEUNXQFV2SVTJEKGDTL4EDFS226`; `constants.launch_ts` 1,767,275,655; state variable `min_balance_instead_of_real_name = 5,000,000,000 raw (5 FRD)` (definition getter default 50e9 is overridden by live state var; dossier's 5e9 is correct).
  - New AA `FRDOJX6EL3STQRKZVJ4V6E6L4TKBHAEA` definition nonce **381562**; has `require($term >= 365 AND $term <= 3650...)`; base **119,000,078,991 bytes**.
  - On-chain precedent replayed: deposit trigger `5G8BZMeyWsNhcufr9wNTPHNkzEdApJjtx+rk+99Z0xQ=` at MCI **12,013,074** (2026-06-08), unlock_date **`+012019-10`**, event bytes 6,399,999,990,000 and **`ref_reward = 47,405,066,935 raw FRD` (47.405066935)** paid to `3Y24IXW57546PQAPQ2SXYEPEDNX4KC6Y`; withdraw trigger `pG2lmUetsXOLPWia1KiMZuAQUTGUJwIgyeqoN/59Lpc=` at MCI **12,013,079**, message `"Withdrawn"`, balances base 6,399,999,990,000, frd 0. Confirms exact historical path and immediate withdrawal 5 minutes later despite 1-year lock.
  - Current dry-runs at MCI 12,293,788/12,293,812 (`fresh_pin_collection.json`):
    - Old AA trigger from `VVF7WIGIHT52JRGKPPIF5WFOV22Z46DD` `data={deposit:"1",term:"3650000"}`, output 10,000,000,000 bytes → **not bounced**, `unlock_date: "+012020-05"`, event bytes_amount 9,999,990,000, updated user balance base 9,999,990,000 bytes (bank AA balance rises to 370,313,771,288). Referrer warning shown because VVF7's stored ref `3Y24...` has unlock_date 2027-08-02 < current `min_unlock_date` 2027-12-24; this is why a fresh eligible R is needed.
    - Fixed new AA same term from `3Y24...` → **bounced** `"minimum term is 365 days and maximum term is 3650 days"`.
    - Normal locked user `3QMXYRPPTUDLNYQ2LHZICEU5RZWZ6KKG` `{withdraw:"1"}` → **bounced** `"your balance unlocks on 2027-05-03"`.
- **Bug path:** (1) R (attested messaging account) deposits with normal `term=365` and ≥5 FRD-equivalent (at ceiling 1.970826: ≥9,854,132,228 received bytes → 9,854,142,228 output, ~9.854142 GBYTE); R unlock_date = now+365d ≥ `$min_unlock_date` so eligible referrer. (2) F (second attested account, first deposit, `ref=R`, `term=3650000`, ≥threshold) deposits; AA sets F.unlock_date `+0120xx-xx`, credits F base minus 10,000 bytes, and emits FRD referral payment to R: for base deposit `ref_reward = floor((bytes_amount)*0.01/ceiling_price)`. (3) F withdraws immediately: string compare `2026-… >= +0120…` passes; F recovers creditable base minus trigger fees. (4) Repeat F deposit/withdraw: each cycle mints `floor(received*0.01/ceiling_price)` FRD to R (at 9.854142 GBYTE deposit this is **50,000,000 raw = 0.05 FRD/cycle**; 101 cycles mint 5.05 FRD, enough for R to call `replace` with ≥5,000,000,001 raw FRD to release its own ~9.854 GBYTE base). (5) Old FRD minted to R can only be sold into the tiny Oswap old-FRD/GBYTE pool (or OTC, for which there is no observable bid); no protocol path converts FRD into another user's base or AA base.
- **Difference table (dossier vs live):**

| Item | Dossier claim (2026-12-23) | Live observation (MCI 12,293,812, 2026-12-24T20:23Z) | Difference / assessment |
|---|---:|---:|---|
| Old AA definition nonce / max term | 271875, no max | 271875, no max | confirmed; fixed new 381562 has max 3650 |
| Old AA base / old FRD | 360,313,771,288 bytes / 332,106,373,065 raw | identical | unchanged |
| total_locked / total_locked_bytes | 584,858,018,108 / 360,311,482,000 | identical | unchanged |
| min_balance threshold | 5e9 raw (5 FRD) | state var 5,000,000,000 raw (getter default 50e9 overridden) | confirmed |
| New AA base | 119,000,078,991 bytes | 119,000,078,991 bytes | unchanged |
| GBYTE_USD / FRD_USD oracle | $4.191295 / $6.950216 | $4.038976 / $6.697632 | prices -3.6%/-3.6% |
| Old AA base nominal USD | $1,510.18 | $1,455.30 | price change; nominal only, not extractable |
| Old FRD oracle nominal USD | $2,308.21 | $2,224.33 | price change; nominal only, not extractable |
| FRD/GBYTE pool reserves | 16,624,573 raw FRD / 27,503,727 bytes | identical | unchanged; 24h volume 0 |
| Pool gross GBYTE cap USD | ~$0.1153 | **$0.111087** | price change; still <$5 |
| R unlock FRD | ~5.07 FRD | 5,000,000,001 raw (5.000000001 FRD) via 101 cycles | confirmed arithmetic |
| Cycle fee | ~$0.000084 | 20,000 bytes/cycle = $0.0000808 (plus ~1k commissions) | confirmed |
| DEX exit cap | ~$0.115 | $0.111 | dossier already honest; still caps GO at NO-GO |
| Definition nonce/hash | old hash listed | nonce/content re-verified; raw definition saved | same deployed code family |

- **Still live/reachable?** Yes: old AA immutable definition unchanged; balances and pool reserves unchanged; dry-run accepted overflow; no pause/allowlist; permissionless accounts with messaging attestation can execute. **But** economic extraction is bounded to ~$0.11 gross (Section 6).

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Obyte (primary: Counterstake Bridge + Oswap; live UI/audit figures from counterstake.org/search-index snapshot 2026-12-24; direct counterstake API returned HTTP 403/JS shell, so current live quote is UNVERIFIED):**
  - Counterstake export contracts on Ethereum: `0x1057ce85F19b1338E1ea0f18ab733F2191683456` (live audit balance 5.41811 ETH) and alternate `0x74aF8A878317E0F6e72e302FbcDF5f3009186398` (3.00115 ETH); Obyte import AAs `HMB57L2KHMXHJ5OO7ZPTBP4AA3NAATOK` / `UUHRSJZOQK25ICZRLPN3I2TGSDZSUM2A`. Live widget: **assistant reward 0.001 ETH** (~$1.538 at ETH $1538.24), 2 active assistants; docs describe 1% assistant reward; transfer ~**20–30 min** (10 min wait + 10–20 min claim); no protocol fee beyond assistant. Failure modes: Ethereum gas spike, assistant inactivity (default 3-day challenge otherwise), bridge/challenge risk.
  - Oswap ETH_2→GBYTE pool `AGGZ6CBX77BX2T353GEF765VBXF6ROWA`: swap_fee 0.3%; live reserves 558,092,697,171 bytes (558.093 GBYTE) and 145,390,177 raw ETH_2 (derived 1.4539 ETH at 8 dp; 0.002605 ETH/GBYTE ≈ $4.008). To buy the **19.708284456 GBYTE** needed for R+F minimum deposits: ~0.05338 ETH = **$82.12** incl. 0.3% fee and ~$3.14 price impact (spot value $79.60). Plus assistant reward $1.54 + L1 gas ~$0.008 = **$83.67 all-in funding**.
  - Alternative USDC route: Counterstake USDC Ethereum export `0x4ADD6AB943e7908Bb51e7878755D0CA322C898d6` (3,997.26 USDC live audit table) → Obyte import AA `APK5BB3FHLOPEU45D6ACELSH4UI2MEHL` → Oswap GBYTE/USDC_2 pool `WQA2UDP5R5FTHBNA5QMKW63QKSEMJM3G` (1,561.99 GBYTE / 64,464,344 raw USDC_2; 0.3% fee). 1% assistant + 0.3% pool fee + price impact still ~$4+ fixed/slippage on ~$80.
  - Fallback CEX: Biconomy GBYTE/USDT 24h volume ~$1,012 (CoinGecko); withdrawal fee/min UNVERIFIED. Uniswap V3 Ethereum GBYTE pools (GBYTE 0x31F69dE127C8A0fF10819C0955490a4Ae46Fcc2a vs USDT/WBTC) have only ~$3.19 daily volume (too thin). Bridge GBYTE back via Counterstake export AA `H2SVLDNYWYI3ISCQYH5VSTOTQBJ7PZSU`.
  - Gas token: **GBYTE is the native Obyte gas token**; acquired in the Oswap swap itself. Obyte trigger fees ~10,000 bytes (~$0.00004) per trigger; 135 cycles cost ~0.0027 GBYTE (~$0.011).
- **Obyte → ETH (repatriation):**
  - Export GBYTE via Counterstake AA `H2SVLDNYWYI3ISCQYH5VSTOTQBJ7PZSU` (audit export balance 9,745.34 GBYTE) to Ethereum ERC-20 GBYTE `0x31F69dE127C8A0fF10819C0955490a4Ae46Fcc2a` (issued 9,669.33 GBYTE; audit shows 76.01 GBYTE excess on export side). Assistant reward ~1% + Ethereum claim gas; time ~20–30 min; exact current minimum/reward UNVERIFIED. Then sell on Ethereum DEX (thin) or convert via Oswap GBYTE→ETH_2 and Counterstake ETH export back to Ethereum.
  - **Net repatriated value:** The exploit mints old FRD whose only exit is the Obyte Oswap pool (0.027503727 GBYTE ≈ $0.111 gross, ~$0.099 net after cycle fees); converting that ~0.027 GBYTE back to ETH via Oswap + Counterstake costs fixed bridge/assistant/claim fees far above $0.10. Principal round-trip (buy 19.708 GBYTE, later sell it back + bridge GBYTE out) loses ~$1.29 in Oswap fees/bridge-back 1% plus $1.54 outbound assistant reward ~**$2.8**, while the exploit adds at most ~$0.10 → **expected net from ETH treasury is negative**; even ignoring all funding/bridge costs, on-Obyte net ~$0.10 < $5 GO floor.

## 3. Private mempool / front-running

- **Non-EVM Obyte DAG has no private mempool, no miners, no builders, no Flashbots/MEV Blocker/bloXroute/Merkle/Titan equivalent.** Units are authored, signed, and propagated to Obyte hubs/peers; once posted they are public and AA triggers execute deterministically. There is no sequencer/validator ordering auction or sandwiching.
- **Mitigation:** run read-only preflight/plan at fresh MCI; use a trusted hub over TLS; keep R/F WIFs local and separate; space triggers by waiting for AA response; never broadcast WIFs or pre-sign units in public channels. Since the exact exploit is already public and executed on-chain (2026-06-08), any copycat can run the same loop; copycats only dilute an already-dust Oswap exit (~$0.11), not create meaningful MEV.
- **Copycat/front-run analysis:** no victim to front-run; no transaction ordering profit beyond the same mint (cost ~$0.00007/cycle, capped by one $0.11 pool). Worst-case loss in attempted execution is trigger fees (~$0.01–0.02 for 135 cycles) plus locked R base if not unlocked (recoverable only via replace 5 FRD or after 365 days). No bridge/MEV inside Obyte.

## 4. Flashloan feasibility (all hypotheses tested)

1. **Atomic flashloan of required asset (GBYTE):** **no lending/flashloan venue on Obyte.** DefiLlama live Obyte protocols (`evidence/live_llama_obyte_protocols.json`): Counterstake (bridge), Ostable (algo-stables), Oswap AMM (DEX), Prophet (prediction market), Obyte Friends (SoFi), Kivach (payments), Pythagorean (DEX), OSWAP Token, City — no Aave/Balancer/Euler/Morpho/lending market. Obyte is a DAG AA system with no EVM flashloan/callback primitive or lender; a GBYTE flashloan cannot be constructed. No provider address/interface/asset liquidity exists to read.
2. **Acquisition-only flashloan:** not applicable/not available for the same reason (no lender to borrow GBYTE or FRD; no way to acquire the 19.708 GBYTE needed for R+F atomically). Even if a lender existed, the exploit requires two separately attested accounts (R must exist before F's first deposit), `replace` later, and 101+ sequential triggers — not atomic; repayment from exit proceeds would be ≤$0.111 against ≥$79.60 borrowed, impossible.
3. **LP/receipt/PT token flashloan:** not applicable. Old AA's user balances are internal AA state, not transferable receipt/PT tokens (no such token exists). Old FRD token is issuer-minted and not in any lending pool; Oswap old-FRD/GBYTE LP market exists (`RYD36...`) but no borrow/flash mechanism on Obyte; LP token is not a claim on AA base. No borrowable asset exists.
4. **Flashloan + collateralized loop:** no lending/collateral/leverage venue on Obyte (DefiLlama list above); no collateralized loop can be built. The "loop" is just repeated ordinary deposits/withdrawals from F (self-funded), not a flashloan loop.
5. **Cross-chain / non-atomic substitute:** required if attempting at all: cross-chain ETH→Obyte via Counterstake (~20–30 min, assistant 0.001 ETH/1%) and Obyte Oswap swap to GBYTE, then create/attest R/F, 101+ cycles, replace, swap FRD; fully non-atomic and multi-trigger. Best non-atomic funding = self-funded 19.708 GBYTE (~$83.67 all-in) — under $500 budget but exit value ≤$0.111.
6. **Final determination:** **impossible** (no flashloan venue on Obyte; atomic repayment impossible due multi-account/multi-trigger attestation + tiny exit) and **unnecessary** only in the sense that no loan would help; capital required is real (~$83.67 all-in, 19.708 GBYTE spot $79.60). `flashloan_feasible=false`, provider none, fee $0.

## 5. Minimum capital and loopability

- **All-in minimum capital:** two accounts R+F each must meet `min_balance_instead_of_real_name=5 FRD-equivalent` (unless KYC real-name attestation available, not verified). At live ceiling 1.970826, minimum base deposit output = **9,854,142,228 bytes** (~9.854142 GBYTE) per account; 2 accounts = **19.708284456 GBYTE ≈ $79.60 spot**. Funding from ETH treasury via Counterstake/Oswap costs ~**$83.67** all-in (swap cost $82.12 incl. 0.3% fee + price impact, $1.54 assistant reward, $0.008 L1 gas), plus ~0.0027 GBYTE (~$0.011) cycle fees → ~$83.68. Fits $500 budget by ~$416, but generates ≤$0.11 realizable value; R's base can be recovered after 101 cycles via replace, then sold back (round-trip loss ~$2.8) so expected net from ETH treasury is **negative**.
- **Loopability:** nominal FRD mint is unbounded (repeat F deposit/withdraw), but **economically not loopable**: each cycle at 9.854 GBYTE mints 0.05 FRD (50,000,000 raw) and costs ~20,000 bytes (~$0.000081); 101 cycles unlock R (5.000000001 FRD), 34 more cycles mint ~1.65 FRD to drain 99% of the only pool (`RYD36EA...`). After pool drained, all further FRD has **$0 observable exit** (no bids, 0 volume, no CEX); stop condition is pool GBYTE reserve exhausted. `loopable=false`, `loops=0` for economic extraction (one capped drain of ~$0.11 gross). R's base is locked 365 days if attacker does not complete replace; with cycles maturity is effectively 0 days (no external time gate).

## 6. Maximum profit and siblings

- **Maximum realizable value:** Oswap old FRD/GBYTE pool has 27,503,727 bytes = 0.027503727 GBYTE × $4.038976 = **$0.111087 gross hard cap** (taking 100% impossible; 99% output gives ~0.0272287 GBYTE = **$0.109976**; minus 135 cycles × 20,000 bytes = 0.0027 GBYTE = $0.01091 → **~$0.0991** net on Obyte). Nominal values ($1,455.30 GBYTE; $2,224.33 FRD at oracle) are excluded because: base is per-account and only withdrawable by trigger.address; `replace` pays own locked base only; old FRD has no observable bid/CEX/DEX volume beyond $0.11 pool; issuer-minted FRD is not redeemable for AA base.
- **Sibling table:**

| Target / sibling | Chain | Address | TVL / liquidity | Extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| Old Obyte Friends AA (target) | Obyte | `FRDOT24PXLEY4BRGC7WPMSKXUWUFMUMG` | 360.313771288 GBYTE + 332.106373065 FRD nominal; exit pool $0.111 | $0.099 on-Obyte net; $0.111 gross cap | VULNERABLE/live, NO-GO on exit | fresh collection / dry-run |
| New Obyte Friends AA | Obyte | `FRDOJX6EL3STQRKZVJ4V6E6L4TKBHAEA` | 119.000078991 GBYTE | $0 | FIXED term cap 3650 (same overflow term bounces) | live dry-run |
| Oswap old FRD/GBYTE market | Obyte | `RYD36EAZWEZVNZ6T2KJI4HJJH6ABYYI5` | 0.016624573 FRD / 0.027503727 GBYTE; 24h vol 0 | $0.111 gross exit cap | only exit; zero volume | oswap markets/pool reads |
| Oswap FRD_NEW/GBYTE market | Obyte | `A6JV2S4I3X3INF5P73BHOXGIZQWC5GLZ` | FRD_NEW/Gby pool; 24h vol 0 | $0 | unrelated new asset | oswap markets read |
| Other Obyte protocols | Obyte | Counterstake/Ostable/Oswap/Prophet/Kivach/Pythagorean/City | no lending/flashloan; Oswap other pools | $0 | no same-bug sibling | DefiLlama Obyte protocols |
| Real-name attestation bypass | Obyte | attestor `JFKWGRMXP3KHUAFMF4SJZVDXFL6ACC6P` | N/A | reduces capital only, not exit | KYC/attestation availability UNVERIFIED | definition read |
| Other EX dossiers / prior reports | — | — | — | — | no duplicate/overlap: `pocs/INDEX.csv` only EX-94 for Obyte; grep of reports/ prior campaigns finds no other Obyte Friends/Obyte target | repo checks |

- **Cap:** one Oswap pool ($0.111 gross) caps everything; no second old-FRD market on Oswap (`live_oswap_markets.json` only RYD36... for old FRD; A6JV... is FRD_NEW), no CEX listing found (CoinGecko GBYTE lists only GBYTE markets, not old FRD), no bridge/OTC bid. Loop cannot exceed pool reserve.

## 7. Timing, locks and maturity

- **Gate:** none external; term-overflow deposit and immediate withdraw can be triggered permissionlessly now. Requirement: two messaging-attested accounts (via Obyte attestors `JBW7HT5CRBSF7J7RD26AYLQG6GZDPFPS:5KM36CFPBD2QJLVD65PHZG34WEM4RPY2`; attestation via wallet Telegram/Discord, availability not tested live).
- **Locks:** F's deposit is withdrawable immediately due to overflow (`unlock_date +012020-05` vs current date `2026-...`). R normally locks 365 days (`unlock_date >= min_unlock_date`), but after 101 F cycles R has ≥5,000,000,001 raw FRD and can call `replace` to release its own base immediately (~9.854 GBYTE) — no external time gate, only trigger sequencing. If R is never replaced, base stays locked until 2027-12-24 (~365 days from pin). `maturity_days=0`, `maturity_date=""` for the exploit path (cycling removes lock internally).
- **Calendar:** T0 preflight + fund ~$83.67 via Counterstake/Oswap (20–30 min) → create/attest R and F (external attestation time; not verified, estimate minutes–hours) → R deposit, F deposit+withdraw, 99–135 cycles (101 unlock R + 34 pool; ~135–270 triggers; Obyte units confirm quickly, ~minutes–tens of minutes depending hub) → R replace → optional Oswap swap of ~1.65 FRD into ≤0.0275 GBYTE (seconds) → repatriation via Counterstake/CEX (20–30 min+). No profitable exit exists at the end; **do not execute**.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: old AA definition changed/fixed or governance sets variable to block path | L | H | Preflight checks definition nonce 271875, no max term, state vars, balances; abort if changed; old AA immutable observed unchanged from dossier | Old governance AA `TDP...` can set `variables` (e.g., threshold) if governance key acts; not currently blocking; residual state-change risk |
| Market/exit: Oswap pool depth $0.111, zero 24h volume, price moves or pool drained by copycat | H | H | Count only realizable $0.111 gross; do not count nominal $3.7k; preflight pool reserves; stop at pool cap | Even best case ~$0.10 < $5; copycats/zero buyer means exit likely $0; NO-GO |
| Market/token: old FRD worthless/illiquid; OTC buyer for locked-base users unverified | H | H | Exclude OTC speculation; only on-chain pool counted; per-account base not stealable | No verified buyer; old FRD could become $0; nominal value excluded |
| Cross-chain/bridge: Counterstake assistant reward 0.001 ETH/1%, 20-30 min, live API 403/quote UNVERIFIED, contract/assistant risk | M | H | Budget ~$83.67 all-in; use only small test transfer; fallbacks USDC Counterstake, Biconomy CEX, Thin Uniswap; note round-trip loss ~$2.8 | Fixed/percentage costs exceed exploit value; bridge/CEX delay or deficit/challenge risk; funds could be delayed on bridge |
| Execution: messaging attestation for R/F unavailable/regional; hub/trigger timing; 135 cycles no confirmations | M | M | Verify `var['user_...']` exists and attestation before deposit; preflight/dry-run; space triggers; wait for AA response; no private key files | Attestation external dependency (Telegram/Discord link) may fail; trigger fees/time spent (~$0.01) if abandoned; F principal recoverable, R locked if replace fails |
| MEV/front-run: DAG units public; copycat replicates mint loop | M | L | No private mempool exists; trusted hub; copycat only dilutes $0.11 exit; atomicity not available for 135 triggers | Copycats could drain pool first; loss capped ~$0.01 fees; no meaningful upside anyway |
| Regulatory/legal: KYC/real-name attestation, jurisdiction, token/securities classification | M | M | Do not use KYC bypass; lawful jurisdiction; small size; no security sale | Regulatory treatment of old FRD/minting unclear; avoid |
| Counterparty/admin: Obyte attestors, governance AA, Oswap pool AA code | L | M | Verify live definitions/balances; no same-bug sibling; governance activity monitored in preflight | Attestor/governance could change rules/state; Oswap pool immutable known AA; residual liveness |
| Worst-case loss | M | H | Max capital at risk = 19.708 GBYTE funding (~$83.67) + ~$0.01 cycles + bridge fees ~$2.8 = up to ~$86 if principal stuck/wasted; even successful exploit net negative ~-$2.7 and on-Obyte +$0.10; no leverage/flashloan | Worst case: ~$83.67 principal locked/stuck (R unreplaced 365 days), bridge/CEX loss, or exploit yields <$0.11; best case still below $5 GO threshold |

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/run.sh`, `broadcast/obyte_execute.cjs`, `broadcast/package.json` (declares `obyte@0.2.1`, no node_modules).
- **Exact commands (keys only from env; dry-run needs no key):**
  ```bash
  cd execution-campaign/reports/EX-94-obyte-friends-term-overflow-referral-mint/broadcast
  ./run.sh --dry-run          # read-only hub preflight/plan, prints NO-GO warning; no key/no tx
  # Only for audit reproduction; NO-GO gates required:
  npm install --prefix /tmp/ex94-tx obyte@0.2.1
  export CONFIRM_BROADCAST=YES CONFIRM_NO_GO_OVERRIDE=YES NODE_PATH=/tmp/ex94-tx/node_modules
  export OBYTE_ADDRESS_R="<attested R>" OBYTE_ADDRESS_F="<attested F>"
  export OBYTE_WIF_R="<env only>" OBYTE_WIF_F="<env only>"
  ./run.sh --broadcast deposit-r
  ./run.sh --broadcast deposit-f
  ./run.sh --broadcast withdraw-f
  ./run.sh --broadcast cycle-f 99
  ./run.sh --broadcast replace-r 5000000001
  ```
- **Preflight / expected output:** dry-run prints `checks_ok:true`, old nonce 271875, old max term absent, new nonce 381562 + max 3650 present, old base 360313771288, old FRD 332106373065, pool FRD 16624573 / GBYTE 27503727, min_balance 5000000000 raw, `verdict:"NO-GO"`, `warning:"DO NOT BROADCAST..."`; log saved `evidence/broadcast_dryrun.log`.
- **Abort:** wrapper requires confirmed gates/no-go override and env WIF/addresses; `obyte` missing aborts; preflight mismatch aborts; `OBYTE_DEPOSIT_BYTES` <9,860,000,000 aborts; any AA bounce logs and exits non-zero; broadcast waits for `get_aa_response_chain` and checks bounce.
- **Private-mempool route:** non-EVM, none exists; submit only to trusted hub; mitigation in §3.
- **Rollback/exit:** if F deposit succeeds but withdraw stops, F can withdraw principal later via overflow (minus fees); if R deposit lands without replace, R base remains locked until 2027-12-24 (365d) or replace with ≥5.000000001 FRD; no way to recover third-party funds. Exit Oswap swap is manual and uneconomic; no on-chain rollback of sent units.

## 10. Verdict and reasoning

- **NO-GO (`no_go`).** Decisive verified blocker: only realizable exit is one Oswap old-FRD/GBYTE pool with **0.027503727 GBYTE ($0.111087) gross** and **zero 24h volume**; realistic net after 135 cycles is **~$0.099 on Obyte** (gross cap $0.111) **< $5**, and cross-chain round-trip costs (~$2.8 on ~$83.67 working capital) make the ETH-treasury net negative. Nominal $1,455 GBYTE / $2,224 FRD balances are not extractable and old FRD has no observable OTC/CEX bid.
- **What would change verdict:** a verified, funded OTC buyer/order book or additional DEX market for old FRD with >$10 depth at a credible price, or a protocol change/permission enabling withdrawal of another account's base/AA FRD balance (none exists), or real redemption value for old FRD beyond the pool. Under current live state and rules, no path reaches ≥$5 net; category fixed `no_go`.
- **Caveats:** Counterstake live API 403 (route rewards/balances from search-index snapshot; live quote UNVERIFIED) does not change the on-chain exit cap; messaging/real-name attestation acquisition not tested live; new AA fixed; old FRD is issuer-minted and old AA claim shortfall confirms nominal value not backed.

## 11. Evidence index

- `evidence/fresh_pin_collection.json` — fresh MCI 12,293,812 bundle: old/new definitions, balances, state vars, pool balances, dry-runs (overflow deposit, fixed new AA bounce, normal user withdraw bounce), on-chain precedent response units, Oswap rates/markets. Also individual `live_*.json` raw hub/Oswap/CoinGecko/DefiLlama files.
- `evidence/calculations.json`, `evidence/calculations.md` — exact threshold/reward/cycle/exit/funding arithmetic and net calculations.
- `evidence/live_llama_obyte_protocols.json` — DefiLlama Obyte protocols (no lending/flashloan venue).
- `evidence/live_cg_byteball.json` — CoinGecko GBYTE markets/prices (Biconomy volume ~$1k, Uniswap ~$3, PancakeSwap; no old FRD market).
- `evidence/broadcast_dryrun.log` — actual `./run.sh --dry-run` preflight/plan output (MCI 12,293,843 recheck, same state).
- **UNVERIFIED:** Counterstake direct live quote/assistant status (API 403/JS shell; used counterstake.org audit/search snapshot and docs; contract balances/rewards flagged), Biconomy GBYTE withdrawal fee/min, exact Oswap constant-product output (custom Oswap AMM leverage/taxes can only reduce output vs constant-product 0.3% estimate; $0.111 pool-reserve cap is hard), messaging attestation availability/time, real-name attestation/KYC alternative, new AA `rewards_aa` liveness (not needed for verdict; new AA fixed term check verified). None of these UNVERIFIED items can push realizable exit above $0.111 or above $5; all decidable on-chain reads are saved.
