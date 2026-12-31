# EX-125 — Klondike Finance — Ethereum mainnet

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T19:51:11Z / block 26,702,431 (hash `0x66cce4…0675c`)
**Dossier:** `extractables/conditional/EX-125-klondike-finance-checkhalve.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The deployed bytecode at `0xDE8fBa1447f7c29F31Bd4aa0b9b1b51Eb6348148` (8,272 B, codehash
`0x1bd1094d…f5bda0`, verified source matches) still has the `checkhalve` coupled-state bug: at
block **26,702,431** `periodFinish=1,795,546,787` (2026-11-24), `lastUpdateTime=1,792,954,823`
(2026-10-25), so `block.timestamp - periodFinish = 2,595,084 s` of stale window is open. A fresh
fork test at the pin reproduces `stake+getReward+withdraw` with A=S and pays **626.811332105869778633
KLON**, worth **3,796 sats WBTC = $1.837** at BTC $48,399; net for a pre-existing A=S LP holder after
~600k gas (~$0.10) is **$1.73**. But the operator has no LP tokens: there is no LP market or flashloan
source (the pool holds only staked LP S), and buying WBTC+KBTC incurs a 0.6% round-trip swap fee
(~$19.75 at A=S), while KBTC has **zero** liquidity at every major flashloan lender. An Aave V3
WBTC flashloan fork test **loses $19.57 before gas ($19.71 with gas)**. A $500-budget actor captures
only 97.99 KLON ($0.30) now, net **–$1.30** after acquisition/gas; even waiting 359.6 days to
exhaust the pool caps a $500 actor at $3.30 gross ($1.70 net) — below $5. **NO-GO.**

## 1. Dossier re-derivation against live state

- Chain: Ethereum mainnet. Fresh pin: block **26,702,431**, timestamp **1798141871**
  (`2026-12-24T19:51:11Z`), hash `0x66cce4ba5cbae99c69d26641884079dbf2507948f769c31082ce5b052510675c`,
  base fee **110,753,897 wei = 0.110754 gwei**. Dossier pin was block 26,694,212 (timestamp
  1,798,042,499).
- Pool `0xDE8fBa1447f7c29F31Bd4aa0b9b1b51Eb6348148`: live `eth_getCode` size **8,272 B**, keccak
  `0x1bd1094db6f14499e90e185187b1d1f3d295c72eaa07ddfbeb85009bf3f5bda0`, matching the dossier.
  Etherscan V2 verified source (`evidence/pool_src.txt`) confirms `WBTCKBTCLPTokenKlonPool` with
  modifiers `updateReward` (sets `lastUpdateTime = min(now, periodFinish)`) and `checkhalve`
  (`if (block.timestamp >= periodFinish) { initreward=initreward*decayRate/100; rewardRate=
  initreward/DURATION; periodFinish=block.timestamp+DURATION; }` but never resets
  `lastUpdateTime`), on `stake`, `withdraw`, and `getReward`.
- Live pool reads at block 26,702,431 (`evidence/raw_core.json`):
  - `totalSupply() S = 1,694,537,145,261` LP raw units
  - `periodFinish = 1,795,546,787`; `lastUpdateTime = 1,792,954,823`
  - `rewardRate = 644,101,264,396,703`; `initreward = 1,669,510,477,316,255,315,195`;
    `decayRate = 75`; `DURATION = 2,592,000`
  - `KLON.balanceOf(pool) = 15,007.988017631837903374 KLON` (unchanged)
  - owner() = `0x901f9da0bc4B6327a18322717D0f29A34dffECC0`, operator() = same 2-of-5 multisig
  - LP pair `0x1F3D61248EC81542889535595903078109707941` reserves: WBTC **61,782,505 sats**,
    KBTC **5,592,387,573,944,540,637 raw**; LP totalSupply **17,185,351,090,762**
  - KLON/WBTC exit pair `0x734e48A1FfEA1cdF4F5172210C322f3990d6D760`: reserves **79,227 sats
    WBTC / 12,416.455333883252767411 KLON** (last swap timestamp 1,781,806,511; unchanged)
  - also a dust KLON/WETH pair `0x36D849601feF67448EBFB1bF35aA2E93683d0136`: reserves
    58,138.194548429561354 KLON / **0.000135995977529333 WETH ≈ $0.21**, price $0.00000358/KLON
    (859× worse than WBTC pair; economically irrelevant)
- Fresh fork test at block 26,702,431 (`evidence/fork_tests.log`, source in
  `evidence/fork_tests/`): with live bytecode and `A=S`, `stake` triggers `checkhalve`
  (`rewardRateAfter=483,075,948,297,527`), `getReward` pays **626,811,332,105,869,778,633 raw
  (626.811332 KLON)**, `withdraw` returns all LP, swap to WBTC yields **3,796 sats**. Gas measured
  for stake+getReward+withdraw = **353,034**; full tx with approve+swap ~600k gas.
- Timing gate at fresh pin: latest checked block **26,702,666** (ts 1,798,144,715) still has
  `lastUpdateTime=1,792,954,823`, `periodFinish=1,795,546,787` — the stale window is still open,
  but remains first-caller-takes-all.
- Other state: `evidence/siblings_raw.json` and rerun `KlondikeOther` at the fresh pin (7/7 pass):
  old REN/WBTC reward pools are different bytecode without `checkhalve`; KXUSD pool codehash
  `0x3859…66 37` has no `checkhalve`; old boardroom/bond manager/emissions paths yield zero and are
  permissioned/no value.

### Dossier difference table

| Dossier claim | Live at block 26,702,431 | Difference / reconciliation |
|---|---|---|
| Pin block 26,694,212, BTC $46,659.94, ETH $1,501 | Pin 26,702,431, BTC $48,399, ETH $1,541.85 | Price/time moved ~1.15 days; unchanged verdict |
| `periodFinish=1795546787`, `lastUpdateTime=1792954823`, `S=1694537145261` | Identical | No post-expiry interaction; window open |
| Backdated accrual 1,205.618441 KLON at old pin | **1,253.622664 KLON** at fresh pin (elapsed 2,595,084 s × 483,075,948,297,527 /1e18) | +48.004 KLON because 99,372 s elapsed; new rate identical |
| A=S earned 602.809221 KLON → 3,657 sats = $1.706 | A=S earned **626.811332 KLON → 3,796 sats = $1.837** | +$0.13 from time + BTC price; at $48,399 |
| LP pair reserves WBTC 61,782,494 / KBTC 5,592,387,483,747,198,809; LP totalSupply 17,185,343,659,826 | WBTC **61,782,505** / KBTC **5,592,387,573,944,540,637**; LP totalSupply **17,185,351,090,762** | Small swaps/fees between blocks; reconciled exact |
| "Pool is Owned by Timelock" and operator is multisig | `owner()` is the **multisig 0x901f…ECC0 at both blocks** (not Timelock 0x2C5b…); `operator()` same | Dossier ownership statement wrong; exploit is permissionless so non-blocking |
| "Only KLON/WBTC exit pair" | Also dust KLON/WETH pair `0x36D8…0136` with $0.21 WETH; price 859× worse | Dossier omitted it; economically irrelevant to exit |
| "Buying 9.86% of KBTC reserve and selling back loses 2×~10% impact = hundreds USD" | Constant-product round-trip through same pool loses only swap fees (0.6%) + Aave 5 bps premium: fork A=S acquisition net loss **$19.57** (+$0.14 gas) | Dossier overstates slippage loss, but path is still a loss; verdict unchanged |
| Net ≈ +$1.20–$1.43 existing LP holder; max ≈ +$2.5 | A=S net **$1.73**; theoretical A→∞ at current accrual **$3.40** net; ceiling all 15,008 KLON pool **$20.96** gross but requires >$5.9k capital & ~360-day wait | Updated numbers; still <$5 now and budget-gated |
| "Only exit WBTC pair; max ~0.00079 WBTC" | Same WBTC pair untouched; max sale of entire 15,008 KLON pool yields 43,297 sats = 0.00043297 WBTC ≈ $20.96 | Confirmed cap |

## 2. Cross-chain funding and repatriation (ETH treasury)

The treasury and exploit are both on **Ethereum mainnet**, so no bridge is required
ETH→target or target→ETH. Gas is paid directly in ETH from the treasury. Profit is **WBTC**,
which can be swapped to WETH/ETH on the live Uniswap V2 WBTC/WETH pair
`0xBb2b8038a1640196FbE3e38816F3e67Cba72D940` (live WBTC balance **55.29903378 WBTC**,
`evidence/liquidity_raw.json`) via router `0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D` path
`[WBTC, WETH]`, 0.3% pool fee (at $1.84 profit, <$0.006 + gas), minutes; fallback CEX
(Binance/Coinbase WBTC deposit with ETH/USDT withdrawal) or WBTC→USDC pool. For $500 capital the
fixed exit/withdrawal overhead ($1–$5 CEX, ~$0.1 on-chain) exceeds the $0.30–$1.84 gross reward, so
repatriation costs materially erode/erase profit. Gas-token acquisition is direct: ETH is native
on Ethereum; no bridge or swap needed.

## 3. Private mempool / front-running

EVM private route: **Flashbots Protect** (`REDACTED`) or **MEV Blocker**
(`https://rpc.mevblocker.io`). Submit with
`forge script src/Exploit.s.sol:Exploit --broadcast --rpc-url "$BROADCAST_RPC_URL"` (or the
package `submit.sh` with `BROADCAST_RPC_URL` set to the private endpoint; env names only).
The transaction must be private because it is a **first-interaction race**: any pre-existing
LP holder can call `stake`/`getReward` first and consume the stale window, capturing the
backdated KLON for themselves and leaving the late attacker with zero. A public mempool is
suicidal; even with Flashbots, other searchers observing `lastUpdateTime`/`periodFinish` state
could submit their own private bundle. Copycats must already hold LP tokens or buy KBTC
(expensive), which limits the set of competitors to existing LP holders (~46 holders per
dossier); still non-zero. Atomicity: once first tx lands, its own tx captures its share; a
front-run causes revert/no reward with only gas lost. No approval risk beyond LP/KLON approvals
inside the script transaction.

