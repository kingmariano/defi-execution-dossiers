# EX-02 Reti Pooling — calculations (pinned round 68104762, 2026-12-22T00:23:00Z)

All token amounts below are microAlgo / ALGO unless noted. Live ALGO price
(DefiLlama/CoinGecko at pin): **$0.096534081595**. Opportunity cost assumed 4%
APY (same convention as dossier). Block time measured 2.95–2.99 s/round; use
**2.95 s** for estimates (±hours over 12 days).

## 1. Live scan vs dossier

| Item | Dossier (round 68074484) | Live (round 68104762) | Difference |
|---|---:|---:|---|
| Registry app | 2714516089 | 2714516089 | same |
| Registry code sha256 | `e8f578bc…3333c` (6331 B) | `e8f578bc97e9ba5a4bfdce0a2f446dc438c5a134defb49b94db81cd50773333c` (6331 B) | unchanged |
| Pool template sha256 | `a1a45e1c…000f37` (4577 B) | `a1a45e1c67c03ee4bcf3c6fe614b4020d70e40516002fb7378d71e4271000f37` (4577 B) | unchanged |
| Registry global `numStakers` | 9734 | 9743 | +9 |
| Registry global `staked` | 597,747,606.476778 ALGO | 599,781,225.774322 ALGO | +2,033.62 ALGO |
| Pools / validators | 289 / 229 | 289 / 229 | same |
| All pool runtime code hashes | one hash = template | one hash = template (289/289) | unchanged |
| Empty pools / positive-surplus empty | 206 / 120? (dossier listed 30 pool-1) | 206 / 120 | live scan sees same class |
| Target 130 surplus | 37.458664 ALGO | 37.458664 ALGO | unchanged |
| Target 151 surplus | 46.913135 ALGO | 46.913135 ALGO | unchanged |
| Target 189 surplus | 8.714015 ALGO | 8.714015 ALGO | unchanged |
| Target 17 surplus | 9.834480 ALGO | 9.834480 ALGO | unchanged |
| Target 10 surplus | 9.425304 ALGO | 9.425304 ALGO | unchanged |

All 289 pool app approval programs loaded at round 68104762 hash to the single
template sha256 `a1a45e1c…000f37`. Sum of staker box balances == sum pool
`staked` == registry `staked`.

## 2. Accessible vs unreachable empty pools (why the top list is 130/151/189/17/10)

`ValidatorRegistry.findPoolForStaker(validatorId, staker, amount)` walks pools
1..numPools and returns the **first** pool with
`totalAlgoStaked + amountToStake <= getCurMaxStakePerPool(validatorId)`
(`maxPerPool = min(config.maxAlgoPerPool or payoutsMaxBalance, maxAllowedStake/numPools)`).
For multi-pool validators with room in pool 1, `addStake` always lands in pool 1;
empty pools 2..N cannot be selected without huge stake. Live examples:

| Validator | Pool | Surplus ALGO | minEntry ALGO | Why not accessible |
|---|---:|---:|---:|---|
| 172 | 6 (`3234062102`) | 41,470.812249 | 5,000 (0% comm) | pool 1 has 926,749 ALGO staked and is selected first; pool 2–7 unreachable |
| 45 | 4 (`2750465690`) | 4,859.395960 | 100 (10% comm → net 4,373.456) | pool 1 selected first and is full (200 stakers, max 200), tx reverts at pool 1; pool 4 unreachable |
| 223 | 2–6 | 3.98–5.64 each | 100 (10%) | pool 1 has 10 stakers and room; selected first |
| 202, 200, 62, 120, 57, 80, 210, 26, 203, … | 1 | 5.6–79.1 | varies | `sunsettingOn` timestamp is in the past (e.g. 1774756800, 1780210800, 1790722800 < round ts 1797898980); `addStake` reverts "can't stake with a validator that is past its sunsetting time" |
| 10 | 1 | 9.425304 (net 9.11113) | 33,333 ALGO (~$3,218) | reachable but min entry > $500 budget; rewardTokenId 393537671 (ASA Stats) |

