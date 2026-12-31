# EX-309 — GODL Protocol — Solana

**Verdict:** GO · **Category:** maturity_gated
**Confidence:** MEDIUM · **State checked at:** 2026-12-30T01:51:58Z / Solana slot `487617557` (blockTime `1798595518`; live recheck slot `487636050` at `2026-12-30T02:58:34Z` showed further Bury/BuyGold distributions)
**Dossier:** `extractables/conditional/EX-309-godl-protocol-jit-unlocked-stake.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

GODL's deployed program `mineWsRs2…` (verified source commit `25a627e`, ELF sha256 `8e644342…`) accepts `DepositV2(lock_duration=0)` with 1x weight and has no minimum holding period (`withdraw_v2` checks only `created_at + lock_duration`). A new unlocked `StakeV2` immediately receives pro-rata share of every Bury/BuryTokens distribution (`Treasury.distribute_buyback`) and BuyGold staker-gold distribution (`GoldVault.distribute_swap`), and can claim/withdraw at any time. Fresh live state at slot **487,617,557**: `total_staked = 1,390,756.329 GODL`, `Treasury.balance = 0.193582148 SOL`, `SolMotherlode = 0.883305073 SOL`, `stake_outstanding = 0.074401 XAUT0`, program unpaused, config bury authority `BURYid…`. Re-deriving the live stream from **93 Bury transactions + 5 BuyGold transactions** in a 9.4–9.6 hour window shows **$639.34/day** paid by the operator to all stakers (233.5 Bury/day × 4.7474 GODL shared + 12.8 BuyGold/day × staker XAUT). The dossier only modeled one event/ordering and missed that an unlocked stake can simply be held continuously: **$300 USDC → 686.24149 GODL** (live Jupiter quote) gives 0.0493% share → **$12.55 net at 90-day maturity after all DEX/bridge/gas costs**, **minimum 90-day plan $100.61 all-in → $6.19 net**, **max within $500 budget $141.08 at $498/365d**. The trigger is operator-driven (not permissionless) and atomic flashloan is impossible because distributions require `bury_authority` signer; funds are not locked (lock_duration=0), but the reward stream requires **90 days**, hence **GO `maturity_gated`**, confidence **MEDIUM** due to operator continuity, GODL price and upgrade-authority externalities.

## 1. Dossier re-derivation against live state

- **Program identity:** Solana mainnet program `mineWsRs2Rmw2jPMkVbgAbDjV1E23yQ8TEodaX3iza4`; ProgramData `EpjVg7EaB3ehPnKqyzBdspPL4CVBEpAAHLmSAf4U9bFT`; ProgramData meta slot **483,411,089** (unchanged); upgrade authority `3sPEBsgaoPFNFMUEGxqMFtvvvAYhCSbFDNiW6jSNqfYR` (active). Fresh account read: programdata raw length 730,893; ELF slice `[45:]` length 730,848, sha256 **`8e6443424189c528b4dd544e682fa724ce83d75e8a30d6a00d9861d0d167eba5`** exactly matches dossier `godl_program_meta.json` ELF hash. `https://verify.osec.io/status/mineWsRs2...` live response: `is_verified=true`, `commit=25a627e02507ed3e373d3beb9c11d19db28cb0a5`, `on_chain_hash=executable_hash=93bb0c8995468f64746bdc8a10a5d88b6f788a515cc424e92f2f669ea2b921c7` (osec's artifact hash for the same verified commit; our raw ELF sha independently matches dossier). Raw reads: `evidence/solana_fresh_state.json`, decoded: `evidence/state_decoded.json`.
- **Exact bug path in deployed source:** `program/src/stake_v2/deposit_v2.rs` accepts `lock_duration` in `[0, MAX_LOCK_DURATION]`, sets `multiplier = stake_multiplier(0) = 1e9` (1x), `weight_version=1` (sqrt curve; 1x stays 1x), `rewards_factor = treasury.stake_rewards_factor`, then `stake.deposit()` immediately adds full balance to `treasury.total_staked`. `program/src/stake_v2/withdraw_v2.rs` checks only `clock.unix_timestamp < stake.created_at + stake.lock_duration.max(0)`; for lock 0 withdrawal succeeds in the same slot. `claim_yield_v2.rs` / `close_stake_v2.rs` / `claim_stake_gold` pay accrued GODL/XAUT without unlock. Commit `292dd2f` added a 7-day `MIN_STAKE_HOLD`, but deployed/verified commit `25a627e` removed it (source files read in full; no other guard found). The distribution call sites `treasury.distribute_buyback` and `gold_vault.distribute_swap` exist only in `admin/bury.rs`, `admin/bury_tokens.rs`, and `gold/buy_gold.rs`; all require `config.bury_authority` signer (verified in source and fresh Config decode: `BURYidVvq6XSnn8xomnZjctA4ubdp9REE6t13S5J4Qyp`).
- **Fresh live pinned state (slot 487,617,557, blockTime 1798595518 = 2026-12-30T01:51:58Z):**
  - `Config`: admin `ADMNSvs…`, bury_authority `BURYidVvq…`, swap_program `JUP6Lkb…`, round_slots 255 / intermission 23, `stake_gold_round = 494130`, `stake_gold_lamports = 147,217,504`, staged 0.
  - `Treasury`: `balance = 193,582,148 lamports (0.193582148 SOL)`, `motherlode = 1,904.9607 GODL`, `stake_rewards_factor = 406,022,234,778,770`, `total_staked = 139,075,632,905,870,996 raw = 1,390,756.329 GODL`, `total_unclaimed = 540,841.342 GODL`, `total_refined = 210,563.474 GODL`.
  - `GoldVault`: `xaut_rewards_factor = 163,659,038,392`, `total_xaut_distributed = 18,652,225` base units (18.652225 XAUT0), `total_xaut_claimed = 16,477,382`, `total_sol_swapped = 803,653,533,953 lamports (803.6535 SOL)`, `stake_factor = 1,646,291,893,325`, `stake_outstanding = 74,401` base units (0.074401 XAUT0). `SolMotherlode.amount = 883,305,073 lamports (0.883305073 SOL)`.
  - `OtcTreasury`: 40 SOL + 4,260.851356 GODL (trade requires OTC oracle co-signer, not relevant). Mint supply 1,809,864.843 GODL, decimals 11, no freeze authority. Treasury GODL ATA `Fgf2TRqo…` holds 762,097.476216 GODL; GoldVault XAUT0 ATA `3ZDjTFDq…` holds 2.174843 XAUT0 (includes 0.074401 staker outstanding plus unclaimed miner gold).