## 4. Flashloan feasibility

Exact hypotheses tested with numbers; raw lender balances in `evidence/liquidity_raw.json`,
fork tests in `evidence/fork_tests.log`.

1. **Atomic flashloan of the required asset** — Required capital is either LP tokens `0x1F3D…`
   or the pair WBTC 0.0609 + KBTC 0.5514 for A=S. Tested sources at pin:
   - **WBTC lenders exist**: Aave V3 Pool `0x87870Bca3F3fD6335C3F4ce8392D69350B4fA4E2`
     `FLASHLOAN_PREMIUM_TOTAL()=5` (5 bps); aWBTC balance **3,649,279,850,162 sats =
     36,492.79850162 WBTC** live liquidity; Balancer Vault `0xBA12…F2C8` holds **10.47392218
     WBTC**; Morpho `0xBBBB…FFCb` holds **6,588.71671472 WBTC**; Uniswap V2 WBTC/WETH pair holds
     **55.29903378 WBTC**. **Fork-tested Aave V3**: borrow 0.15 WBTC → buy KBTC (6.8M sats),
     mint A=S LP, stake/getReward/withdraw, burn LP, sell KBTC back, swap KLON→WBTC, repay
     15,007,500 sats. **Result: net loss 40,427 sats = $19.57**, gas 817,642 (~$0.14), total
     **–$19.71** (test `FlashAttack::test_flash_aave_wbtc_loss`). Economics: current KLON reward
     yield vs total LP value is $3.51 / $59,804 = **0.0059%**, while Uniswap V2 round-trip KBTC
     swap fee alone is **0.6%** and Aave premium 0.05% — two orders of magnitude larger.
   - **KBTC lenders**: Aave V3 has **no KBTC reserve** (`getReserveData(KBTC)` returns empty);
     Balancer Vault KBTC balance **0**; Morpho **0**; checked Uniswap V2/V3 WBTC-WETH pools **0**.
     No direct KBTC flashloan exists.
   - **LP token flashloan**: LP balances at Aave V3 aWBTC, Aave V2 aWBTC, Balancer Vault,
     Morpho, Uniswap V2/V3 WBTC-WETH are all **0**; the pool holds the staked S = 1,694,537,145,261 of
     total LP 17,185,351,090,762 (remaining LP held by external addresses, none offering
     flashloans; no ERC-3156 source). No ERC-3156/LP flash source exists; the Uniswap V2 pair cannot flash-mint
     its own LP without depositing both assets.