Accessible single-pool empty pool-1 targets with gating=0, sunset=0, positive
surplus > 0.02 ALGO: **130, 151, 17, 10, 189** (others are dust ≤ 0.025 ALGO;
target 219 pool 2 is multi-pool/unreachable because pool 1 has a staker and room).
Default basket excludes 10 (over budget) and 17 (non-zero reward token WOOF;
optional). Primary default basket: **130 + 151 + 189**.

## 3. Epoch / maturity math

Contract rule (`stakingPool.algo.ts` `epochBalanceUpdate`):
- `thisEpochBegin = curRound - (curRound % L)`
- staker is eligible only if `entryRound < thisEpochBegin`.
- `timeInPool = thisEpochBegin - entryRound`; if `< L`, `timePercentage = (timeInPool*1000)/L`
  (tenths of percent, floored); staker reward = `wideRatio([balance, origAlgoReward, timePercentage],[totalAlgoStaked,1000])`.
- Validator commission is taken from `algoRewardAvail` each epoch (`percent/1e6`).
- `addStake` sets `entryRound = stakeRound + 320`.

At pin R=68,104,762, entryRound if staked now = 68,105,083 (plus confirmation
drift). `B = (entryRound // L + 1) * L`; full-capture boundary `B2 = B + L`.

| Validator | L rounds | B (first eligible) | Time to B | Partial % at B | B2 (full) | Time to B2 | Full net ALGO |
|---|---:|---:|---:|---:|---:|---:|---:|
| 130 | 209,353 | 68,249,078 | 144,316 r ≈ 4.93 d (`2026-12-26T22:39Z`) | 68.7% | 68,458,431 | 353,669 r ≈ 12.08 d (`2027-01-03T02:12Z`) | 37.084078 |
| 151 | 209,353 | 68,249,078 | 4.93 d (`2026-12-26T22:39Z`) | 68.7% | 68,458,431 | 12.08 d (`2027-01-03T02:12Z`) | 44.567479 |
| 189 | 89,723 | 68,189,480 | 84,718 r ≈ 2.89 d (`2026-12-24T21:48Z`) | 94.0% | 68,279,203 | 174,441 r ≈ 5.96 d (`2026-12-27T23:20Z`) | 8.365455 |
| 17 (optional) | 7,777 | 68,110,966 | 6,204 r ≈ 0.21 d | 75.6% | 68,118,743 | 13,981 r ≈ 0.48 d | 9.146066 |
| 10 (excluded) | 33,333 | 68,132,652 | 27,890 r ≈ 0.95 d | 82.7% | 68,165,985 | 61,223 r ≈ 2.09 d | 9.111130 |

Net full reward = surplus × (1 − percentToValidator/1e6), floored:
- 130: 37,458,664 − 374,586 = 37,084,078 (dossier exact 37,084,077.36)
- 151: 46,913,135 − 2,345,656 = 44,567,479 (dossier 44,567,478.25)
- 189: 8,714,015 − 348,560 = 8,365,455 (dossier 8,365,454.40)

Calling at B yields partial reward and leaves the remainder in the pool; a
second `epochBalanceUpdate` at/after B2 collects the remainder but pays a second
commission. Profit-maximising path is to wait and call once at B2 (100% of
`algoRewardAvail` minus one commission).

## 4. Minimum capital and profit (primary 3-pool basket 130+151+189)

| Item | ALGO | USD @ $0.09653408 |
|---|---:|---:|
| Principal locked (500 + 1,000 + 1,000) | 2,500.000000 | $241.3352 |
| addStakerMbr (one-time per account, stays in registry) | 0.074100 | $0.0072 |
| Algorand account min balance (locked/recoverable on close) | 0.100000 | $0.0097 |
| Tx fees budget (3 pools × ~0.36 ALGO incl. 0.1 ALGO app-call budgets) | 1.080000 | $0.1043 |
| Funding trade/withdraw cost (CEX ~0.1% + fixed, assumed) | — | $0.3000 |
| **Minimum all-in capital** | **2,501.25 ALGO + $0.30** | **≈ $241.76** |
| Budget $500 headroom | — | **+$258.24** |