- **Verification of the bug execution:** Deployed source commit verified by osec; local PoC from dossier (`program/tests/jit_unlocked_stake.rs`, log `evidence` cited below) executes on the same deployed program code and passes (`mallory` deposits 5,000 GODL lock=0, admin BuryTokens shares 10,000 GODL, WithdrawV2 + ClaimYieldV2 same slot returns 8,333.33 GODL). We re-derived the fresh on-chain state decode and instruction layouts independently in `broadcast/godl_strategy.py` (PDA assertions match live treasury/gold-vault/ATAs; deposit instruction build verified in `evidence/print_deposit_instructions.json`). `evidence/dry_run_preflight.log` is a fresh live read at slot 487,636,050 showing state moved by further Bury/BuyGold events, confirming live stream.
- **Difference table (dossier vs fresh live):**

| Item | Dossier (slot 486,931,066) | Fresh (slot 487,617,557) | Difference |
|---|---:|---:|---|
| ELF / source | sha256 8e644342…, commit 25a627e | same ELF sha; osec verified same commit; meta slot 483411089 | unchanged |
| `total_staked` | 137,541,967,396,203,243 = 1,375,419.674 GODL | 139,075,632,905,870,996 = 1,390,756.329 GODL | +15,336.655 GODL (+1.1%) from new staking; slightly dilutes share |
| `Treasury.balance` | 0.51822839 SOL | 0.193582148 SOL | -0.324646 SOL (bury events occurred since dossier) |
| `SolMotherlode` | 0.04608585 SOL | 0.883305073 SOL | 19× larger; live recheck 18.5 min later = 0.318623294 after another BuyGold |
| `total_sol_swapped` | 787.142534 SOL | 803.653534 SOL | +16.51 SOL swapped into XAUT0; gold buybacks active |
| `stake_outstanding` | 0.129740 XAUT0 | 0.074401 XAUT0 | claims/distributions occurred |
| GODL price | $0.38454 (CoinGecko) | Jupiter/DEX $0.43107 (DefiLlama stale $0.40996) | +12% DEX; used executable Jupiter quotes |
| XAUT price | $3,587.18 | Solana XAUT0 exit quote ~$3,537/unit (DefiLlama $3,536.69) | -1.4% |
| Stream model | one 0.518 SOL bury event ≈ $2.74 total staker share; 100k GODL captures $0.186/event; requires ordering before distribution | **93 Bury + 5 BuyGold events in 9.4-9.6h → $639.34/day** all-staker stream; unlocked stake held continuously captures 0.0493% at 686 GODL ($0.315/day) with no ordering race | Dossier missed continuous stream/rate and over-focused on single-event JIT ordering |
| Economics | capital+timing gate, no cost model for 90d principal/DEX spread | $300 plan: 90d net **$12.55** after all DEX/bridge/gas; min 90d $100.61 plan nets $6.19; max $141.08 at $498/365d | dossier did not compute cumulative curve/full costs |
| Flashloan | "existing holder or flash/borrowed GODL" | No GODL lending market found; operator-only trigger makes same-tx capture impossible; own capital used | flashloan impossible atomically, unnecessary |
| Verdict | conditional, HIGH | **GO `maturity_gated`** 90 days (2027-03-30T01:51:56Z), MEDIUM confidence | classification corrected from dossier's conditional framing per stream mandate |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Solana (acquire USDC + SOL gas):** **deBridge DLN** `https://dln.debridge.finance/v1.0/dln/order/quote`, chain 1 (Ethereum) → 7565164 (Solana), token USDC (Ethereum `0xa0b8…` → Solana `EPjFWdd5…`). Live quotes (`evidence/stream_quotes_and_bridges.json`, `evidence/final_plan_quotes.json`, `evidence/strategy_calculations.json`): **200 USDC → 199.513091 USDC** (0.243% fee), 250 → 249.475917, 500 → 499.275957; native 0.2 ETH ($308.08) → 306.192785 USDC (~0.61% incl pre-swap). Treasury ETH is swapped to USDC on Ethereum via Uniswap V3 0.05% (L1 gas 0.048 gwei ≈ $0.01) before bridging. Solana SOL gas: swap ~$1–2 of USDC → SOL via Jupiter; stake/ATA rent (~0.004 SOL) is refunded by `CloseStakeV2` except XAUT ATA ~0.00204 SOL (~$0.12). Token acquisition: **300 USDC → 686.24148971253 GODL** via Jupiter live quote (route BisonFi USDC→SOL + Meteora DAMM v2 SOL→GODL; price impact 1.41% on 200 USDC quote; 300 USDC quote in evidence). Fallbacks: deBridge native ETH route, Wormhole Portal, Mayan/LiFi, or CEX USDC withdrawal to Solana (KYC).
- **Solana → ETH (profit repatriation):** Sell all GODL (principal + accrued yield) and XAUT0 rewards via Jupiter to USDC; deBridge DLN Solana USDC → Ethereum native ETH. Live quotes: 250 USDC → 0.160784843713781172 ETH (≈$247.78 at ETH $1,541.19; ~0.89% all-in), 100 USDC → $99.24, 500 → $497.71; recommended C300 90d exit: **315.31 USDC → 0.203524 ETH ≈ $313.67**. XAUT0 exit liquidity checked live: 0.001 XAUT0 → $3.5376, 0.1 → $353.65, 1.0 → $3,532.99 (deep). Fallbacks: CEX USDC withdrawal (KYC, fee ~$0.3-0.6), Wormhole, Mayan, or hold USDC/XAUT0 if bridge unavailable. Bridges are not blocking at $300 scale.
- **Net repatriated value (recommended C300, 90d):** exit ETH value $313.67 − bridge-in/source cost $300.97 − Solana net gas/ATA $0.15 = **$12.55** net. Bridge fees/impermanent spread are embedded in quoted token outputs (`evidence/calculations.json`).