2. **Acquisition-only flashloan** — Borrowing WBTC to buy KBTC, mint LP, claim, unwind and burn
   LP returns only the 0.6% round-trip fee + 5 bps premium loss; fork-tested loss $19.57. At
   infinitesimal size the reward yield 0.0059% is still <0.6% swap fee; never profitable.
3. **LP/receipt/PT token flashloan** — no LP market/lender/PT token; balances zero as above. Not
   applicable.
4. **Flashloan + collateralized loop** — a leveraged/collateralized WBTC/KBTC loop must hold
   position across the trigger and repay borrow; current reward yield 0.0059% per total LP value
   vs Aave WBTC borrow/flash ≥0.05% and KBTC acquisition 0.6% — negative by >10×; waiting 360
   days to accrue the full KLON pool raises yield only to $20.96/$59,804 = 0.035%, still below
   the 0.6% KBTC swap fee (and far below variable borrow rates). No viable loop.
5. **Cross-chain / non-atomic variant** — Klondike is Ethereum-only; no other-chain pool/state.
   Non-atomic route is holding pre-acquired LP for ~330–360 days until pool accrual grows; for
   $500 capital max share is 7.82% of pool = 1,173 KLON = 6,820 sats = **$3.30 gross** ($1.70 net
   after $1.50 swap fee + gas), still below $5 and exposed to first-caller race for 330 days. For
   A=S ($5,896.91 capital, >$500) wait yields at most ~50% of $20.96 = ~$10.5 gross over 330 days
   (and can be front-run at any interaction).
   Even a hypothetical zero-fee unlimited LP flashloan only moves the attacker from A=S to A→∞ and caps
   current-state net at **$3.40** (<$5), so an unverified LP lender could not flip the verdict.
   **Final determination: impossible profitably.** KBTC/source unavailable, round-trip and
   premium exceed reward; only pre-existing LP holders can profit ~$1.73 (A=S) — not our operator.
   `flashloan_feasible=false`, `flashloan_provider=""`, `flashloan_fee_usd=0` (no feasible path).

