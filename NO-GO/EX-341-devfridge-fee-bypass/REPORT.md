# EX-341 — DevFridge — Solana

**Verdict:** **NO-GO** · **Category:** `no_go`
**Confidence:** HIGH (NO-GO blockers directly verified live; mechanism route model noted MEDIUM)
**State checked at:** Solana mainnet slot **487,665,072** (epoch 1128; block time 1798605795 = 2026-12-30 04:43:15 UTC)
**Dossier:** `extractables/executable_now/EX-341-devfridge-fee-bypass.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **Deployed code is live and unchanged.** Program `9RY54dNPYTzDyh3TfFqDdt2b2KMM56KW1tw9erRTGQo6`
  (BPFLoaderUpgradeable), ProgramData `EaQ6fQFEabtVYMYvbnToKVpUxaZHbQvaTDyewLKALPzo`, last
  deploy slot 465,269,564, upgrade authority `7rXYtcws1sHW5Hhgx79AeMQYGfTtREzyvWq63FVpSyUY`.
  Fresh ProgramData ELF is 381,504 bytes, raw SHA-256 `a07cf0c3...a80fdd36e`, trimmed SHA-256
  `c061dcad27c23f341c4c784d37c2e41f7533e0f2edf1d8ddbed7f1994b0e4e5a`, byte-identical to the
  dossier's verified commit and to the harness `fridge_deployed.elf`.
- **The code path is real (own-lock fee bypass) but there is no extractable external profit.**
  The exact-ELF LiteSVM test passes: locking 1,000,000,000 raw of a non-PASTA Token-2022 mint
  and claiming via an attacker-owned Jupiter route returns 1,000,000,000 raw total (980,000,000
  remainder + 20,000,000 fee routed to the attacker's own LP) while burning 1,000,000 raw
  (1 PASTA). But the actor is the depositor: they recover **their own principal**, not a
  victim's or protocol treasury's funds. Gross external extraction = **$0**.
- **Decisive live blocker:** **PASTA is not tradable** — Jupiter v6 both directions returns
  HTTP 400 `TOKEN_NOT_TRADABLE` (`"The token 39kMeX...pump is not tradable"`); DexScreener
  returns **0 pairs**. The required 1 PASTA burn cannot be acquired/valued, and no attacker
  PASTA pool can be seeded; realizable value is **$0**. Existing non-PASTA locks belong to
  other depositors and cannot be claimed (signer + `lock.depositor` binding; exact-ELF
  negative control and 1,000-tx fuzz show 0 victim vault loss, 0 attacker gain).
- **Economics:** expected net now **$0**, max **$0**, min viable capital **$0**; a forced
  attempt costs ≥1 PASTA (unpurchasable) + AMM pool setup/rent (~0.02-0.1 SOL) + AMM fee + tx
  fees and returns only the actor's own principal; never profitable, no loop. **NO-GO
  (`no_go`)**; the dossier's "recover essentially 100% instead of 98%" is a fee-avoidance on
  own funds, not positive extractable value, and its "positive net for locks whose 2% fee
  exceeds ~1 PASTA + pool setup" overstates profit.

## 1. Dossier re-derivation against live state

- **Protocol / chain / program:** DevFridge token-locker on Solana mainnet-beta, deployed at
  `9RY54dNPYTzDyh3TfFqDdt2b2KMM56KW1tw9erRTGQo6` (verified OtterSec build commit
  `7f5bc49b6fbcd9ef66f8444facb7f80e1385b6ae` per dossier). Fresh `getAccountInfo` at slot
  487,665,072: program account len 36, executable, owner BPFLoaderUpgradeable; ProgramData
  len 381,549 = 45-byte header + 381,504-byte ELF; upgrade slot 465,269,564; upgrade
  authority present (`7rXY...`).
- **Exact bug path (deployed ELF verified by LiteSVM):** `claim` computes
  `fee = floor(vault_amount * 200 / 10_000)` (2%). For PASTA locks it burns the fee from the
  vault directly. For non-PASTA Token-2022 mints it transfers the fee to the burn PDA fee ATA,
  then invokes Jupiter v6 with caller-supplied `swap_data` + `remaining_accounts`;
  `validate_jupiter_route` pins only the header accounts (source = burn fee ATA, destination
  = burn PASTA ATA, PASTA mint, event authority, Jupiter program; writable burn-controlled
  accounts only source/destination) and `min_pasta_out >= 1_000_000` atoms (1 PASTA). With an
  attacker-owned pool as the route, the fee tokens go to the attacker's pool ATA while the
  burn ATA receives 1 PASTA from the attacker's reserve, which is then burned. No oracle or
  fair-value check exists. The deployed program's `claim` accounts also bind the `depositor`
  signer and lock's depositor; an outsider cannot pass a victim lock (tested).
- **Fresh state reads** (`evidence/solana_fresh_state_raw.json`, `solana_fresh_vaults.json`):
  - Slot pin 487,665,072; epoch 1128; 122 Lock accounts (size 105, discriminator `[8,255,36,
    202,210,22,57,137]`) across 23 mints; 122 vaults, **0 missing, 0 amount mismatches**;
    22 active / 100 expired; PASTA locked **139,794,053.719146 PASTA** (139,794,053,719,146
    raw = 14.53% of supply); all vaults total 244,297,329.229870 raw across 23 mints.
  - PASTA mint `39kMeX4HVRW9qbbiHSPbRQ9xeXUF18GrNP6gL61Ppump`: Token-2022, 6 decimals,
    supply 961,904,773.066651, mint authority revoked, freeze authority revoked, len 414
    (MetadataPointer/Metadata extensions only). Burn PDA `6PQhf...mT9m` = 8,155,600 lamports;
    burn PASTA ATA `B695...9cF` = 0; boost vault `AXom...GCfE` = 6,890,880 lamports.
  - **PASTA tradability / exit:** DexScreener `/latest/dex/tokens/<mint>` returns `pairs: []`
    (0 pairs); Jupiter lite quote PASTA→SOL and SOL→PASTA both HTTP 400 `TOKEN_NOT_TRADABLE`.
    No observable exit: **realizable PASTA value = $0**, no acquisition route for the 1 PASTA
    burn. SOL price = $59.042348 (Jupiter 1 SOL → 59.042348 USDC).
- **PoC re-run against exact current ELF** (`evidence/devfridge_litesvm_tests_fresh.log`,
  harness copied to `/tmp`, `fridge_deployed.elf` hash equals fresh on-chain ELF):
  - `test_fee_bypass_via_attacker_controlled_route` PASS:
    `FEE_BYPASS_OK locked=1000000000 honest_fee=20000000 remainder_to_depositor=980000000
    pool_fee_captured=20000000 total_attacker_recovered=1000000000 pasta_burned=1000000`.
  - Controls PASS: `test_attacker_cannot_claim_victim_lock`; `test_roundtrip_pasta_lock_and_claim`
    (98% + 2% burn); `test_fee_rounding_and_overflow_lockup` (dust <50 raw fee 0; >u64::MAX/200
    reverts); `test_known_positive_mock_vuln_control`; `test_fuzz_unauthorized_access_no_gain`
    (1,000 randomized txs: 996 rejected, 0 victim vault drops, 0 attacker lamport/token gain).
  - **Mainnet read-only simulateTransaction** on real expired PASTA lock
    `12XZMcdqxuAhki5tixqw83LJPT7ufceMMm1SnNMfUb95` (depositor
    `DmkJWVRmwNJqjrJRxyPsfcCdVDGCswr1EZpBYmtPwPJn`, lock_id 2, vault 250,000,000,000 raw) at
    fresh slot: `err: null`, `unitsConsumed: 38825`, logs show `Claim` → `TransferChecked` →
    `Burn` → `CloseAccount` success (the honest PASTA path burns 2% from the vault). Fresh
    claim path works, confirming deployed code behavior.
- **Model limitation (unchanged):** the mainnet Jupiter v6 route with an attacker-created real
  DEX pool was not built; the PoC puts a mock Jupiter ELF at `JUP6...` modeling the two pool
  transfers. Even if a real pool route works, it only routes the actor's own 2% fee to the
  actor's LP; there is no external value.

### Difference table (dossier vs fresh live state)

| Item | Dossier at slot 487,039,375 (2026-12-28 15:04 UTC) | Fresh at slot 487,665,072 (2026-12-30 04:43 UTC) | Difference |
|---|---|---|---|
| Program ELF trimmed SHA-256 | `c061dcad...b0e4e5a` (381,504 B) | **identical** (`a07cf0c3...` raw, `c061dcad...` trimmed) | unchanged; matches harness byte-for-byte |
| ProgramData last upgrade | slot 465,269,564, authority `7rXY...` | **identical** | unchanged |
| Lock accounts / mints / vaults | 122 / 23 / 122 | **122 / 23 / 122** | identical; 0 new/missing |
| Active / expired locks | 22 / 100 | **22 / 100** | identical |
| Lock/vault mismatches | 0 | **0** | identical |
| PASTA locked | 139,794,053.719146 PASTA | **139,794,053.719146 PASTA** | identical |
| PASTA supply | 961,904,773.066651 | **961,904,773.066651** | identical |
| Burn PDA / boost vault lamports | 8,155,600 / 6,890,880 | **8,155,600 / 6,890,880** | identical |
| PASTA pair / tradability | "no DexScreener pairs; illiquid; near-zero/not priced" | **0 pairs; Jupiter HTTP 400 TOKEN_NOT_TRADABLE both directions** | confirms non-tradability, no exit |
| Dossier claim "positive net for locks whose 2% fee exceeds ~1 PASTA + pool setup" | treated as extractable fee revenue | **wrong as attacker profit: actor gets own principal back; gross external gain $0, costs > 0** | corrected to $0 extraction |
| Dossier "attacker recovers 100% of locked token" | 100% of locked own tokens vs 98% honest | **true as own-principal recovery; not profit** | semantic/economics correction |

## 2. Cross-chain funding and repatriation (ETH treasury)

Live LiFi quotes 2026-12-30 (`evidence/lifi_quotes_raw.json`, `calculations.json`; ETH ≈
$1,541, SOL ≈ $59.34 on LiFi):

| Route | Protocol/contract | Asset | Quote / fee / time | Failure modes / fallback |
|---|---|---|---|---|
| ETH → Solana | LiFi diamond (`li.quest` quote, tool `relaydepository`) | ETH→SOL | **0.002 ETH ($3.0832) → 0.051582579 SOL ($3.0611)**; fees $0.0077+$0.0001+$0.0235 + L1 gas $0.0147, ~1 s; 0.005 ETH ($7.7081) → 0.129464978 SOL ($7.6830) | relayer counterparty, quote/slippage, Solana congestion; fallback Relay/Wormhole Portal/deBridge/CEX; SOL is native gas (no separate gas swap) |
| Solana → ETH | LiFi (`relaydepository`) | SOL→ETH | **0.01 SOL ($0.5934) → 0.000365574879 ETH ($0.5636)**; fees $0.0015+$0.0043+$0.0205 + L2 gas $0.0013, ~4 s | fixed fees dominate small amounts (min/route); fallback Wormhole Portal wSOL→ETH, deBridge, CEX (KYC); accumulate ≥~0.01 SOL |
| Gas token | same ETH→SOL route delivers native SOL | SOL | 0.002 ETH → 0.05158 SOL; enough for tx fees/rents if any | route outage; fallback Relay/Wormhole/CEX |

- **Net repatriated value:** there is **no profit to repatriate**; expected net USD = $0.
  The bridges work and are cheap at ~$0.002-0.005 (SOL dust), but cannot create value from a
  zero-extraction path. A forced attempt would spend bridge/swap fees and lose them. Minimum
  capital for any attempted path is dominated by the unacquirable PASTA burn and pool setup;
  no viable capital allocation exists (fits/does not matter vs $500).

## 3. Private mempool / front-running (non-EVM)

- **No general private mempool on Solana.** Transactions propagate TPU/gossip to the scheduled
  leader; there is no Ethereum-style Flashbots public mempool and no guaranteed privacy.
- **Mitigation:** keep any lock→claim path in one atomic transaction; submit via own/staked
  RPC or direct TPU/Jito bundle if desired (endpoint/tip account not hardcoded/verified here);
  set priority fee/ComputeBudget; do not split lock and claim; monitor target. For this
  finding there is no copycat value to steal: the actor only recovers their own principal and
  burns ≥1 PASTA (which is not tradable). Existing lock holders are protected by signer +
  depositor binding. Worst-case if a forced tx fails is the base fee (~5,000 lamports =
  $0.0003) plus any temporary rent (lock/vault rent is returned when closed on claim).
- **Copycat analysis:** if a copycat observes a claim on a victim lock, it cannot pass as the
  depositor (signature required; `lock.depositor` binding; exact-ELF fuzz shows 0 gain); if it
  observes an attacker's own lock, the attacker's principal returns to the attacker's ATA and
  the 2% fee goes to the depositor's selected route; a front-runner cannot redirect the
  depositor signer/ATA without forging the depositor. No MEV extraction.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (own non-PASTA tokens / SOL / PASTA):**
   **not applicable / cannot create profit.** There is no external receivable to repay a
   loan: locking and claiming returns own principal (98% + 2% routed to own LP), minus ≥1 PASTA
   burned + pool/tx fees. Borrowing tokens to lock still leaves the borrower owing the loan;
   the program does not create yield. PASTA itself is not tradable (Jupiter
   `TOKEN_NOT_TRADABLE`, DexScreener 0 pairs) and no Solana lender offers a PASTA flashloan;
   standard SOL/USDC flashloans have fees/overhead and cannot be repaid from a zero-gain path.
2. **Acquisition-only flashloan:** impossible/pointless — the required 1 PASTA cannot be
   acquired through any DEX/aggregator (no pairs, TOKEN_NOT_TRADABLE); borrowing SOL to try
   to buy PASTA fails at Jupiter route check. Even if PASTA were borrowed from a hypothetical
   holder, burning it consumes it and there is no external profit to repay the lender.
3. **LP/receipt/PT token flashloan:** none — there is no PASTA LP/receipt token (0 pairs) and
   no receipt token for DevFridge locks; LP positions of other venues are not needed.
4. **Flashloan + collateralized loop:** no lending/collateral market for DevFridge Lock
   positions or PASTA on Solana; no loop.
5. **Cross-chain / non-atomic substitute:** own capital (SOL for tx/pool rent + own tokens +
   1 PASTA) is the only funding; still negative net. Cross-chain ETH→SOL via LiFi costs
   ~$0.045+ and cannot change the sign.
6. **Final determination:** **flashloan impossible (no external profit/lender/PASTA liquidity)
   and unnecessary (NO-GO; capital dust).** `verdict.json`: `flashloan_feasible=false`,
   `flashloan_provider=""`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum capital:** **$0 viable** (`min_capital_usd=0.0` in `verdict.json`): no
  capital placement yields positive net. A forced reproduction of the own-lock bypass requires
  the actor's own non-PASTA tokens (principal returned), **1 PASTA (unacquirable/unpriced)**,
  an attacker-created AMM pool and rent (~0.02-0.1 SOL ≈ $1.18-$5.90, plus AMM trading fee
  and tx fee ~5,000 lamports = $0.0003). Even if PASTA were free and pool setup $0, net = 0
  before costs; after costs < 0. Fits $500 only as dust, but there is no profit.
- **Loopability:** **not loopable** (`loopable=false`, `loops=0`). Each loop: create lock,
  wait unlock_at (can be now+1 s), claim with own-pool route; burns ≥1 PASTA and pays tx/AMM
  fees while principal is unchanged. Cumulative profit curve is flat at $0 then negative per
  loop; no decay/accrual stream; break-even never. Stop condition: do not execute. Dossier's
  "immediately repeatable" is true mechanically but not profitably.
- **Capital lock:** only user-chosen unlock_at (minimum now+1s); no protocol epoch/vesting
  lock beyond that. No time-accruing stream reaches $5 at any horizon — it never exceeds $0.

## 6. Maximum profit and siblings

- **Maximum extractable value:** **$0** at every size. The only positive-looking arithmetic is
  the 2% fee on the actor's own locked amount: for a lock of value V, bypass recovers 100% of
  V vs 98% honest; but the actor starts with V, so net change from the protocol is 0 minus
  ≥1 PASTA burned, pool setup/rent, AMM fee and tx fees (and V itself is at risk if the route
  fails). No victim/treasury funds are reachable: existing 122 locks have 100 expired/22
  active; non-PASTA active locks are depositor `GxPo...` treasury and others, not attacker; claim
  requires depositor signer and `lock.depositor` binding (exact-ELF test/fuzz).
- **Sibling table:**

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status / evidence |
|---|---|---|---:|---:|---|
| DevFridge program (all 122 locks, 23 mints) | Solana | `9RY54...TGQo6` | 139,794,053.72 PASTA + 104.5M other raw tokens; 0 PASTA DEX pairs | **$0** | fresh pin 487,665,072; exact ELF hash match; LiteSVM 8/8 pass |
| PASTA direct-fee lock path (73 PASTA locks) | Solana | same program | 139.79M PASTA locked | **$0** to outsider; only depositor can claim, fee burned | honest PASTA claim simulation burns 2%; no external profit |
| Existing non-PASTA locks (49 locks across 22 mints; 22 active) | Solana | same program | 104,503,275.51 raw across non-PASTA mints; 22 active incl. treasury GxPo... | **$0** outsider | claim requires depositor signer; test_attacker_cannot_claim_victim_lock + 1000-tx fuzz 0 victim loss |
| Other chains / other DevFridge deployments | — | none found in dossier/workspace/INDEX | — | $0 | `pocs/INDEX.csv` only EX-341; no prior EX report mentions DevFridge/9RY54...; no sibling deployment |

- **What caps total:** zero external value source (own principal only), PASTA non-tradability,
  victim-lock protection, costs. **Duplicate/overlap check:** `pocs/INDEX.csv` contains only
  EX-341 for DevFridge; no `extractables/` or `execution-campaign/reports/EX-*` overlaps.
  No duplicate or sibling GO.

## 7. Timing, locks and maturity

- **Gate:** no protocol gate for own lock except `create_lock` requires `unlock_at > now`
  and non-zero amount; claim after `unlock_at`, depositor signer. Can be now+1 s; no epoch,
  oracle, keeper, victim or allowlist. No time-accruing stream. The bypass requires a
  non-PASTA Token-2022 mint and a caller-selected Jupiter route; mainnet route/pool not
  constructed (UNVERIFIED real pool viability, but irrelevant to $0 external profit).
- **Locks >24h / maturity:** none (maturity 0 days). Any waiting only adds risk; no way to
  shorten beyond now+1 s; no secondary market for locks or PASTA.
- **Dated calendar:** T0 (now) → create own lock (unlock_at now+1 s) → claim with attacker
  route/pool → recover own principal minus 1 PASTA + costs. NOT RECOMMENDED; expected net $0
  / negative. No execution calendar to $5 because cumulative net never reaches $5.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: route validation, fee rounding, overflow lockup, wrong accounts | L | M | exact-ELF LiteSVM 8/8; preflight program hash; dust/overflow tests; simulateTransaction; abort on err | program upgrade authority `7rXY...` could change code; mock route limitation |
| External route model: real Jupiter v6 mainnet pool route not built/verified (LiteSVM mock at JUP6) | M | M | treat as UNVERIFIED; exact deployed fridge ELF verified; route only moves own fee; no GO economics | Real route could fail or cost more; no positive EV either way |
| Market/liquidity: PASTA has 0 DEX pairs, TOKEN_NOT_TRADABLE; cannot acquire/burn 1 PASTA; no exit | H | H | live Jupiter/DexScreener checks; do not attempt; treat realizable value $0 | PASTA could become tradable later but still own-principal-only |
| Execution: wrong cluster, RPC failure, expired blockhash, priority fee, tx size/CU, key handling | L | M | genesis/SOLANA_RPC_URL check; dry-run default; env-only keys never logged; simulate before any forced send | failed forced tx loses only fee (~$0.0003); key safety critical |
| MEV/front-running: copycat observes victim/own claim; leader ordering | L | L | no private mempool; single atomic tx; own/staked RPC/Jito optional; victim claim needs signer; no stealable external value | copycat cannot bypass depositor signature; own claim only returns own principal |
| Bridge: LiFi/Relay/Wormhole counterparty, quote/fixed fee, route outage | L | L (no profit) | small amounts; live quotes; fallbacks Wormhole Portal/deBridge/CEX | route fees make attempt worse; no capital committed |
| Regulatory/legal: Solana token rules, sanctions, PASTA/meme token, KYC fallback | L | L | on-chain protocol, tiny amounts, no CEX required; sanctions screening | jurisdiction restrictions; not a securities/product use case |
| Counterparty/admin: upgrade authority `7rXY...` (single key), PASTA mint frozen? (authorities revoked), pool/DEX admin | M | M | verify ELF hash/pin each run; mint/freeze revoked; abort if program hash changes; no funds locked in program long-term | upgrade can change program; pump.fun/PASTA ecosystem dead/illiquid |

- **Worst-case loss:** if forced to attempt: transaction fees ~5,000 lamports ($0.0003) per
  attempt; if creating a lock and failing later, rent is returned on claim (lock/vault closed)
  but an abandoned lock leaves rent at risk (approx 1.6M lamports = $0.096 per lock plus
  vault rent); AMM pool setup/rent (~0.02-0.1 SOL = $1.18-$5.90) and 1 PASTA (unpriced, $0
  realizable) are sunk; plus ETH↔Solana bridge fees ~$0.04-$0.08 if cross-chain. No victim
  principal is at risk (no victim extraction possible).

## 9. Execution package

- Files: `broadcast/README.md` (exact commands, addresses, abort list, private-mempool
  mitigation), `broadcast/run.sh` (dry-run default), `broadcast/submit.sh` (double-guarded
  NO-GO broadcast wrapper), `broadcast/devfridge_guard.py` (Solana chain-native preflight +
  `claim` tx builder reading keys only from env; supports `--dry-run` and `--broadcast` with
  `CONFIRM_BROADCAST=YES` + `ALLOW_UNPROFITABLE_BROADCAST=YES`; prints unsigned/preflight
  JSON and simulates via `simulateTransaction`).
- Exact commands: `cd broadcast; ./run.sh` (dry-run preflight; no key needed); or
  `SOLANA_USER_PUBKEY=... python3 devfridge_guard.py --dry-run --depositor ... --mint ... --lock-id ...`
  for read-only claim simulation; broadcast only with `SOLANA_KEYPAIR_PATH`/`SOLANA_PRIVATE_KEY`
  exported (never in files) and both confirmation env vars.
- Preflight: `getAccountInfo` ProgramData ELF hash `c061dcad...`; PASTA Jupiter/DexScreener
  checks; lock owner/depositor/unlock_at; simulation `err`; expected output dry-run includes
  `"verdict":"NO-GO"` and blockers. `submit.sh` refused without env guards
  (`evidence/submit_refuse.log`). Evidence paths: `evidence/devfridge_litesvm_tests_fresh.log`,
  `evidence/pasta_claim_sim.log`, `evidence/run_dry.log`, `evidence/solana_fresh_*`,
  `evidence/liquidity_quotes_raw.json`, `evidence/lifi_quotes_raw.json`,
  `evidence/calculations.json`.
- Rollback/exit plan: no transaction should be broadcast; if someone forces a claim, funds go
  only to the depositor's ATA and burn ATAs; no rollback needed beyond not submitting. If a
  lock was created and not claimed, wait unlock_at and claim (rent returned); no market exit
  for PASTA.

## 10. Verdict and reasoning

**NO-GO (`no_go`, confidence HIGH for blockers).** Decisive verified facts: (1) the deployed
ELF is unchanged and the exact-ELF LiteSVM fee-bypass test passes, but the actor is the
depositor and recovers only their own principal (98% remainder + 2% fee to own LP) while
burning 1 PASTA and paying pool/tx costs — **gross external extraction is $0**; (2) **PASTA is
not tradable** (Jupiter HTTP 400 `TOKEN_NOT_TRADABLE`; DexScreener 0 pairs), so the required
1 PASTA burn is unacquirable and PASTA realizable value = $0, with no exit liquidity; (3)
existing non-PASTA locks are depositor-bound; exact-ELF negative control and 1,000-tx fuzz
show 0 victim vault loss / 0 attacker gain; (4) no loop/time-accrual can produce profit (each
loop burns PASTA and pays costs; cumulative max $0). The dossier's claim of "positive net for
locks whose 2% fee exceeds ~1 PASTA + pool setup" is wrong: the 2% fee is the actor's own
money, not protocol revenue they can steal; there is no third-party value transfer. **What
would change the verdict:** a live non-PASTA vault whose depositor is the attacker (not the
case), or a protocol bug allowing claiming victim locks (refuted by tests), or a PASTA market
with a price and some external subsidy that pays more than burn+setup (none; even a PASTA
market would only make the actor's own fee avoidance offset costs, not create profit). Residual
caveats: real Jupiter v6 pool route is modeled with a mock in LiteSVM (UNVERIFIED on mainnet;
does not affect NO-GO); program upgrade authority exists; no DEX exit for PASTA.

## 11. Evidence index

- `evidence/solana_fresh_state_raw.json` — fresh slot 487,665,072 / epoch 1128, program,
  ProgramData ELF hash, PASTA mint/anchor ATAs/boost vault, all 122 Lock accounts decoded.
- `evidence/solana_fresh_vaults.json` — vault balances for all 122 locks, 0 mismatches,
  22 active/100 expired, per-mint totals, PASTA locked 139,794,053.719146.
- `evidence/liquidity_quotes_raw.json` — DexScreener PASTA/SOL raw, Jupiter PASTA→SOL and
  SOL→PASTA HTTP 400 `TOKEN_NOT_TRADABLE`, SOL→USDC quote ($59.042348/SOL).
- `evidence/lifi_quotes_raw.json`, `bridge_summary.json`, `calculations.json` — live LiFi
  ETH↔Solana quotes, PASTA liquidity/exit = $0, economics ($0), flashloan proof, loopability.
- `evidence/devfridge_litesvm_tests_fresh.log` — re-run of all 8 LiteSVM tests against exact
  fresh ELF (fee bypass PASS, victim negative control, fuzz 1,000 runs).
- `evidence/pasta_claim_sim.log` — read-only mainnet `simulateTransaction` on real expired
  PASTA lock (err null, 38,825 CU, claim/transfer/burn/close logs).
- `evidence/run_dry.log`, `submit_refuse.log` — guarded broadcast dry-run outputs and refusal
  without confirmation.
- `UNVERIFIED`: a real mainnet attacker-created Jupiter v6 route/pool for a non-PASTA mint was
  not constructed (LiteSVM mock at JUP6); label as model limitation. Exact PASTA trading
  status was verified live non-tradable/0 pairs. No other blockers; fresh state, ELF hash,
  exact-ELF tests, victim negative controls, and all-in economics verified.