## 3. Private mempool / front-running

- **Solana has no EVM-style public mempool**; there is no Flashbots/MEV-Blocker relay. Operator distributions are sent by the bury authority wallet; attacker transactions are ordinary Solana transactions. Recommended mitigation: submit via your own RPC/staked connection, optionally use the Jito bundle endpoint `https://mainnet.block-engine.jito.wtf/api/v1/bundles` and priority fee for deposit/exit; `exit` bundles all three instructions atomically in one transaction.
- **Copycat analysis:** rewards are pro-rata (`stake_rewards_factor`/`stake_factor` global factor × stake weight), not first-come. A copycat staking before the same distribution only adds to `total_staked`; with existing W≈1.39M GODL, a copycat of similar size at most halves one’s share temporarily, and the attacker can exit any time. No state/recipient can be stolen by copying the deposit/exit transaction; there is no victim signature or allowance to race. Worst-case MEV/ordering loss is negligible (priority fee / failed tx fee ~$0.001–0.01).

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset — IMPOSSIBLE and unnecessary.** All three distribution paths are privileged: `Bury`, `PreBury`, `BuryTokens`, `PreBuyGold`, `BuyGold` check `config.bury_authority == signer` (`evidence/flashloan_proof.json` cites source line checks); fresh Config bury_authority = `BURYidVvq6XSnn8xomnZjctA4ubdp9REE6t13S5J4Qyp`, not attacker. Only those functions call `Treasury.distribute_buyback` / `GoldVault.distribute_swap` (grep source). An attacker cannot trigger a distribution inside their own transaction, and one Solana transaction cannot atomically include a separately signed operator tx. Therefore a flash-borrowed GODL position could deposit and withdraw in one tx with **zero** reward accrual (and owe the flash fee) — atomic repayment from rewards is impossible. Solana has no Aave/Balancer; common lenders (Solend/Marginfi/Kamino/Jupiter) do not list GODL (lending-list exhaustiveness marked UNVERIFIED, non-blocking since trigger impossibility is decisive).
2. **Acquisition-only flashloan — impossible atomically** for the same reason: would borrow USDC/SOL/GODL to buy/deposit and repay from exit proceeds in one tx, but no distribution can occur within that tx; must hold across operator-triggered transactions (multi-second to multi-minute), so non-atomic own capital required.
3. **LP/receipt/PT token flashloan — not applicable.** `StakeV2` is an internal program PDA/account, not a transferable receipt or LP token; no secondary market exists for staked positions.
4. **Flashloan + collateralized loop — not applicable.** No lending market accepts GODL/StakeV2 as collateral; leverage would add interest/liquidation risk and does not solve operator-only timing.
5. **Cross-chain / non-atomic substitute — required and evaluated.** Own capital bridged from Ethereum via deBridge USDC (~0.24% fee) to Solana; Jupiter acquires GODL; unlocked stake held across many operator distributions (~233 Bury/day observed); exit/claim/bridge back. Minimum tested 90-day plan all-in **$100.61**; recommended **$300.97**; both under $500.
6. **Final determination:** **impossible atomically; unnecessary non-atomically.** `flashloan_feasible=false`, `flashloan_provider=""`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum capital:** For the minimum tested 90-day plan (bridge 100 USDC to Solana; Jupiter buys 231.561 GODL; 90 days; sell principal + rewards; bridge back), source cost is **$100.61** (bridge-in/source + L1 gas) and net at 90 days is **$6.19**; a 75 USDC plan nets only $4.68 (<$5). Recommended plan C=300 has all-in **$300.97** and net **$12.55**; max within budget C=498 has **$499.33** all-in and net $141.08 at 365 days. Compare $500 budget: fits with headroom; no capital_gated category needed.
- **Loopability:** **yes**, `loopable=true`, `loops=90` (90 daily distribution windows; 233.5 Bury + 12.8 BuyGold events/day; claims can be batched at exit since `StakeV2` accrues factors without daily transactions). Profit per day at C=300 = **$0.315 gross** ($0.212 at C=200). Cumulative curve: min C100 crosses $5 net at ~77.6d; C150 ~65.6d; C200 ~63.0d; C250 ~63.7d; C300 ~64.9d (current stream $639.34/day, current W, live Jupiter/bridge quotes). Binding constraint: **time/stream continuity + DEX round-trip spread** ($1.72 at C100, $12.18 at C300); stop condition: 90-day maturity (2027-03-30) or exit earlier if operator stops distributions / price drop makes marginal reward <0. If choosing 2-year max lock (4.47x weight, lock 730 days), economics improve but principal is locked 2 years and exposed to upgrade/price risk — not used in the recommended unlocked plan.
- **Decay/competition:** `total_staked` grew 1.1% over ~9.5h-equivalent dossier gap, slowly diluting share; operator could stop or change Bury sizes; we use current W and current observed stream, with sensitivity in `calculations.json` (50% stream at C300 90d → net **-$1.12**, showing dependence; require stream ≥~76% of observed to preserve $5 net at 90d).