## 5. Minimum capital and loopability

- Operator with $500 budget: cannot acquire LP without buying KBTC; with $500, A = **143,680,065,135**
  LP raw (8.48% of S; 0.84% total LP). At current pin it captures 97.99 KLON → **618 sats WBTC =
  $0.299**; acquisition swap fee ~$1.50 + gas ~$0.10 → **net –$1.30**. Even waiting to exhaust
  the entire 15,007.99 KLON pool, share 7.82% → 1,173.07 KLON → 6,820 sats = **$3.30 gross / $1.70
  net** (<$5).
- Minimum capital for meaningful A=S extraction: LP value = 9.860358% of pair reserves
  ($59,804.23) = **$5,896.91** (0.0609 WBTC + 0.5514 KBTC at BTC $48,399, KBTC implied
  $5,346.93). Shortfall vs $500 = **$5,396.91** (11.8× budget). This alone exceeds budget even
  before the ~$19.75 swap fee.
- Existing pre-staked LP holder (zero acquisition cost): A=S gross $1.837 – gas $0.102 = **$1.73**;
  theoretical A→∞ max at current accrual = 7,245 sats = **$3.51 gross / $3.40 net**; still <$5.
- Loopability: **not loopable / loops=0.** The first interaction consumes the stale window and
  resets `lastUpdateTime`; the attack pays once per expired period, decay rate 75% per 30-day
  period, and reward token balance is 15,007.99 KLON. Profit per loop at current state $1.73
  (existing holder) decays; stop condition when gross < gas or pool KLON < reward. No capital
  loop fits $500, and buying KBTC round-trip never breaks even.

## 6. Maximum profit and siblings

