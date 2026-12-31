# EX-433 — SoarPLS — PulseChain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-31T00:12:35Z / PulseChain block 28,443,022 (hash `0xdd647d53f9e2c2c869f3a2d6fa58e8799f2b080ff56d20c9f39a0a09f05971ba`)
**Dossier:** `extractables/conditional/EX-433-soarpls-roi-pool-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

SoarPLS is an unverified, abandoned 2023 ROI contract holding **35,195.57851171875 PLS** at fresh pin.
The dossier mechanism is real: a zero-value `invest` seeds a referrer, a plan2 deposit `X* = pool/2.898 =
12,144.7821 PLS` pays 28% fees, and 30 withdrawals over 201 days (7-day cutoff, 5-day cooldown) extract a
maximum gross **31,707.597 PLS**. Re-executed against deployed bytecode on a fresh fork at block 28,443,022.
But the entire pool is only **$0.1678** at live WPLS $4.7677e-6 — the optimized net after gas is
**+$0.1155** (at 2× pin basefee), ~43× below the **$5** floor, and it locks capital for 201 days while the
owner EOA can drain everything at any moment via `getAll()`. **NO-GO.**

## 1. Dossier re-derivation against live state

- Chain id 369 (PulseChain); target `0xb29201EBB420b28Bb43052Ad58C23F43d6899F51`. Fresh pin
  **28,443,022** timestamp **1798675955 (2026-12-31T00:12:35Z)**, basefee **873,980,472,898,919 wei/gas**,
  gas limit 44,956,056 (raw RPC in `evidence/raw_pin_state.json`). Dossier pin was 28,442,445.
- Deployed code: **9,726 bytes**, keccak **`0xb378d31d2748363354acaf9c6bd66486e89a2080d22c99749ddf35a14fb06707`**
  — identical to dossier. Source remains **unverified** (PulseScan/Sourcify null; IPFS metadata gateways blocked),
  so behavior was re-derived by executing the deployed bytecode on a fresh fork, not from source.
- Live state at pin: balance `35195578511718750000000` wei = **35,195.57851171875 PLS**; slot0 `PROJECT_FEE=1000`
  (10%), slot1 `INVEST_FEE=1800` (18%), slot2 `REFERRAL_PERCENT=200` (2%), slot3 `SUSTAINABILITY_TAX=1000` (10%),
  slot4 `CUTOFF_STEP=604800` (7d), slot5 `WITHDRAW_COOLDOWN=432000` (5d), slot6 `MAX_WITHDRAW=1e29`,
  slot11 `totalInvested=132,770 PLS`, slot13 `totalInvestorCount=10`, slot16 owner
  `0x1Ea19EEF3d343BdD41295Fa51cEde4afDEA91769` (nonce 8, 66,510.51 PLS), slot17 fee receiver
  `0x9Db7e2BFe12AB0aa5F967dc32c5e8896e7Dc7739`, slot18 `startTime=1684619475` (2023-05-20).
- Plans via `getPlanInfo`: plan0 90d/150bps, plan1 150d/175bps, **plan2 200d/200bps (2%/day, 400% gross)**;
  all active. `invest(address,uint8)` has no min/max check in deployed code: a 12,144.78 PLS deposit into
  plan2 succeeds even though the stored plan2 `max` field is 16.935 PLS, and `invest(address(0),0)` with
  `msg.value=0` succeeds (both verified in fork test).
- Bug path confirmed live: `invest` pays 10% + 18% fees, credits 2% referral bonus; `withdraw` accrues
  `amount*200/10000` per day capped at `min(now, cutoff)` where `cutoff=now+604800` resets on every withdraw,
  pays `0.9*totalAmount` (10% tax remains in contract), and `WITHDRAW_COOLDOWN=5d < CUTOFF_STEP=7d` lets a
  weekly caller keep accruing continuously to the 200-day finish.
- No logs on the target between dossier pin 28,442,445 and fresh pin 28,443,022 (`eth_getLogs` = `[]`);
  no owner action, no upgrade/proxy (no delegatecall/proxy in bytecode), no pause. Dossier state still live.

| Dossier claim (pin 28,442,445) | Live at 28,443,022 | Difference |
|---|---|---|
| balance 35,195.57851171875 PLS | same | none |
| codehash `0xb378d31d...6707` | same | none |
| params/plans/totalInvested | same | none |
| basefee 1,926,924,204,164,848 wei/gas | 873,980,472,898,919 | 54.7% lower; gas cheaper |
| PLS $0.000004693–$0.000005325 | $0.000004768 (DefiLlama) / $0.000004852 (PulseX) | ~7% lower than dossier DefiLlama mark |
| net after gas ~$0.1165–$0.1322 | $0.1155 net after 2× basefee + 0.29% swap | same order; still <$5 |
| "29 withdrawals / 31 txs" | 30 withdrawals + 2 invests = **32 txs** | +21k intrinsic; +$0.00025 cost |

Dossier error: transaction count was off by one (32 not 31); no material impact. Profit arithmetic
(31,707.597 PLS gross) is **correct** and independently reproduced.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → PulseChain:** official PulseChain Bridge (`https://bridge.pulsechain.com`, OmniBridge/AMB):
  Ethereum token mediator `0x1715a3E4A142d8b698131108995174F37aEBA10D` (locks ETH/WETH/ERC20) → Ethereum AMB
  `0xd0764FAe29E0a6a96fF685f71CfC685456D5636c` → 65 Ethereum blocks (~13 min) + 5-of-8 validator signatures
  → PulseChain mediator `0x4fD0aaa7506f3d9cB8274bdB946Ec42A1b8751Ef` mints bridged asset. Protocol fee **0%**
  in this direction (verified 2026-10-17, cryptospecting.com bridge analysis); user pays Ethereum gas.
  For native gas PLS: bridge WPLS via PLS mediator `0xe20e337DB2a00b1C37139c873B92a0AAd3F468bF` ↔ home
  `0x0e18d0d556b652794EF12Bf68B2dC857EF5f3996`, or bridge WETH/USDC and swap on PulseX to WPLS/PLS.
  Fallback: ChangeNOW/SimpleSwap fixed-rate or a CEX supporting PLS; all have fixed costs > $0.15.