## 6. Maximum profit and siblings

- **Recommended plan:** C=300 USDC, 90 days: 686.241 GODL → 0.0493% share → 90d rewards 49.20 GODL + 0.00202 XAUT0; exit 315.31 USDC → 0.203524 ETH ($313.67); net **$12.55** after all costs. Optimized 90d within $500: C=300 gives highest net among sampled sizes ($12.55; C=250 $11.99; C=200 $10.70; C=150 $8.77; C=100 $6.19; C=500 $9.01 due DEX spread).
- **Maximum within $500 (365d):** C=498 USDC, 365d: 1,118.117 GODL; exit $640.55; all-in $499.33; net **$141.08** (sampled C=480 $139.19, C=495 $140.49; C=498 near budget limit). Longer stream or capital >$500 would be capital_gated; budget-capped max stated.
- **Sibling table:**

| Target | Chain | Address | TVL/liquidity at pin | Est. extractable | Status / evidence |
|---|---|---|---:|---:|---|
| GODL program / unlocked StakeV2 | Solana | `mineWsRs2…` | Treasury GODL ATA 762,097.48 GODL + 2.1748 XAUT0 + 0.1936 SOL; total_staked 1.39M GODL | **$12.55** 90d C300; max $141.08 365d C498 | LIVE; fresh state + stream 93+5 events; source verified; `state_decoded.json`, `stream_history_summary.json` |
| OtcTreasury | Solana | `qud6NY96…` | 40 SOL + 4,260.85 GODL | 0 via this bug | ExecuteOtcTrade requires OTC_ORACLE_SIGNER co-sign and creates 1-month locked stake; not permissionless |
| GoldVault unclaimed miner XAUT0 | Solana | ATA `3ZDjTFDq…` | 2.174843 XAUT0 (0.074401 staker + miner unclaimed) | 0 via staker JIT | ClaimGold requires miner accrued rewards/authority; separate accounting |
| Other chains | all | n/a | 0 | 0 | verify.osec.io lists Solana mainnet; no cross-chain GODL deployment found |
| Duplicates/overlaps | — | — | — | — | `pocs/INDEX.csv` grep GODL/godl only EX-309; no prior EX-01..EX-223 GODL report; no overlap with other staking reports |