- Optimized size at current state: exit is capped by the only real KLON/WBTC pool: 79,227 sats
  WBTC ≈ $38.34 quote reserve and 12,416.455 KLON. Selling all accrued 1,253.62 KLON yields
  **7,245 sats = $3.51** (upper bound at A→∞; requires effectively unlimited pre-held LP). A=S
  yields 626.81 KLON → 3,796 sats = **$1.837** ($1.73 net). Real buyer from treasury = $0
  (acquisition loses money). Global cap if the whole 15,007.99 KLON pool were accrued: 43,297
  sats = $20.96 gross.
- Arithmetic shown in `evidence/calculations.json`; swap output formula uses Uniswap V2
  `amountIn*997*reserveOut/(reserveIn*1000+amountIn*997)` matched exactly by foundry test
  (3,796 sats).

Sibling table:

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| WBTC-KBTC LP KlonPool (target) | Ethereum | `0xDE8f…8148` | LP pair $59,804; reward bal 15,007.99 KLON | current $1.73 net A=S / $3.40 net A→∞; $20.96 all-pool cap | Bug live; capital+timing gated; <$5 | `raw_core.json`, `fork_tests.log` |
| KLON/WBTC exit pair | Ethereum | `0x734e…D760` | 79,227 sats WBTC ($38.34) / 12,416.455 KLON | caps total KLON exit | Live; shallow; sole real exit | `raw_core.json` |
| KLON/WETH dust pair | Ethereum | `0x36D849…0136` | 0.000136 WETH ($0.21) / 58,138 KLON | ~$0.004 at current size; price 859× worse | Live but irrelevant | `liquidity_raw.json` |
| Old REN/WBTC reward pools | Ethereum | `0x4110…E0DA`, `0xa705…5De3` | historical balances only | 0 (different bytecode, no checkhalve) | Not vulnerable | `siblings_raw.json`, `KlondikeOther` pass |
| KXUSD RewardsPool | Ethereum | `0xE301…8692` | 84.77 DAI owner-only; period 2021 | 0 (codehash 0x3859, no checkhalve) | Roundtrip test zero | `KlondikeOther` pass |
| Old KBTC/KLON Boardroom | Ethereum | `0x869…`, `0xC350…` | old unclaimed tokens | 0 fresh stake; permissioned recovery | Not extractable | `KlondikeOther` pass |
| BondManager / StabFund / Emissions | Ethereum | `0xBD75…`, `0x5828…`, `0xcc12…` | 0 synthetic / gated traders / no rebase | 0 | Gated/zero | `KlondikeOther` pass |
| Klondike on other chains | — | none found | — | 0 | No deployment | Dossier address map |

Duplicate/overlap: `pocs/INDEX.csv` contains only EX-125 for Klondike; `grep` of
EX-01…EX-83 reports finds no other Klondike report. No cross-dossier overlap.

## 7. Timing, locks and maturity

- Gate: `block.timestamp >= periodFinish` (already true since 2026-11-24T18:59:47Z) **and** being
  the first interaction (`stake`/`withdraw`/`getReward`) after expiry; permissionless, cannot be
  manufactured earlier since `periodFinish` is fixed and already past. Current elapsed 2,595,084 s
  (30.04 days). First caller consumes it; no victim/admin action needed.
- Locks >24h: current exploit has no lock (atomic sequence); waiting for larger accrual would
  lock capital for ~329.5 more days to exhaust the pool (full pool accrual at 2027-11-19T08:52:20Z,
  359.58 days after periodFinish) and is uneconomic/race-exposed; no way to shorten except claim
  now. Maturity for the actionable path = 0 days.
- Calendar: T0 (now, window open) → private submit `stake(A)+getReward+withdraw+swap` in one tx →
  immediate WBTC exit via Uniswap V2 → ETH/WETH repatriation (same chain). If waiting: T0+329.5d
  theoretical pool exhaustion, but reward share capped and front-run risk; not recommended.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: stale `lastUpdateTime` bug with no reset; `checkStart`/decay math verified | H (live) | M | Preflight reads periodFinish/lastUpdateTime; pinned codehash check | Bug remains until team resets/patch |
