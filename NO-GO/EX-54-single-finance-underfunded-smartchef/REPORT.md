# EX-54 — Single Finance — legacy SmartChef p40 underfunded rewards — Cronos

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-22T01:19:35Z / Cronos block **113361692** (latest observed 113365688 identical target state)
**Dossier:** `extractables/conditional/EX-54-single-finance-underfunded-smartchef.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **Bug is real and live.** SmartChef p40 `0xc3c0…8c68` (`SINGLE-SINGLE-Accelerator-0115-2027`)
  has `stakedToken == rewardToken == SINGLE`, `SINGLE.balanceOf(pool) == totalStaked() ==
  25,817,185.389679556822926061 SINGLE` (zero surplus), `bonusEndBlock = 118,192,000`, and
  **4,830,308 blocks × 0.239463 = 1,156,680.044604 SINGLE (~$24.86)** of unfunded scheduled
  emissions. A depositor who stakes before `bonusEndBlock` and withdraws later is paid rewards
  out of other stakers' principal; fork executes this on deployed bytecode at block 113361692.
- **But it is not economically defensible.** The attacker must buy ~18.59M SINGLE from the
  thin VVS pair (`$4,367` TVL) for 490 USDC, locking for **~24.46 days** (exact block gate
  118,192,000; est. **2027-01-15T12:45Z**, or 2027-01-19 if recent 0.5 s blocks persist).
  The fork round trip returns **+$7.835211** gross / **$7.22 net** after funding/exit swap+
  CCTP/CRO costs, **before carry**; after 5%/yr 24.46-day carry (−$1.64) it is **$5.58**, and
  at 8% carry **$4.60 (<$5)**. The buy pumps the pool ~50%; an independent
  price-normalising arbitrageur (fork `EX54Arb`/`EX54Fork` negative control) extracts $499
  USDC and leaves the attacker **−$151.32** on a 500 USDC spend. Mark-to-market at pre-trade
  spot after rewards is **−$83.75**; break-even needs SINGLE **+48.4%** over 24.46 days or
  zero arbitrage.
- **Additional blockers:** first-claim race at `bonusEndBlock` (existing 25.817M stakers can
  withdraw first; pool short by ~1.157M SINGLE/~$24.86 vs full attacker claim; full withdraw
  can revert); `withdraw`/`withdrawAll`/`emergencyWithdraw` all revert `"not yet"` until
  bonusEnd; depositing 1 block before end earns only 0.06685 SINGLE for 10M stake; no
  flashloan can hold across 24.46 days.
- **NO-GO (`no_go`).** Complete guarded broadcast package is provided so the path can be
  simulated/reproduced or knowingly executed if the user accepts the risk.

## 1. Dossier re-derivation against live state

### Contracts, chain, pin, code hashes (Cronos block 113361692 unless noted)

| Item | Live value |
|---|---|
| Chain | Cronos EVM mainnet, chain id 25; head ts 1797902375 = **2026-12-22T01:19:35Z** |
| SmartChef p40 | `0xc3c0E4CD5aA51090bd73cC07E6ecC48Aca6d8c68`, 7,834 B, hash `0x185f1acc…f006f2c` |
| SINGLE token (18 dp) | `0x0804702a4E749d39A35FDe73d1DF0B1f1D6b8347`, 9,584 B, hash `0x6324e2fd…fcfd1` |
| Bridged USDC used by VVS pair | `0xc21223249CA28397B4B6541dfFaEcC539BfF0c59` (symbol `USDC`, name `USD Coin`), hash `0x9fb5af1a…bbed` |
| Native Circle USDC (CCTP) | `0x3D7F2C478aAfdB65542BCB44bCeeC05849999d2D`, hash `0x7d3eac57…b4ae` |
| VVS V2 pair SINGLE/USDC.e | `0x0fBAB8A90CAC61b481530AAd3a64fE17B322C25d`, hash `0xa78ae8af…3810` |
| VVS V2 router / VVS V3 router | `0x145863Eb42Cf62847A6Ca784e6416C1682b1b2Ae` / `0x88d6757C6303f94B11Bfd23087383e871B938780` |
| Factory / owner | `0x79Fa79D8A0F00186aad7f6CBAAB51aFdCC174f5e` / `0x11c078e0d65c840a00bd4bfaa0e3cab5c402d85a` |
| Dossier pin vs live | dossier 113298613; live 113361692 (+63,079 blocks); reserves/totalStaked/end/rpb identical |

### Bug path in deployed bytecode (fork-proven)
`SmartChef.deposit(amount)` updates `accTokenPerShare` then sets `user.rewardDebt`; blocks
accrue `rewardPerBlock = 0.239463 SINGLE`. `withdraw(amount)` pays `pending = amount * acc /
1e12 - rewardDebt` plus principal from the pool's **own SINGLE balance**. Because
`rewardToken == stakedToken` and pool balance equals `totalStaked` (zero surplus), every
reward paid reduces other stakers' principal; remaining scheduled emissions ~1.157M SINGLE
are unfunded. `withdraw`, `withdrawAll`, `emergencyWithdraw` revert `"not yet"` before
`bonusEndBlock = 118,192,000`; at block == bonusEnd withdraw succeeds (inclusive; dossier
used end+1). Selector scan confirms deposit `0xb6b55f25`, withdraw `0x2e1a7d4d`,
emergencyWithdraw `0xdb2e21bc`. Source is not verified on a public explorer in this run;
deployed-bytecode fork execution is the proof (`evidence/fork_tests.log`).

### Live state reads (raw in `evidence/rpc_reads.json`)

| Call | Result |
|---|---:|
| `POOL.stakedToken()` / `rewardToken()` | both `0x0804…8347` (SINGLE) |
| `SINGLE.balanceOf(pool)` / `totalStaked()` | `25,817,185,389,679,556,822,926,061` / same |
| `bonusEndBlock()` / `startBlock()` / `lastRewardBlock()` | `118,192,000` / `111,928,000` / `113,294,203` |
| `rewardPerBlock()` / `accTokenPerShare()` | `239,463,000,000,000,000` / `100,631,245,509` |
| `hasUserLimit()` / `poolLimitPerUser()` | `false` / `0` |
| `PAIR.getReserves()` | SINGLE `101,610,290.508716345008850500`; USDC.e `2,183,464,049` (2,183.464049 USDC); ts 1,797,870,872 |
| SINGLE totalSupply / decimals | `999,999,999,999,932,678,762,592,289` / 18 |
| block time pool-life avg / recent 1k–10k | `0.43772 s/block` / `~0.50 s/block` |
| remaining emission | `4,830,308 × 0.239463 = 1,156,680.044604 SINGLE ≈ $24.86 at spot $0.00002149` |

### Difference table (dossier vs live re-derivation)

| Dossier claim | Live observation at 113361692 / forks | Difference / correction |
|---|---|---|
| Pin 113298613; balance=totalStaked=25,817,185.389679556822926061; bonusEnd 118,192,000; rpb 0.239463 | Exact same at 113361692 | state unchanged (no prior withdrawal/exploit) |
| Remaining emissions 1,171,785.131181 SINGLE (~$25.36) | 4,830,308 blocks × 0.239463 = **1,156,680.044604 SINGLE (~$24.86)** | 63,079 fewer blocks after pin; −$0.50 headline cap |
| 746 USDC spend → +$9.172889 (pending 585,896.966392 SINGLE) | 746 USDC spend → **+$9.017107** (pending 578,559.046545 SINGLE) | −$0.155782 from 7,337.92 fewer SINGLE rewards over shorter window |
| Pair reserve / price same | Reserves identical; SINGLE spot `$0.0000214886` vs DefiLlama `$0.0000215493` | consistent |
| Withdraw at `bonusEndBlock + 1` | Withdraw succeeds at **block == 118,192,000**; `withdrawAll`/`emergencyWithdraw` too; early all revert `"not yet"` | off-by-one in dossier; earliest gate block 118,192,000 |
| Capital $746 PoC; profit max ~$25.36 | Budget 490 USDC full path gross `+$7.835211`; direct max grid at 1,800 USDC spend `+$9.881018`; net before carry `$7.2249` | dossier picked one size, not optimized; net not price/arb-risk-adjusted |
| "Net USD depends on SINGLE price over ~25 days; price risk can erase margin" | Quantified: arb-normalised loss **−$151.32** on 500 spend; MTM **−$83.75**; break-even **+48.4%**; 5% carry → $5.58, 8% carry → $4.60 | dossier understated risk: not a small margin, it is a forced 24.5-day long with 48% hurdle |
| Only p40 active; 67 others ended; 0x4d8a insolvent | Fresh scan of all 68 pools at pin: **1 active** (p40); 1 ended insolvent `0x4d8a…462a` shortfall `2,053,150.50434 SINGLE` | confirmed; ended insovlent pool has no active emissions / no new claim acquisition |
| Core leveraged farming clean (1000-run fuzz) | Not re-fuzzed; logs reviewed read-only | accepted dossier evidence for core; finding is isolated legacy SmartChef |
| Gas 957,188 × 378.75 gwei = 0.3625 CRO ≈ $0.0117 | Cronos gas 378.75 gwei; full enter+exit ~1.2–1.5M gas ≈ 0.45–0.57 CRO ≈ **$0.015–0.019**; 24.5d carry **$1.64** dominates | gas negligible; carry/risk dominates |

**Bug still present?** Yes; pool insolvent by scheduled emissions; path permissionless (deposit
open, withdraw locked until bonusEnd). Fork tests EX54Live (7), EX54Route (5), EX54Arb (1) and broadcast/test EX54Fork (4) all reproduce; no prior exploitation (balance == totalStaked).

## 2. Cross-chain funding and repatriation (ETH treasury)

Quotes captured 2026-12-22 ~01:19–01:45 UTC; see `evidence/funding_exit_routes.md`,
`evidence/bridge_quotes.json`. ETH $1479.63, CRO $0.03262.

### ETH → Cronos
1. **ETH → 490 USDC on Ethereum:** Uniswap V3 0.05% WETH/USDC
   `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640` QuoterV2 exactOutput = **0.3315983356 ETH
   ($490.64)**. L1 gas ~0.06 gwei (~$0.04).
2. **USDC → Cronos native USDC via CCTP V2 Standard:** TokenMessengerV2
   `0x28b5a0e9C621a5BadaA536219b3a228C8168cf5d` (Ethereum domain 0 → Cronos domain 32);
   MessageTransmitterV2 `0x81D40F21F12A8F0E3252Bccb954D722d4c464B64`; destination native
   USDC `0x3D7F…99d2D`. **Protocol fee 0** (standard free), gas ~$0.013 L1 + negligible
   Cronos claim; **~13–19 min attestation**; min none. Fallbacks: Relay ETH→Cronos USDC.e
   (quote ~0.1–0.2% fee, 1 s), Crypto.com App Bridge (centralized KYC; supports
   Ethereum⇔Cronos ETH/USDC/DAI/CRO/WBTC/LINK, deposit fee 0%, min USDC Cronos 0.36);
   Symbiosis listed by Cronos docs but live API returned 400 during check (UNVERIFIED quote).
3. **Native USDC → bridged USDC.e:** VVS V3 pool `0xE384…a629` (fee 100 = 0.01%, router
   `0x88d6…8780`); fork: 500 native → 500.290536 bridged; reverse 500 → 499.900003 (−$0.10
   round trip). Fallback: two-hop WCRO VVS V2 (~0.6%) or fund bridged USDC.e directly.
4. **Gas CRO:** Relay native ETH `0x000…0` → CRO `0x000…0`: **0.001 ETH → 43.965544 CRO**
   (output $1.429584 vs input $1.47963; fees $0.023248 relayer incl. $0.022938 service +
   $0.005332 gas; impact −3.27%; min out 41.767 CRO; **1 s**). 0.005 ETH → 222.09 CRO
   (fee $0.035, worse %). Gas needed ~1.2–1.5M × 378.75 gwei ≈ 0.45–0.57 CRO ($0.015–0.019);
   leftover ~43 CRO (~$1.42) swapped to USDC on Cronos VVS (~0.3%) or kept. Fallbacks:
   Crypto.com App withdraw CRO (KYC), CEX (Binance/OKX if enabled), or already-held CRO.
5. **Insufficient USDC?** All-in capital 490 principal + $1.48 CRO top-up + $0.05 gas ≈
   **$492.17** (fits $500).

### Cronos → Ethereum → ETH
- Bridge USDC.e → native USDC via VVS V3 (measured 500→499.900003), then CCTP V2 Standard
  Cronos→Ethereum (free, ~13–19 min, claim on Ethereum ~$0.01 gas; Fast N/A from Cronos
  source), then Uniswap V3 USDC/WETH 0.05% `0x88e6…5640` → WETH → unwrap ETH.
- **Net accounting (490 USDC principal):** ETH in 0.3315983356 ETH = $490.6425; fork outputs
  497.835211 native USDC; exit quotes 0.3365449680 ETH = $497.9617; P&L +$7.3192 after
  Uniswap 0.05% round trip; minus CRO acquisition/swap-back $0.0543 + CCTP/L1 gas $0.04 →
  **net before carry $7.2249**; 5%/yr carry on $490 for 24.46 d = $1.6419 → **$5.5829**;
  8% carry = $2.627 → **$4.598 (<$5)**.
- **Fallbacks:** Crypto.com App/CeX withdraw ETH; keep USDC on Ethereum; Relay USDC→ETH;
  if CCTP stalled hold native USDC on Cronos (deep VVS USDC.e/native pool).
- **Repatriation is possible** (cost ~$0.65 of the $7.84 gross) — it is not the blocker;
  the lock + market risk are.

## 3. Private mempool / front-running (Cronos)

- **No Flashbots/MEV Blocker.** Cronos EVM is CometBFT-based with a **FIFO mempool**
  (no priority-fee jump queue; v1.8 adds optional app-side mempool). 1inch Tx Gateway and
  BlockPi advertise private/MEV-protected broadcast for Cronos; own validator/private RPC is
  preferred. Set `BROADCAST_RPC_URL` to your own/private endpoint; never pre-publish signed txs.
- **Copycat / entry race:** ENTER consists of approve/swap/approve/deposit txs. A searcher
  seeing the buy tx in a public FIFO mempool can copy the buy or deposit its own SINGLE
  before ours, diluting our share of emissions; use private broadcast/own node and prompt
  submission. A helper contract could make ENTER atomic (not included; NO-GO anyway).
- **Exit / first-claim race:** at block 118,192,000 existing 25.817M SINGLE stakers can
  withdraw; pool is short by the remaining emissions once rewards are paid. If they withdraw
  first, our `withdraw` may revert on insufficient balance / recover at most remaining pool
  (~17.9M SINGLE vs 19.07M claim for 490 spend; shortfall ~1.157M SINGLE ≈ $24.86 plus our
  pending). Must be first at bonusEndBlock; Script EXIT aborts if early or zero stake.
- **Why ordering is not the decisive blocker:** price-normalising arbitrage can happen
  permissionlessly at any time during the 24.46 days; no private mempool prevents market
  arbitrage of an obvious +50% pool pump.

## 4. Flashloan feasibility

| Hypothesis | Provider / asset / fee / repayment | Result |
|---|---|---|
| Atomic flashloan of SINGLE/USDC to buy+stake+withdraw in one tx | No lender can lend across 24.46 days; `bonusEndBlock` requires holding stake across ~4.83M blocks | **Impossible**: reward accrual is per block; atomic tx earns 0 blocks; must lock >24h, cannot repay same tx |
| Acquisition-only flashloan | Borrow USDC to buy SINGLE; repay after maturity? | **Atomic impossible; non-atomic borrow not needed** (capital $490 fits $500) and would add interest/collateral; no verified low-cost SINGLE borrow market |
| LP / receipt / PT-token flashloan | SmartChef position `userInfo` is non-transferable; no receipt ERC20/PT; VVS LP is SINGLE/USDC pair token, not staked position | **N/A**; holding LP does not accrue SmartChef rewards |
| Flashloan + collateralised loop | Borrow SINGLE from Single Finance vault/Bank | **Not viable/uneconomic** under $500: requires overcollateralised leveraged-farming position/worker, origination/interest, liquidation risk; profit only ~$7.8 before carry; no proof of a direct SINGLE borrow path; own capital fits budget |
| Cross-chain / non-atomic variant | Bridge USDC, buy SINGLE, stake, wait 24.46d, withdraw, sell, bridge back | **This is the only path**; capital own $490 through CCTP/USDC.e; net $7.22 before carry under frozen reserves, negative under normal arbitrage |

**Verdict:** flashloan **impossible** for meaningful lifecycle; **unnecessary** for capital
($492 all-in fits $500); no LP/receipt/loop substitute; non-atomic own-capital route is the
only path, and its economics fail risk adjustment (NO-GO).

## 5. Minimum capital and loopability

| Component | Amount | USD @ pin |
|---|---:|---:|
| Working principal | 490 USDC native (ETH in 0.3315983 ETH) | $490.64 |
| Gas CRO top-up | 0.001 ETH → 43.97 CRO | $1.48 |
| CCTP/L1/Cronos gas | ~$0.05 + leftover CRO swap-back ~$0.054 | ~$0.105 |
| **All-in minimum** | 0.3326 ETH equivalent | **≈$492.17** |

- **Fits $500?** Yes (headroom $7.83); higher PoC size $746 is capital-gated >$500 but a
  $490 slice still captures most of the small reward (gross +$7.835).
- **Loopability:** **not loopable (loops=0)** — one pool, one 24.46-day lock; position
  non-transferable; `withdraw` locked until block 118,192,000. Binding constraint = time lock
  + SINGLE price/arb risk, not capital. Decay: remaining emissions shrink linearly as blocks
  pass (~0.239463 SINGLE/block), coupled with `lastRewardBlock`; random deposit timing later
  earns proportionally less. Stop condition: block < bonusEnd for enter; at bonusEnd withdraw
  and sell; if preflight state (totalStaked/pair reserves/balance) changes, abort.

## 6. Maximum profit and siblings

- **Fork grids (frozen reserves):** direct bridged-USDC buy/stake/wait/sell: 100→$3.058,
  500→$8.001, 700→$8.878, 1000→$9.528, 1500→$9.865, 1800→**$9.881** (max), 2000→$9.857,
  2100→$9.838. Full route native USDC: 490→**+$7.835**, 500→+$7.892. Dossier 746→+$9.017
  (old pin +$9.173).
- **Net of all costs:** budget 490 path **$7.2249 before carry**, **$5.5829 after 5% carry**,
  **$4.598 after 8% carry**; modeled optimum ~$1,000 spend yields **~$8.16 net before carry**
  (capital-gated beyond $500, before carry). Risk-adjusted (arb) path on 500 spend is
  **−$151.32**; mark-to-market at pre-trade spot is **−$83.75**; break-even SINGLE price
  **+48.4%**. Therefore expected net now (usable at maturity, pre-carry) = **$7.2249**,
  max live-liquidity net (modeled) = **$8.16**, but decisive expected value after market
  risk is negative.
- **Live-liquidity cap:** all remaining emissions 1,156,680 SINGLE (~$24.86) are the absolute
  cap for the union of all stakers; an attacker with X→∞ would capture up to ~$24.86 before
  AMM price impact, but can't buy infinite SINGLE without massive impact; under $500 practical
  cap ~$7–8 net.

### Sibling / duplicate table (`evidence/siblings.json`)

| Target | Chain | Address | TVL / stake | Estimated extractable | Status / evidence |
|---|---|---|---:|---:|---|
| **SmartChef p40** | Cronos | `0xc3c0…8c68` | 25,817,185 SINGLE (~$554) + unfunded 1.157M SINGLE | **$7.22 net pre-carry / arb −$151.32** | LIVE bug, 24.46d lock; NO-GO |
| Ended insolvent pool | Cronos | `0x4d8a065610d6ddd24d282ee11047cd86ed6a462a` | totalStaked 2,055,622.05 vs balance 2,471.54 SINGLE; shortfall 2,053,150.50 SINGLE | $0 new actor | bonusEnd 19,529,137 ended 2024; no active rewards; existing stakers only, userInfo non-transferable |
| Other 66 Cronos SmartChef pools | Cronos | factory list (68 scanned) | ended/0 active | $0 | only 1/68 has bonusEnd > pin and totalStaked > 0 |
| Arbitrum / Fantom | Arbitrum/Fantom | per contracts_42161/250 | no SmartChef pools; vaults/strategies only | $0 | dossier multi-chain fuzz clean; no active pool |
| Duplicate/overlap | n/a | EX-54 only | — | — | no other EX dossier targets Single Finance p40/SmartChef family; no overlap with EX-53 |

## 7. Timing, locks and maturity

- **Exact on-chain gate:** deposit before block **118,192,000**; `withdraw`, `withdrawAll`,
  `emergencyWithdraw` revert `"not yet"` until block ≥ 118,192,000; withdraw succeeds at
  block == 118,192,000 (fork-proven inclusive). No privilege bypass; owner-only
  `emergencyRewardWithdraw` not available.
- **Remaining wait from pin 113361692:** 4,830,308 blocks. Pool-life average block time
  `0.4377208 s` (startBlock 111,928,000 ts 1797274698 → pin ts 1797902375) → **2,113,? s =
  24.46 days → 2027-01-15T12:45:06Z** (consistent with pool name `…0115-2027`). Recent
  1,000/10,000 blocks averaged ~0.50 s → 27.95 days → **2027-01-19T00:12:09Z**. Exact block
  gate is immutable; wall-clock date uncertain by ±3.5 days.
- **Ways to shorten/bypass:** none on-chain. Deposit at end−1 earns 0.06685 SINGLE for 10M
  stake (<$0.000002), so shortening loses the reward. Secondary market/early exit:
  `userInfo` non-transferable, no receipt token; `emergencyWithdraw` also locked; no borrow
  market proof. Position must be held ~24.5 days.
- **Dated calendar (UTC):** T0 preflight/dry-run; fund ETH→Uniswap→CCTP (~20–40 min) + Relay
  CRO (~1 min) → buy SINGLE + stake before block 118,192,000 (do early; if entering later,
  remaining emissions shrink) → **~24.46 days lock (2027-01-15T12:45Z est.)** → at/after block
  118,192,000 submit EXIT immediately (first-claimer race) → sell SINGLE→USDC.e→native USDC →
  CCTP back (~13–19 min) → Uniswap→ETH → treasury.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: pool insolvent/owner rescue, hidden guard, balance already short, source unverified | L-M (live fork pass; state guard exact) | H | Preflight codehash/state/balance==totalStaked; fork tests; abort on change; atomic? no (2 phases) | M; unverified source; owner can emergencyWithdraw after end |
| Market: SINGLE price/arbitrage over 24.46d | **H** (pool pumped ~50%; thin $4,367 TVL, $4.2 24h vol) | **H** | No hedge/short market proven; fork-proven arb loss −$151.32; break-even +48.4%; keep size small/accept loss | **H — decisive NO-GO blocker** |
| Execution: gas/RPC/nonce, phase timing, failed swap, 24.5d wallet exposure | M | M-H | Separate guarded scripts/min-outs/chain-id/state gates; gas tiny (~$0.02); watch bonusEnd block; private RPC; key security | M |
| MEV/front-running: copycat entry deposit, existing-staker first-claim race at bonusEnd, FIFO ordering | M-H | H | Private/own RPC; enter early; exit at exact bonusEnd promptly; larger stake reduces share dilution but increases exposure | H; full withdraw can revert/under-recover if others drain first (~1.16M SINGLE shortfall) |
| Bridge: CCTP attestation delay, USDC.e/native V3 swap pool issue, CRO Relay failure | L | M | CCTP standard free; VVS V3 deep $990k pool; Relay/Crypto.com fallbacks; quotes recheck | L-M |
| Regulatory/legal: unauthorized reward extraction, securities/tax, KYC/CEX | L-M | M | Permissionless public contracts; no KYC in DEX/CCTP path; jurisdiction counsel; small size; responsible disclosure option | M; counterparty/legal outside scope |
| Counterparty/admin: owner emergencyRewardWithdraw after end, protocol upgrade, CEX/bridge counterparty | L-M | M-H | Owner only after bonusEnd; withdraw promptly; CCTP is permissionless canonical native USDC; no CEX dependency in primary route | M; owner can drain surplus but pool is insolvent to rewards anyway |
| Token/exit liquidity: SINGLE price impact, only ~$4.4k USDC liquidity, other pools tiny | **H** | H | Cap size; but 490 USDC already ~23% of USDC reserve; sell after reward into same pool; fallback alt pools tiny | **H** (ties to market blocker) |
| Key handling / operational | L | H | Env-only key, never files; dry-run; hardware wallet; 24.5d position key safety | L; key compromise loses full $490 |

**Worst-case loss including gas/bridge:** normal arb-normalised loss **−$151.32** on 500 spend
(490 path proportionally ~−$148) plus gas/CRO ~$0.7; mark-to-market immediate ~−$83.75;
catastrophic price collapse or pool drained by existing stakers before our exit could lose up
to full **$490.64 principal + ~$0.7 costs ≈ $491.3**; key compromise loses same; if entry
swap reverts/deposit fails, loss limited to gas/swap (~$0.7) unless stuck holding SINGLE.

## 9. Execution package

Files: `broadcast/README.md` (exact commands/env names/addresses/expected output/abort
conditions/explorer/bridge/private-mempool route, NO-GO warning), `broadcast/run.sh`
(preflight + dry-run default + chain-id/codehash/state checks + `--broadcast-enter` /
`--broadcast-exit` confirmation/min-out gates), `broadcast/submit.sh` (delegates to run.sh),
`broadcast/script/EX54SingleFinance.s.sol` (Foundry script PHASE=ENTER|EXIT; reads
PRIVATE_KEY/RPC_URL/SPEND_USDC/MIN_* from env; dry-run deals tokens and for EXIT rolls/warps
to bonusEnd full lifecycle), `broadcast/test/EX54Fork.t.sol` (4 fork tests at pin 113361692:
state, full path 490, early lock reverts, arb negative control), `broadcast/unsigned_tx.json`
(example calldata), `broadcast/calldata.txt`, `broadcast/foundry.toml`, vendored `lib/forge-std/`.

Env names only: `RPC_URL`, `PRIVATE_KEY` (broadcast only), `ATTACKER_ADDRESS`,
`BROADCAST_RPC_URL`, `CONFIRM_BROADCAST=YES_I_UNDERSTAND`, `PHASE=ENTER|EXIT`,
`SPEND_USDC=490000000`, `USE_NATIVE_USDC=1`, `MIN_SINGLE_OUT` (required broadcast-enter),
`MIN_USDC_OUT` (required broadcast-exit), `PIN_BLOCK=113361692`.

Exact commands (from `broadcast/`):
```bash
export RPC_URL="https://cronos.drpc.org"     # or your Cronos RPC; env only
./run.sh --dry-run                            # preflight + 4 fork tests + ENTER + full EXIT sim
export PRIVATE_KEY="<your key, env only>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND"
export MIN_SINGLE_OUT="<expected_single*0.97>"   # ENTER
./run.sh --broadcast-enter
# ~24.46 days later at/after block 118,192,000:
export MIN_USDC_OUT="<expected_usdc*0.95>"
./run.sh --broadcast-exit
```
Expected dry-run at pin: 4/4 tests pass (`test_FullPath490` final_native 497,835,211 profit
7,835,211; `test_NegArbRestoresPrice` profit −151,315,930); script logs ENTER `SINGLE_bought
18586586069312249480453061`, EXIT `SINGLE_received 19070750645801653981941956`, `USDC_B_out
498224221`, `USDC_N_out 497835211`. Abort triggers: wrong chain/head stale; codehash/state
changes (balance!=totalStaked/bonusEnd/rpb/pair reserves); ENTER at/after bonusEnd or no
min-out/balance; EXIT before bonusEnd or zero stake/no min-out; missing PRIVATE_KEY,
CONFIRM_BROADCAST, signer/ATTACKER mismatch, wrong broadcast chain. Simulation evidence:
`evidence/dry_run.log`, `evidence/fork_tests.log`, `evidence/fork_tests_src/*`,
`evidence/negative_controls.json`. Private mempool: `run.sh --broadcast-*` via
`BROADCAST_RPC_URL` (Cronos FIFO; own node/BlockPi/1inch Gateway). Rollback: ENTER swap fails
→ keep USDC; deposit fails → hold SINGLE (sell back or retry); locked until bonusEnd. EXIT
withdraw reverts early/insufficient pool; if sell fails hold SINGLE (retry); if bridge fails
hold USDC on Cronos, retry CCTP.

## 10. Verdict and reasoning

**NO-GO — `no_go`.** The underfunded-reward bug is real and live (pool zero surplus, 1.1567M
SINGLE scheduled unfunded, fork-proven on deployed bytecode), but the dossier's conditional
economics do not survive re-derivation:
1. **24.46-day lock** until block 118,192,000 (est. 2027-01-15, up to 2027-01-19), with no
   early exit/bypass; depositing later earns proportionally less (1-block reward 0.06685
   SINGLE for 10M stake).
2. **Fork profit is not an arbitrage.** Budget 490 USDC gross +$7.835 / net $7.225 before
   carry; after 5% carry $5.58; at 8% carry $4.60 (<$5). Mark-to-market at pre-trade spot
   after rewards is −$83.75; an independent price-normalising arbitrageur gives −$151.32 on
   500 spend; break-even requires +48.4% SINGLE appreciation or zero arbitrage for 24.46d in
   a $4,367-TVL / $4.2 daily-volume pair pumped ~50% by our buy.
3. **First-claim race** at bonusEnd with 25.82M existing stakers and an insolvent pool
   (~1.157M SINGLE shortfall); full withdraw can revert/under-recover if others exit first.
4. **Proven maximum net:** budget net pre-carry $7.2249; modeled optimal net ~$8.16 at ~$1,000
   spend (capital-gated, before carry). Live-liquidity gross cap $24.86 remaining emissions;
   practical net far lower. All-in capital $492.17 fits $500, so capital is not the blocker;
   market/time/race risk is.

**What would change the verdict:** (a) a verified borrow/hedge of ~18.6M SINGLE at <$1 cost
and <$5% over 24.5d (neutralising price exposure) — not found; no atomic flashloan possible;
(b) credible evidence SINGLE price remains pinned/rises >48% and no arbitrage for 24.5d —
speculative and contradicted by ~50% pump; (c) if user explicitly accepts a gamble and
frozen-reserve assumption, the path is maturity-gated with net ~$5.58 after 5% carry —
dossier would be `maturity_gated`, but that is not a defensible GO for a treasury because
risk-adjusted EV is negative. **Residual caveats:** SmartChef source not verified (bytecode
fork ground truth); maturity date ±3.5 days by block time; exit path fork-only (24.5d warp);
staker race/CEX/bridge fees dynamic.

## 11. Evidence index

- `evidence/block_113361692.json` — pinned Cronos header (hash `0x78f0cab0…43942cc`, ts
  1797902375 = 2026-12-22T01:19:35Z, baseFee 375 gwei, gasPrice 378.75 gwei), block samples.
- `evidence/liveness.json` — latest observed Cronos block 113365688, state unchanged.
- `evidence/rpc_reads.json` — raw eth_call reads at block 113361692 (pool/token/pair/state).
- `evidence/code_hashes.json` — POOL/SINGLE/USDC.e/USDC.native/PAIR/ROUTER/V3ROUTER hashes.
- `evidence/state_snapshot.json` — pinned state, emissions, block time and maturity estimates.
- `evidence/allpools_scan.json` — all 68 Cronos SmartChef pools at pin (1 active, 1 ended insolvent).
- `evidence/calculations.json` — fork grids, dossier reconciliation, arb negative control,
  net accounting, carry, first-claim race math.
- `evidence/bridge_quotes.json`, `evidence/funding_exit_routes.md` — CCTP V2, Uniswap V3,
  Relay CRO, VVS V3 native↔bridged, Crypto.com/Symbiosis fallbacks.
- `evidence/siblings.json` — 68-pool scan, other chains, duplicate check.
- `evidence/fork_tests.log`, `evidence/fork_tests_src/EX54*.sol` — EX54Live/Route/Arb sources
  and logs at pin.
- `evidence/negative_controls.json` — early lock reverts, 1-block reward, arb loss, V3
  round trip, other pools.
- `evidence/dry_run.log` — run.sh --dry-run preflight + 4 broadcast tests + script ENTER/EXIT.
- `evidence/UNVERIFIED.md` — source unverified; maturity ±3.5d; exit only fork-verified;
  arb scenario modeled; staker race not live-observed; CEX/Relay/Symbiosis quotes dynamic;
  core not re-fuzzed; calldata example placeholders.
- **UNVERIFIED blockers:** (1) SmartChef source not explorer-verified; (2) maturity exact
  timestamp depends on future block time (gate block exact); (3) no live 24.5-day execution;
  (4) real staker exit behavior/race unknown; (5) arb impact scenario modeled with `deal`,
  not live order flow; (6) bridge/CEX fee dynamics.