- **What caps total:** operator continuity / stream rate (not permissionless trigger), finite observed history (9.4h sample), GODL/XAUT price and DEX liquidity, $500 budget, and DEX round-trip impact. Max at $500 is capital-constrained; larger capital would be capital_gated.

## 7. Timing, locks and maturity

- **Gate:** distributions are **operator-triggered** (`bury_authority` signer), observed live at ~233 Bury/day (median interval 211 seconds) plus BuyGold events; attacker’s deposit/claim/withdraw is permissionless with `lock_duration=0`. No oracle/victim/allowlist gate. Best entry: immediately (before next distributions); exit any time.
- **Maturity:** reward stream requires elapsed time; 90-day recommended maturity **2027-03-30T01:51:56Z** from pin block time `1798595518` + 90×86,400. `maturity_days=90`. Earliest net ≥$5 at optimal C≈200 is ~63 days (~2027-03-03); 90 days gives margin after DEX/bridge costs. No lock on principal (`lock_duration=0`), so early exit is possible (but entry spread is sunk; exiting early realizes loss until rewards cover it).
- **Dated calendar (T0=2026-12-30T01:52Z):**
  - T0: swap ETH→USDC on Ethereum (Uniswap V3), bridge 300 USDC via deBridge to Solana (~1 min), swap ~$2 USDC→SOL; swap 300 USDC→686.24 GODL via Jupiter (0.5% slippage).
  - T0+10 min: run dry-run broadcast package; broadcast `deposit` (`DepositV2` lock_duration=0, amount 68624148971253 raw); verify `stake.lock_duration=0`, `weight_version=1`.
  - T0 to day 90: hold; no daily tx required; monitor treasury/gold_vault factors and operator Bury/BuyGold events.
  - Day 90 (2027-03-30T01:51:56Z): broadcast `exit` (one tx: ClaimStakeGold + WithdrawV2 + CloseStakeV2) → sell GODL+XAUT0 via Jupiter → bridge USDC Solana→Ethereum ETH via deBridge (~1 min–10 min); ETH treasury settled.