| Market/liquidity: KLON exit pair only $38 WBTC; price impact at size | H | M | Size to small A; simulate exact output; cap at 3,796 sats for A=S | Exit can worsen if KLON sold by others |
| Capital gate: no permissionless LP; min A=S $5,897; $500 buyer pays ~0.6% swap fee | H | H | Do not acquire from treasury; only pre-held LP makes sense | Decisive blocker; net negative for $500 |
| Execution: multi-call sequence / nonce / revert / gas spike | M | L | Preflight fork; private bundle; 600k gas; base fee 0.11 gwei | Gas loss ~$0.10 |
| MEV/front-running: existing LP holder steals window first | H | H | Flashbots Protect/MEV Blocker private submission; atomic tx; monitor state | Race cannot be eliminated; window open now |
| Flashloan: KBTC lender zero; WBTC-only path loses 0.6%+5bp | H (unprofitable) | M | Skip flashloan; exact lender balance reads + fork loss | No feasible flash source |
| Token behavior: standard ERC20 KLON (no fee-on-transfer) verified source; WBTC standard | L | L | Use exact reserves; verify balances | None observed |
| Counterparty/admin: owner=operator=2-of-5 multisig can `withdrawReward`/`setDecayRate`/`notifyRewardAmount` | M | M | Monitor owner/operator events; exploit permissionless path | Admin can consume/reset window or pause rewards |
| Bridge/regulatory: none needed on Ethereum; CEX off-ramp KYC for $1.84 uneconomic | M | L | Use on-chain Uniswap V2 WBTC→WETH; no bridge | Fixed exit cost erases profit |
| Upgradeability: no proxy (codehash fixed); pool immutable bytecode | L | L | Confirm codehash at execution | None |

Worst-case loss: flat attempt = ~$0.10 gas (abort/front-run), no principal at risk if caller
already holds LP. If a $500 actor buys WBTC+KBTC and round-trips, loss ~$1.50 swap fee + $0.10 gas
≈ **–$1.60** before reward; even best-case pool-exhaustion wait net ~$1.70 after 330 days. No
bridge or lock exposure in actionable path.

## 9. Execution package

- `broadcast/src/Exploit.s.sol` — Foundry script: preflight reads (`periodFinish`,
  `lastUpdateTime`, `KLON` balance, sender LP balance), `stake(bal)` → `getReward()` →
  `withdraw(bal)` → KLON→WBTC swap; `vm.startBroadcast` reads `PRIVATE_KEY` from env, else
  `ATTACKER_ADDRESS` for read-only simulation. Aborts if stale window closed, reward empty, or
  sender has no LP.
- `broadcast/foundry.toml`, vendored `broadcast/lib/forge-std/` (not listed in verdict.files).
- `broadcast/run.sh` — default dry-run fork simulation; `broadcast` requires `CONFIRM_BROADCAST=YES`
  and `PRIVATE_KEY`; uses `RPC_URL` env and `BROADCAST_RPC_URL` private endpoint.
- `broadcast/submit.sh` — guarded broadcast wrapper.
- `broadcast/unsigned_tx.json` — unsigned stake-step transaction template (stake amount A=S).
- `broadcast/README.md` — commands, env names, expected output, abort conditions, explorer link.
- Exact dry-run command:
  `RPC_URL=<mainnet archive> ATTACKER_ADDRESS=0x2154C5E1f6D8165e0eCBeafD82176585C1c3d606 ./run.sh`
  (audit demo address holding LP; do not use as real key). Real broadcast:
  `CONFIRM_BROADCAST=YES PRIVATE_KEY=<env> RPC_URL=<archive> BROADCAST_RPC_URL=REDACTED ./run.sh broadcast`.
- Preflight/expected output: block timestamp > periodFinish, lastUpdateTime < periodFinish,
  KLON pool >0, LP balance >0; log `rewardRate_after_stake=483075948297527`; for A=S `klon_gained≈626.8e18` and
  `wbtc_balance_after` increases ~3,796 sats (default demo whale 0x2154… holds 2.513e12 LP →
  `klon_gained≈749.9e18`, +4,499 sats). Abort on any failed check; simulation evidence
  `evidence/fork_tests.log`.