- **PulseChain → ETH:** wrap PLS→WPLS; sell to USDC/DAI/USDT on PulseX deep pairs (`USDC/WPLS`
  `0x6753560538ECa67617A9Ce605178F788bE7E524E` reserves 315,652.37 USDC / 65,139,556,104 WPLS, ~$632k
  liquidity, ~$795k 24h volume; 0.29% swap), then bridge bridged USDC back via PulseChain mediator (0.30%
  fee) + 65 PulseChain blocks (~11 min) + 5/8 signatures + **Ethereum claim gas** (~100-200k gas ≈
  $0.04-0.08 at 0.23 gwei). **Net repatriated value after fixed ETH claim gas and 0.30% bridge fee is
  ≤ $0** on a $0.15 profit. Exit liquidity itself is deep; the blocker is that the asset value is tiny.
- **Gas-token acquisition:** PLS needed for 32 txs ≈ 3,705–7,409 PLS ($0.018–$0.035 at live price). Bridging
  or CEX-withdrawing enough PLS to cover that costs more in fixed fees/gas than the entire extractable value.

## 3. Private mempool / front-running

PulseChain is an EVM PoS chain but has **no Flashbots Protect / MEV Blocker / bloXroute private relay**
found for chain 369 (MetaMask/Flashbots Protect supports Ethereum and some L2s, not PulseChain). Route:
submit directly to a trusted PulseChain RPC/validator or own node with tight gas; run `--dry-run` immediately
before. Copycat analysis: calldata is trivial (`invest(address,uint8)`, `withdraw()`); a copycat could
replicate the strategy, but the prize is capped at ~$0.15 and requires a 201-day lock and a second account,
so economic copycat risk is negligible. The real adversary is the **owner EOA**, which can call `getAll()`
at any block (owner nonce still 8, no events since dossier pin, but single-key risk remains).

## 4. Flashloan feasibility

Tested all five hypotheses (exact checks in `evidence/flashloan_checks.json`, raw pin state in `evidence/raw_pin_state.json`):