- **Shorten/bypass:** no admin/epoch shortcut; a 2-year lock increases weight 4.472x but locks principal 730 days and is not recommended; rewards cannot be accelerated permissionlessly.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: program upgrade (active authority `3sPEBs…`) changes/removes bug or drains/stakes funds; pause | M | H | Fresh ELF sha256 pinned; preflight aborts on hash mismatch; monitor ProgramData; use unlocked stake exit anytime | Upgrade authority can upgrade at will; 90-day exposure; worst case up to $300 principal |
| Smart contract: accounting edge/rounding, gold sync or claim revert | L | M | Source reviewed; PoC test PASS for deposit/withdraw/claim; preflight checks stake/pda; exit bundle claims gold then withdraws then closes | Unknown code path not fork-simulated in this pass; use `--simulate`/small test first |
| Market: GODL price falls | M | H | Rewards paid in GODL/XAUT0; 90d reward margin $18.9 gross vs $12.18 spread; price risk on $300 principal dwarfs reward; exit early/unstake anytime; monitor daily | 10% GODL drop ≈ -$21.9 net vs +$12.55 base (calculations.json); no hedge/lending market |
| Market: DEX liquidity/slippage/wider spread on $300 entry/exit | M | M | Live Jupiter quotes; split entry/exit; slippage ≤1%; pool ~$32k liquidity; min plan $100 has only $1.72 spread | Spread scales ~$12 at $300; larger size >$500 hits more impact (capital_gated) |
| Execution: RPC failure, blockhash expiry, missed tx, key handling | M | L | Env-only key, explicit confirmation, fresh blockhash, retry; exit atomic bundle; own RPC/Jito | Failed tx fee tiny; principal remains; no key material in files |
| MEV/front-run: copycat stakers dilute share; sandwich on Jupiter swaps | M | M | Pro-rata design prevents theft; private own RPC/Jito bundle; slippage bound 0.5-1%; exit in one tx | Competition/stream dilution already reflected by total_staked growth; copycat cannot steal principal |
| Bridge: deBridge outage/quote degradation/contract risk | L | H | Live quotes 0.21-0.89%; fallback Wormhole/Mayan/CEX USDC; split small amounts; ~1-10 min | Bridge failure delays/risks up to $300; CEX KYC fallback |
| Regulatory/legal: token staking/yield characterization, CEX KYC/sanctions on exit | L | M | Self-custody Solana contract calls; no KYC on-chain; small size; legal review if CEX | Jurisdiction-dependent; could restrict off-ramp |
| Counterparty/admin: bury authority stops/alter distributions; admin changes emissions/config; upgrade authority | H | H | Operator active (93 Bury+5 gold in 9.5h; recheck 18.5 min later another BuyGold/Bury); stream monitor; exit unlocked any time | Operator can stop at will; 90-day projection depends on continuing stream; stop loss bounded to principal-1t spread |
| Token behavior: XAUT0 exit liquidity/depeg; GODL mint supply/slippage | L | M | XAUT0 exit quoted deep (0.001→$3.5376, 1→$3,532.99); GODL mint authority treasury; no freeze authority; sell via Jupiter | XAUT0 depeg/$ risk small at 0.002 XAUT0; standard SPL token behavior verified |
| Worst-case loss | — | — | Immediate unwind after buy = **-$15.5** (DEX spread $12.18 + bridges/gas) at C300 with zero rewards; if stream stops or price falls 10% after purchase, loss up to ~$21.9+; if program upgraded/rugged, up to **$300 principal** at risk | Position is unlocked and can withdraw principal any time; no lock, but market/upgrade risk remains |

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/godl_strategy.py` (read-only dry-run preflight; exact DepositV2 and ClaimStakeGold+WithdrawV2+CloseStakeV2 instruction builder; broadcast gate), `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/requirements.txt` (`solders`,`solana`,`base58`), `broadcast/unsigned_tx_intent.json` (instruction tags/accounts/plan).
- **Env (names only):** `SOLANA_RPC_URL`, `SOLANA_KEYPAIR_PATH` (or `SOLANA_PRIVATE_KEY`), `CONFIRM_BROADCAST=YES`, `GODL_DEPOSIT_RAW`, `STAKE_ID`, optional `SOLANA_WALLET`, `PLAN_CAPITAL_USDC`.
- **Commands (copy-paste):**
  ```bash
  cd execution-campaign/reports/EX-309-godl-protocol-jit-unlocked-stake/broadcast
  python3 -m pip install -r requirements.txt
  export SOLANA_RPC_URL="https://api.mainnet-beta.solana.com"
  ./run.sh                                          # dry-run preflight, no key
  python3 godl_strategy.py --print-instructions deposit --wallet <pubkey> --amount-raw 68624148971253
  # acquisition via Jupiter UI/API: 300 USDC -> ~686.24 GODL (see README/evidence)
  export SOLANA_KEYPAIR_PATH="/secure/path/id.json"; export CONFIRM_BROADCAST=YES
  export GODL_DEPOSIT_RAW=68624148971253; export STAKE_ID=1
  ./submit.sh deposit
  # after 2027-03-30T01:51:56Z:
  ./submit.sh exit
  ```
- **Preflight checks:** ELF sha256 `8e644342…`; PDA assertions (treasury/gold_vault/ATAs); config bury authority; treasury/gold vault decode; stake PDA nonexistent for deposit; amount ≤ sender GODL ATA balance; exit stake exists/id matches; no pause guard in deposit/withdraw/claim path.
- **Expected output:** live dry-run (`evidence/dry_run_preflight.log`) prints `SOLANA_PREFLIGHT` slot 487,636,050, ELF hash matching, `total_staked_godl` etc, `DRY_RUN_OK`; `print_deposit_instructions.json` shows tag 38 data hex `26010000000000000010a59f3add29...` and 11 accounts.
- **Simulation evidence:** `evidence/print_deposit_instructions.json` (instruction build), `evidence/dry_run_preflight.log` (fresh live read); dossier local `cargo test` log cited (`research/.../jit_test_local.log`: 1 passed; 8,333.33 GODL JIT capture); no live broadcast/sign performed.
- **Private-mempool submission:** no public mempool; use own RPC/Jito endpoint (`https://mainnet.block-engine.jito.wtf/api/v1/bundles`) or priority fee; `exit` is one atomic transaction.
- **Rollback/exit plan:** deposit failure leaves funds in wallet; exit bundle atomic; if partial failure, run individual phases via `--print-instructions` and `--broadcast claim/withdraw/close`; principal is withdrawable any time (lock=0). If stream stops or price drops, exit principal and bridge back; worst-case loss as §8.