- Private mempool command: `forge script src/Exploit.s.sol:Exploit --broadcast --rpc-url "$BROADCAST_RPC_URL"`
  with Flashbots Protect/MEV Blocker endpoint.
- Rollback/exit: all calls are separate transactions if broadcast script sends sequentially; if
  stake succeeds and later calls fail, LP remains recoverable via `withdraw(balance)` (but stale
  window already consumed; reward could be claimed by calling `getReward` after the same stale
  state if not yet reset? Once stake triggers reset, earned accrues to staker and can be claimed;
  if swap fails, hold KLON and sell later; principal LP not lost). If front-run before stake, tx
  reverts or earns 0; only gas lost.

## 10. Verdict and reasoning

**NO-GO / no_go.** Decisive verified blockers:
1. **No permissionless capital route**: no LP market or flashloan source exists (pool holds only staked LP S); minimum
   A=S acquisition costs **$5,896.91** (> $500 by $5,396.91) and buying KBTC incurs 0.6%
   round-trip fee. $500 budget capture is 97.99 KLON = $0.299, net **–$1.30**.
2. **Profit below $5 even for pre-held LP**: current A=S existing-holder net **$1.73**; absolute
   theoretical A→∞ current-state max **$3.40 net** ($3.51 gross), below the $5 GO threshold. Even
   waiting 359.6 days to exhaust the pool caps a $500 actor at **$1.70 net** after fees/gas.
3. **No viable flashloan**: KBTC lender liquidity is zero at every checked protocol; Aave V3
   WBTC-only flashloan fork test **loses $19.71** total and current reward yield (0.0059% of LP
   value) is <1/10th the 0.6% round-trip swap fee.
4. **First-caller timing race**: window is open but any existing LP holder can consume it;
   private mempool helps but cannot guarantee first inclusion.
Expected net now for our operator = **$0**; max/useful = **$3.40** theoretical (pre-existing LP);
min capital = **$5,896.91** (A=S, >$500). `loopable=false`, `loops=0`, `maturity_days=0`.
What would flip the verdict: a deeper KLON exit market (≥~3× current price/depth) or reward
accrual ≥15× current with guaranteed first-interaction execution while the operator already
holds LP; or a zero-fee dual-asset WBTC+KBTC flash source plus >$5 exit (none exists). For a
permissionless operator from the ETH treasury, the acquisition cost alone dominates.

## 11. Evidence index

- `evidence/raw_core.json` — raw JSON-RPC batch at block 26,702,431: block header, code, pool
  getters, LP/KLON pair reserves and balances (all exact hex results).
- `evidence/liquidity_raw.json` — lender WBTC/KBTC/KLON/LP balances, Aave V3 reserve reads,
  Uniswap V2/V3/Sushi/Shiba pair checks for KLON pairs, pair reserves.
- `evidence/siblings_raw.json` — old Klondike pools live state/codehashes at pin.
- `evidence/fork_tests.log` — forge 1.10.1 fork tests at block 26,702,431: `FreshCheck`
  (state + exploit A=S 626.811332 KLON → 3,796 sats), `FlashAttack` (Aave V3 0.15 WBTC flashloan
  net loss 40,427 sats, gas 817,642), `KlondikeOther` 7/7 pass at fresh pin.
- `evidence/fork_tests/FreshCheck.t.sol`, `FlashTest.t.sol`, `KlondikeOther.t.sol` — exact
  harness sources.
- `evidence/pool_src.txt` — Etherscan V2 verified source for pool 0xDE8f… (no key stored).
- `evidence/prices.json` — CoinGecko ETH/BTC/SUI prices at check time.
- `evidence/calculations.json` — every arithmetic step, loan/repay math, exit impact, budget caps.
- `evidence/README.md` — reproduction commands and pin notes.
- **UNVERIFIED:** any LP-token flashloan source beyond the checked major lenders (Aave V3/V2,
  Balancer Vault, Morpho, Uni V2/V3 all 0) and CEX off-ramp timing/fees; both are non-blocking
  because even a zero-fee LP flashloan caps at $3.40 net (<$5). No keys or key-bearing URLs in files.