Profit at full capture (B2):

| Item | ALGO | USD |
|---|---:|---:|
| Gross net reward (130 + 151 + 189) | 90.017012 | $8.6897 |
| Opportunity cost 4% APY (500×12.08d + 1000×12.08d + 1000×5.96d) | 2.637730 | $0.2546 |
| Algorand tx fees (3 × 0.36 ALGO) | 1.080000 | $0.1043 |
| **Net before cross-chain fees** | **86.299282** | **$8.3308** |
| Funding/repatriation round-trip estimate (CEX 0.1% each way + ETH withdrawal ~$0.75 + $1 fixed) | — | $1.50 |
| addStakerMbr (stays in registry; recovered neither on withdraw nor on account close) | 0.074100 | $0.0072 |
| **Expected net now (projected at maturity)** | **~86.23 ALGO equiv.** | **$6.82** |

Sensitivity: if retail CEX fees are 0.6% each way (~$2.90) + $1 fixed, net falls
to ~$4.43 (<$5 threshold). Use a best-tier CEX or low-fee route; exact account
fees are UNVERIFIED. If a user already has ALGO/USDC on Algorand, cross-chain
cost is ~$0–$1 and net is ~$7.3–$8.3.

Optional target 17 (not in default package; WOOF token path UNVERIFIED):
+9.146066 ALGO gross = $0.8829; minus 0.36 ALGO tx fee ($0.0347), 0.1 ALGO
ASA opt-in MBR ($0.0097), ~0.052 ALGO opp ($0.005) ⇒ +$0.8335; total max with
optional 17 ≈ **$7.66**; capital 3,500 ALGO principal ≈ $337.87 + fees < $500.
Excluding unavailable target 10 (needs 33,333 ALGO ≈ $3,218 > budget).

## 5. Flashloan / loopability

- **No flashloan required** (capital is only ~$242, within budget). Algorand has
  no EVM atomic flashloan primitive; even if borrowing ALGO/USDC from a lending
  market, the position must stay staked across an epoch boundary (hours-days),
  so an atomic loan cannot repay. LP/receipt flashloan N/A (no tokenized stake
  receipt; stake is an account ledger entry). Collateralized/non-atomic borrowing
  would add interest and complexity for no benefit.
- **Not loopable:** each empty pool's surplus is a one-shot balance; after
  `epochBalanceUpdate` + withdraw the pool returns to MBR dust (~5.2253 ALGO) and
  yields no further reward. Three pools can be run in parallel (one position
  each), no repeat loops; `loopable=false`, `loops=0`. Binding constraint:
  empty-pool surplus + one-time minEntry capital; after capture, decay to zero.
  A copycat staking first dilutes the reward pro-rata; target 45/172/223 are
  unreachable due pool-selection; no recurring fee/reward stream.

## 6. Sibling / duplicate check

- Same protocol on other chains: Reti is Algorand-only (`algorandfoundation/reti`
  commit 588e5348); abandoned duplicate registry app 2714515461 has identical
  code but `init=false`, 0 boxes, 0 value; no other deployments found.
- Other empty pools in registry 2714516089: table in §2; accessible top five
  listed; unreachable/expired/over-budget siblings documented.
- Other EX dossiers/reports: grep across `extractables/` finds Reti only in
  EX-02 and README; no overlap with EX-01 tBTC; no prior report folders existed
  before this campaign packaging.
- Secondary stat-only bug (`removeFromStakerPoolSet` global `numStakers` not
  decremented; 9,743 vs sum validator state ~3,111) has no value path and is not
  needed for this exploit.