## 10. Verdict and reasoning

**GO — `maturity_gated`.** The deployed program (`25a627e`, ELF `8e644342…`) is live and unchanged at slot 487,617,557; `DepositV2(lock_duration=0)` gives an immediately withdrawable 1x stake; the dossier's single-event/order-gate framing missed that an unlocked stake can be held continuously and earn pro-rata on every operator distribution. Fresh 100-signature history shows **93 Bury + 5 BuyGold events in ~9.5 hours = $639.34/day** to all stakers (recheck 18.5 min later confirmed further distributions). With a recommended **$300 all-in $300.97** plan (686.24 GODL via live Jupiter quote), 0.0493% share earns 90-day rewards that cover the $12.18 DEX round-trip spread, bridge in/out (~$2.7), Solana gas/ATA (~$0.15) and still net **$12.55** at **2027-03-30T01:51:56Z**. The minimum tested 90-day plan (**$100.61** all-in) nets **$6.19**; maximum within $500 budget at 365d is **$141.08** ($499.33). Atomic flashloan is impossible (operator-only distribution trigger; no GODL lender) and unnecessary (own capital under $500). Confidence is **MEDIUM** because (a) operator can stop/change distributions at will (privileged bury authority), (b) 90-day GODL price risk on principal dwarfs reward margin (10% drop ≈ -$21.9 net), and (c) active upgrade authority could patch/rug; a 50% stream reduction makes the 90-day plan net -$1.12. What would flip to NO-GO: stream stops or falls below ~76% of observed at execution, GODL price drops enough to erase rewards, program upgrade/ELF change before deposit/exit, bridge/DEX route outage, or budget cap making spread > rewards. Residual caveats for parent: `expected_profit_now_usd` is the net at the 90-day maturity (per time-accruing convention like EX-183), not literal instant profit; dossier's "conditional" was recast to maturity_gated because the permissionless unlocked stream reaches ≥$5 after >24h.