1. **Atomic flashloan of required asset:** Native PLS has no lender; canonical Aave V3 PoolAddressProvider
   `0xa97684ead0e402dC232d5A977953DF7ECBaB3CDb` has no code on PulseChain. Balancer V2 Vault
   `0xBA12222222228d8Ba445958a75a0704d566BF2C8` exists with **identical bytecode** to Ethereum
   (`0x9eb70db2...4e66`), flash-loan fee **0** (`getProtocolFeeCollector` fee percentage = 0), but its
   **WPLS balance at pin is only 93.2785 WPLS** — short of the 12,144.78 WPLS required by **12,051.50 WPLS**.
   PulseX V2 WPLS/USDC pair could flash-swap enough WPLS (huge reserves), but **atomic repayment is
   impossible**: rewards accrue only over time (2%/day; 5-day cooldown; 7-day cutoff) and one 7-day cycle
   returns only 12.6% of X after tax vs 28% upfront fees (net −15.4% of X). A same-tx/next-block flash swap
   cannot be repaid; the full drain takes 201 days.
2. **Acquisition-only flashloan:** borrowing 12,144.78 WPLS to buy/fund the deposit still cannot be repaid
   atomically; no balance exists until day ~56 break-even and day 201 for full exit. Non-atomic debt would
   require collateral and 201 days; own capital is **$0.0579**.
3. **LP/receipt/PT token flashloan:** none exists — deposits are internal non-transferable accounting
   entries (`deposits[user]`, checkpoint/cutoff) with no ERC20 receipt or LP/PT token. Not applicable.
4. **Flashloan + collateralized loop:** no lending market lists SoarPLS deposits or any claim token;
   loop impossible for the same time/accrual reason.
5. **Cross-chain / non-atomic substitute:** no atomic path; best (and only) funding is own capital
   12,144.78 PLS (+ ~3,705–7,409 PLS gas), all-in **≈ $0.09** excluding bridge, far under the $500 budget.
   Flashloans do not improve economics (fee 0 would still require atomic repayment that cannot happen).

**Final determination: impossible atomically (time/cooldown-gated); unnecessary (principal is dust,
$0.058). `flashloan_feasible=false`, `flashloan_provider=none feasible`, `flashloan_fee_usd=0`.**

## 5. Minimum capital and loopability

- Minimum capital at optimal size: principal `X* = balance/2.898 = 12,144.7821 PLS` ≈ **$0.05790**;
  gas for 32 txs ≈ 3,564,705 measured EVM units + 672,000 intrinsic + ~2,000 calldata = **4,238,705 gas**;
  at pin basefee = **3,704.55 PLS ($0.01766)**; at 2× basefee = **7,409.09 PLS ($0.03532)**. All-in excl.
  bridge ≈ **$0.0932** — fits the $500 budget trivially. Fixed bridge/CEX funding costs exceed this and dwarf
  the profit, which is why realizable value at ETH treasury is ≤ $0.
- **Loopability:** false. The extraction is a one-shot drain of a finite pool; after the 201-day sequence
  the contract retains only **87.443 PLS** (the 10% tax withheld on the final withdrawal = $0.0004).
  Larger deposits reduce profit (each extra PLS loses 28% fee); smaller deposits get proportionally less.
  There is no repeatable stream and no way to redeploy the same capital into a second positive pool.
- **Cumulative profit curve (for X = 12,144.78 PLS):** weekly net withdrawal = 12.6% of X. Cumulative
  payouts cross the deposit at **week 8 (56 days)** (100.8% of X), but at that point net cash profit is
  +0.8% of X = **97.16 PLS ($0.00046)**, far below the gas already spent; the strategy only becomes
  meaningfully positive near the finish: at week 28 (day 196) cumulative net ≈ 3.528X and final day-201
  withdrawal (4 days accrual, 90% net) brings total net to 3.5928X + referral 0.018X = 3.6108X, i.e.
  gross profit **2.6108X = 31,707.597 PLS ($0.1512)**. **It never reaches $5 at any date** — hard ceiling
  is the pool's **$0.1678**. Owner can rug before maturity.

## 6. Maximum profit and siblings

- Optimal deposit maximizes `profit = 2.6108X` subject to `3.618X ≤ P0 + 0.72X`; optimum at
  `X* = P0/(3.618−0.72) = P0/2.898 = 12,144.7821 PLS`. Max gross = `2.6108 X* = 31,707.597 PLS`
  = **$0.15117** at $4.7677e-6 (or $0.15385 at DexScreener $4.852e-6). Contract after deposit
  `43,939.8201 PLS`; total payouts `43,852.377 PLS` (30 withdrawals); dust left `87.443 PLS`.
  Hard ceiling even if fees/gas were zero: full pool **35,195.5785 PLS = $0.16780**.
- Optimized net now (expected): 31,707.597 − 7,409.09 gas (2× basefee) = 24,298.51 PLS; after 0.29%
  PulseX swap fee = 24,228.04 PLS = **$0.11551**. At 1× basefee before swap = $0.13351 (max net).
- **Sibling table:**

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| SoarPLS target | PulseChain | `0xb29201EBB420b28Bb43052Ad58C23F43d6899F51` | 35,195.58 PLS ($0.168) | 31,707.60 PLS ($0.151) gross | live, NO-GO (<$5) | fork + raw state |
| Byte-identical dead clone | PulseChain | `0x9A5bdEc6230796Ef6757A68e8753A2a28fCd1E0e` | 0 PLS | 0 | not extractable | fresh balance 0, codehash `0xe854c9...` |
| Auxiliary contract | PulseChain | `0x00361383eA1D79ddeb9339f1cB4E8B75aa385a6b` | ~1 wei dust | 0 | not SoarPLS family | 2,760-byte `getAll` helper |
| Other chains | — | none | — | 0 | DefiLlama only Pulse | dossier recon / DefiLlama id 3186 |

- Overlap check: `pocs/INDEX.csv` has only EX-433 for SoarPLS; no prior EX-01..EX-416 report covers
  `0xb29201EBB...` or SoarPLS. Other ROI-miner/ponzi findings are distinct
  contracts/chains — not duplicates, no double count.

## 7. Timing, locks and maturity

- Gate: none permissionless to manufacture; accrual is block-timestamp based. Plan2 finish = `start + 200
  days`; because cutoff is reset on each withdraw and cooldown is 5d < cutoff 7d, schedule is: T0 seed +
  invest; T0+7,14,…,196d (28 B withdrawals, A withdraws bonus at day 7); final B withdrawal at **T0+201
  days** (day-201 is after finish day 200 and 5-day cooldown from day 196). For execution starting
  2026-12-31T00:12Z, maturity/exit ≈ **2027-07-20** (201 days), capital locked/working for the whole period.
- Ways to shorten: none. A single 7-day withdrawal loses money (12.6% of X vs 28% fee); no receipt
  token/secondary market; no borrow market; `withdraw` requires `totalAmount>0` and cooldown; early exit
  forfeits principal. Dated calendar: T0 2026-12-31 → weekly withdrawals through 2027-07-14 → final
  2027-07-20 → DEX swap / bridge (2027-07-20, +13 min bridge + ETH claim). Profit $0.12 at maturity,
  never >$0.17.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: unverified bytecode, hidden guard/revert, pause/upgrade | L | H | codehash unchanged and full exploit reproduced on fresh fork; no proxy; preflight aborts on codehash/param change | source unverified |
| Owner/admin rug: single EOA `getAll()`/`CHANGE_OWNERSHIP` can drain at any block | H over 201d | H | owner nonce 8/no logs since dossier pin; abort if nonce changes | **unavoidable; owner can take all 35,195 PLS** |
| Market: PLS price collapse / depeg of paired USDC | M | M | deep PulseX WPLS/USDC pool ($632k); price only moves value $0.15 | value already <$0.17 |
| Execution: 32 txs over 201 days, missed weekly window resets cutoff | M | M | script/runbook; withdraw every 7 days; abort if missed | missed cycle extends time |
| MEV/front-run: copycat replicates deposit/withdraw | L | L | no private relay on PulseChain; prize $0.15 < gas/time; submit trusted RPC/own node | owner rug dominates |
| Bridge/funding: 5/8 validators + single-key admins; fixed claim gas > profit | H for repat economics | M | 0% in, 0.30% out; but ETH claim gas $0.04-0.08 + 0.30% exceeds $0.15 | value stuck on PulseChain/uneconomic |
| Regulatory/legal: unverified ROI/Ponzi-like contract; small value | L | L | non-custodial interaction, no KYC on-chain | none material |
| Counterparty/token behavior: native PLS no token freeze/blacklist | L | L | native gas token, deep exit | none |