## 11. Evidence index

- `evidence/solana_fresh_state.json` — raw RPC at slot 487,617,557: slot/epoch/blocktime, getMultipleAccounts for program/program_data/config/treasury/board/gold_vault/sol_motherlode/otc_treasury/mint, token accounts, signatures for treasury/gold_vault/config.
- `evidence/state_decoded.json` — decoded fresh state + live recheck at slot 487,636,050; PDA/address assertions.
- `evidence/bury_authority_signatures.json`, `evidence/bury_authority_tx_logs.json` — 100 recent bury-authority signatures/tx logs; 93 Bury + 5 BuyGold events used for stream rate.
- `evidence/stream_history_summary.json` — quantified event rates/avg shared/combined $639.34/day.
- `evidence/jupiter_quotes.json`, `evidence/stream_quotes_and_bridges.json`, `evidence/strategy_calculations.json`, `evidence/final_plan_quotes.json`, `evidence/extra_plan_quotes.json`, `evidence/max_plan_quotes.json` — live Jupiter buy/sell/XAUT exit quotes, deBridge in/out quotes, plan net calculations (min/recommended/max).
- `evidence/calculations.json` — consolidated plan arithmetic, break-even days, sensitivity, worst-case.
- `evidence/flashloan_proof.json` — every flashloan hypothesis with exact source/provider/trigger reasoning.
- `evidence/bridge_routes.json` — ETH→Solana and Solana→ETH routes, fees, times, minimums, fallbacks.
- `evidence/siblings.json` — sibling/duplicate checks.
- `evidence/dossier_reconciliation.md` — dossier vs fresh state claims.
- `evidence/dry_run_preflight.log` — fresh dry-run of broadcast preflight at slot 487,636,050.
- `evidence/print_deposit_instructions.json` — exact built DepositV2 instruction (data/accounts) for dry-run wallet.
- `UNVERIFIED`: exhaustive GODL lending-market absence (non-blocking; operator-only trigger makes atomic flashloan impossible regardless); exact future operator distribution schedule (observed 9.5h sample only, recheck confirms ongoing); 90-day GODL/XAUT price and DEX liquidity; upgrade authority intent.