**Worst-case loss:** entire 12,144.78 PLS deposit (owner rug or missed schedule) + gas ≈ **$0.093**
(plus any bridge/funding cost), not only upside. Upside is at most **$0.168** (pool TVL).

## 9. Execution package

Files in `broadcast/`: `README.md`, `run.sh` (guarded, dry-run default), `submit.sh`, `SoarPlsDrain.s.sol`
(self-contained Foundry script, no keys), `unsigned_txs.json` (unsigned calldata templates), `foundry.toml`.
- Preview (no key): `export RPC_URL=<PulseChain RPC>; ./run.sh --dry-run` → logs balance, optimal X, params.
  Verified output saved in `evidence/broadcast_dryrun.log`.
- Broadcast (NOT recommended, NO-GO): requires `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY`, `STAGE=seed|invest|withdraw`,
  optional `REFERRER`, `INVEST_WEI`; uses `PRIVATE_RPC_URL` if set else `RPC_URL`. No key literal in files.
- Preflight/abort: abort on balance/codehash/params changes, owner nonce change, or `INVEST_WEI > X*`.
- Private-mempool route: none on PulseChain; submit to trusted RPC/own node; low value not copy-attractive.
- Rollback/exit: no rollback; funds locked until cooldown + plan finish; if owner rugs, lose deposit.
  Exit: at day 201 swap PLS→WPLS→USDC on PulseX, bridge back (0.30%) if economically rational (it is not).

## 10. Verdict and reasoning

**NO-GO / no_go.** Decisive verified blockers: (1) the entire pool is **35,195.5785 PLS ≈ $0.1678** —
even a zero-cost, zero-gas complete drain cannot reach the **$5** floor; the optimized executed profit is
**+$0.1155 net**; (2) 201-day lock with a single-key owner who can `getAll()` at any time; (3) no
profitable atomic flashloan (PulseX flash swap cannot span 200 days; Balancer WPLS balance 93.28 WPLS is
insufficient) and no exit path whose fixed bridge/claim costs are covered. What would flip the verdict:
PLS price ≥ ~$0.00015 (a ~31× move) with the same pool balance and gas, or the pool balance growing to
≥ ~$5/P-related size — neither present. Residual caveats: unverified source (behavior proven via fork);
bridge fee schedule from secondary verified source; no live bridge quote executed.

## 11. Evidence index

- `evidence/raw_pin_state.json` — raw JSON-RPC (block 28,443,022 header, code/balance/nonce/owner/fee
  receiver, slots 0-18, all getters, plans, Balancer Vault PFC + WPLS balance, PulseX pair reserves,
  `eth_getLogs` 28,442,445..28,443,022, gas price). Exact calls/results quoted in §1/§4/§6.
- `evidence/fresh_state_summary.json` — condensed fresh pin summary.
- `evidence/prices_liquidity.json` — DexScreener WPLS pairs (top 10, $632k USDC/WPLS pool) + DefiLlama price.
- `evidence/flashloan_checks.json` — H1–H5 hypotheses with exact balances/math.
- `evidence/bridge_routes.json` — bridge contracts/fees/routes ETH→PulseChain→ETH.
- `evidence/calculations.json` — exact mechanics, gas, prices, profit, break-even curve, capital.
- `evidence/reconciliation.json` — dossier-vs-live reconciliation and dossier errors.
- `evidence/siblings.json` — sibling/overlap checks.
- `evidence/fork_fresh_test.log` + `evidence/SoarPLSFresh.t.sol` — 4/4 fork tests PASS at block 28,443,022
  (state, drain 12,144.78 PLS over 201 days, single-cycle negative/no max check, weekly break-even curve).
- `evidence/broadcast_dryrun.log` — `./run.sh --dry-run` output at block 28,443,122.
- `evidence/UNVERIFIED.md` — exact unverified items (source, bridge quote, PulseX fee, private relay).
