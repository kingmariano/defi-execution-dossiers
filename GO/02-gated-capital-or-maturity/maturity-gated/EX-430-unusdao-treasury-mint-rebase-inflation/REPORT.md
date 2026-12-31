# EX-430 — UnusDao — BSC

**Verdict:** GO · **Category:** maturity_gated
**Confidence:** MEDIUM · **State checked at:** 2026-12-31T00:24:00Z / BSC block 142463071 (re-checked block 142465770, backlog 156)
**Dossier:** `extractables/executable_now/EX-430-unusdao-treasury-mint-rebase-inflation.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The bug is live and immutable at fresh pin **142463071** (2026-12-31T00:24:00Z): Treasury impl
`0x55A6…` lacks the `excessReserves` check, Distributor's `nextEpochBlock=140,975,789` is stale, and
a nested **Biswap + Pancake V2 UDO/BUSD flash-swap** (129,068.036516007 UDO, fee 260.979891334 UDO
≈ $0.027) can flash-stake into sUDO, clear the entire backlog, rebase twice, unstake, repay and
sell leftover UDO optimally for BUSD. At the current backlog (155 mints) gross is
**0.417435415323632309 BUSD**, on-chain net $0.30351, but after real ETH↔BSC funding/exit costs the
all-in **immediate net is −$0.2459** (<$5). Because each 9,600 blocks (~1.203 h) adds another
0.02%-of-supply mint if untouched, the backlog is time-accruing: fork-verified first all-in
**net ≥ $5 at N = 3,186 mints = block 171,551,789**, projected **2027-05-31T20:34Z** (151.84 days),
with gross $6.577168448707980067, gas $1.0098, entry $0.4016, exit $0.1652 → **net $5.00055**.
Max within BSC's 80m block gas limit at N=5,500 (block 193,766,189, ~2027-09-24) is **$6.8886 net**.
Minimum upfront capital **$1.90** (0.001 ETH→0.003378 BNB via LiFi/Relay + L1 gas), no lock.
**GO `maturity_gated`**; confidence MEDIUM because 151.8-day state persistence (no keeper clearing
backlog/owner upgrade/pool trade) and gas-price/bridge quotes are external risks.

## 1. Dossier re-derivation against live state

- **Chain / fresh pin:** BSC chain id **56**; fresh block **142,463,071** hash
  `0xede4c646c020d2914673bf00865745a8b54c44df9609df49455fa0e496430f81`, timestamp
  `1798676640` = **2026-12-31T00:24:00Z**; gasPrice **50,000,000 wei (0.05 gwei)**, baseFee 0,
  block gasLimit **80,000,000**, measured block interval **0.451 s** over recent blocks. Dossier
  pin 142,437,000 (`0xaffc69d1…faf0`, 2026-12-30T21:07:58Z). Re-check at block **142,465,770**
  (2026-12-31T01:24Z): `nextEpochBlock` still 140,975,789, pair reserves unchanged, backlog now
  156. Raw: `evidence/live_state_raw.json`, `live_state_decoded.json`, `extra_checks.json`.
- **Deployed code (unchanged vs dossier):**
  - UDO `0xB91Ec4…C9c8` 5,217 B keccak `0xdd296084…cb92`; sUDO `0x76D917…eD0` 5,937 B
    `0x695113b8…6aac`; Treasury proxy `0x01CDdb…2742` 2,141 B `0xfc1ea81d…3986` with EIP-1967 slot
    `0x3608…2bbc` = impl **0x55A615bc01Cf6BE93db8879fcC1d77953EdF5b35** (13,550 B keccak
    `0xb8d6ea47…2043`); old impl 0x70A4 (13,759 B `0x5a9fd3fc…19d7`);
    Staking proxy `0xC34AF…F2b2` impl **0xcd975a78…675e** (7,626 B `0xc337ffe2…bbbb`);
    Distributor proxy `0x9788E7…0573` impl **0x5cb93779…30a8** (4,717 B `0x8b3ac5ba…147f`).
  - Verified BiswapPair source at pair1 (`swapFee()=2` = 0.2%, `998/1000` adjusted formula);
    verified PancakePair source at pair2 (`25/10000` = 0.25%, `9975/10000`).
- **Bug path live:**
  1. `Distributor.info(0)=[rate 200, recipient Staking 0xC34A…]`, `epochLength=9600`,
     `nextEpochBlock=140,975,789`, `info(1)` reverts. `Treasury.isRewardManager(Distributor)=true`;
     `totalReserves=14,158,139,174,273`, `totalDebt=0`, `excessReserves()` reverts
     `SafeMath: subtraction overflow`; impl `0x55A6` `mintRewards` has no reserve check.
     At block 142,463,071: `(block − nextEpochBlock)/9600 + 1 = 155` successful mints; at dossier
     block 142,437,000 it was **153** (1 implicit inside `stake()→rebase()` + 152 explicit loop),
     matching dossier supply delta 159,169,961,393,672 = 0.02% compounding ×153 (dossier's wording
     "152 epochs" counted explicit loop only).
  2. `Staking`: `UDO()`=UDO, `sUDO()`=sUDO, `distributor()`=Distributor, `warmupPeriod=0`,
     `epoch=[9600, 937, 21,830,189, 1]`, `contractBalance=4,598,013,601,382,430` = UDO balance;
     `sUDO.circulatingSupply=4,598,013,601,382,429`; `UDO.totalSupply=5,122,973,727,010,890`;
     `UDO.balanceOf(Staking)=4,598,013,601,382,430`. `stake()` calls `rebase()` (consuming 1
     distribute), transfers UDO in / sUDO out; `rebase()` is public and can be called repeatedly
     (epoch.endBlock stale by ~12,566 calls); `unstake()` public.
  3. Pairs live: **Pair1 Biswap UDO/BUSD `0x1f9e3432…6e69`**: token0 UDO, token1 BUSD, reserves
     **124,435.928772493 UDO / 12.891673414670088427 BUSD**; **Pair2 Pancake V2 UDO/BUSD
     `0x364952dC…8643`**: token0 UDO, token1 BUSD, reserves **4,632.107743516 UDO /
     0.536739577744353379 BUSD**. WBNB/BUSD `0x58F876…` 7,687.279874742942301686 WBNB /
     3,572,439.74218549268519997 BUSD → BNB **$464.7209**.
- **Fork proof (`evidence/fork_test_scenarios.log`, `UnusDaoForkTest.t.sol`):** at roll block
  142,463,071 (N=155): nested swap borrows 129,068.036516007 UDO, clears 154 loop +1 stake
  distribute = 155 mints, leftover 4,142.685122305 UDO → **0.417435415323632309 BUSD**,
  gas 4,773,012; N=3185 block 171,542,189 → 6.575741278252271241 BUSD; **N=3186** block
  171,551,789 → **6.577168448707980067 BUSD**, gas 43,320,414; N=5500 block 193,766,189 →
  **9.180584159403349148 BUSD**, gas 72,764,454 (<80m); udo_left=0 all.
- **Dossier difference table:**

| Dossier claim | Live observation at fresh pin | Difference / correction |
|---|---|---|
| Pin 142,437,000; supply/reward state | Pin 142,463,071; supply identical 5,122,973.727010890; nextEpochBlock unchanged | State advanced 26,071 blocks (3.6 h); bug intact |
| "nextEpochBlock lags 152 epochs; distribute 152 times; delta 159,169.961393672" | Lag was 152.2095 epochs; **153 total mints** at dossier pin (1 implicit in stake rebase + 152 loop); at fresh pin **155 mints** (154 loop +1) | Off-by-one wording/ambiguity; delta proves 153 mints; fresh backlodo 155 (recheck 156) |
| Single Biswap flash 124,000 UDO, repay 124,310.776 (uses 9975=0.25%), gross 0.386579 BUSD, net 0.302718 at 0.05 gwei | Pair1 Biswap fee is **0.2%** (repay ceil(q*1000/998), not 9975); pair2 Pancake 4,632.11 UDO also available (fee 0.25%). Both max borrow + optimal split at fresh pin: gross **0.417435415323632309 BUSD**, gas 4.773m=$0.11393, on-chain net **$0.303509**; all-in after live bridge/funding/exit **−$0.24593** (entry $0.4016 + exit $0.14784) | Dossier single-pair 0.38658 reproducible at old pin but suboptimal/overpaid fee; immediate all-in negative |
| "Profit can be repeated once nextEpochBlock catches up (9,600 blocks/epoch; 152 already banked)" | Backlog accrues **0.02% of current totalSupply per mint**; waiting N mints grows gross exponentially; fork-verified N=3186 → gross $6.57717, net **$5.00055**; N=5500 → net **$6.88860** | Dossier did not evaluate cumulative maturity; this is the GO path |
| BNB/BUSD 455.0957; gas 3,685,431 = $0.083861 | BNB **$464.7209**; fresh fork gas N=155 4,773,012 = $0.11393 (final contract with optimal splitter); gas N=3186 43,320,414 = $1.00982; N=5500 72,764,454 = $1.69378 | Updated live; gas model fork-measured |
| Second pair 0x3649 has 0.5367 BUSD | Confirmed 4,632.107743516 UDO / 0.536739577744353379 BUSD, included | Added to flash+exit |
| Treasury/Staking/Distributor/owners/other workers | Owners all 0x5D09… EOA nonce 2001; rewardManagers=[Distributor, EIP-7702 EOA 0x664c (23 B code)]; DAO Safe 35,113.86 UDO +1,115,237.88 sUDO; farm 1,036,691.85 sUDO; bond 73,548.58 sUDO; sUDO/BUSD pair 109.99 sUDO/$0.00357; early family no DEX pair, fake fBUSD | Confirmed/expanded in `extra_checks.json`; no accessible lender |

**Still present/reachable?** Yes at fresh pin: Treasury impl unchanged, Distributor rewardManager
true, public `distribute`/`stake`/`rebase`/`unstake` callable, flash pairs liquid; fork calls succeed.

## 2. Cross-chain funding and repatriation (ETH treasury)

Live quotes 2026-12-31: `evidence/lifi_quotes_eth_bnb_usdt.json`, `lifi_quotes_usdt_busd.json`,
summary `evidence/bridge_routes.md`.

- **ETH → BSC (gas token BNB):** LiFi→Relay native ETH→BNB. **0.001 ETH** ($1.6149) →
  **0.003378079587323911 BNB** ($1.5791), est. **1 s**, fees LiFi fixed $0.0040 + relayer gas
  $0.0007 + service $0.0258 = $0.0305; source Ethereum gas $0.2838; total outlay ≈$1.8987.
  This covers exploit + approve/swap/bridge gas through N≈5,000. Residual BNB swept back via
  Relay/LiFi (`0.002 BNB`→0.000534 ETH, 4 s, fixed ≈$0.08). Fallback: LiFi LayerSwap
  `0.005 ETH`→0.017237 BNB (20 s, fees $0.0274); CEX Binance ETH→BNB BSC (KYC/fee UNVERIFIED);
  Stargate/LayerZero fallback quote UNVERIFIED.
- **BSC → ETH (profit BUSD):** (1) swap BUSD→USDT on PancakeSwap V2 pair
  `0x7efaef62fddcca950418312c6c91aef321375a00` (reserves 1,357,635.886832 USDT /
  1,355,784.500165 BUSD, 0.25% fee; 6 BUSD→5.993146 USDT) then (2) LiFi→Relay **USDT BSC→USDT
  Ethereum** (6 USDT→5.869819 USDT, est. 5 s, fees $0.0150+$0.0891+$0.0260=$0.1303, BSC gas
  $0.0107; 8 USDT→7.862824 USDT fees $0.1371; 10→9.856413 fees $0.1438; 50→49.715795 fees $0.2839).
  Fallback direct BUSD BSC→USDT ETH via LiFi LayerSwap (5 BUSD→4.833085 USDT, 26 s, 3.18% fee);
  CEX Binance BSC USDT deposit→ETH withdrawal (KYC/min/fees UNVERIFIED, likely min ≥10 USDT).
- **Net repatriation accounting:** entry overhead = (0.001 ETH out − BNB value) + L1 gas $0.2838
  + residual sweep $0.082 = **$0.4016**; exit at N=3186 gross $6.57717 = 0.25% swap $0.01645 +
  interpolated Relay fee $0.1342 + extra BSC gas $0.0145 = **$0.1652**; exploit gas **$1.0098**.
  Net to ETH treasury at maturity = $6.57717 − $1.0098 − $0.4016 − $0.1652 = **$5.00055**.
  If residual BNB is stranded (not swept), cost +~$0.44, maturity shifts later (~2 days).

## 3. Private mempool / front-running

BSC has no canonical Flashbots Protect public relay. Private/low-latency options: **bloXroute BSC
Protect/BDN** (subscription/API), **48Club validator private RPC**, **NodeReal MegaNode private
mempool**, or own BSC full node. `broadcast/run.sh --broadcast` requires env `PRIVATE_RPC_URL`
(chain id 56 verified) and submits `forge script ... --broadcast` with `vm.startBroadcast(pk)`
(no key in argv; no URL/key in files).
- Copycat/ordering analysis: transaction is atomic; a watcher who sees it can copy the same `run()`
  call. The first copy clears the backlog and takes the BUSD; the second copy then has tiny/zero
  backlog and will fail/revert inside flash repayment, losing only gas (~$1). More significant is
  that any third party can call public `Distributor.distribute()` or `Staking.rebase()` at any time
  during the 151-day wait, clearing the backlog. `run.sh` status/broadcast preflight aborts if
  backlog < MIN_BACKLOG (3186), so you don't pay gas on a reset. Worst-case loss = gas + bridge
  (~$1–2), no principal at risk (flash loan).
- Pool competition: if someone buys UDO from pair(s), borrowable UDO/share drops; if someone sells
  UDO into pair(s), BUSD reserve drops; preflight recomputes live reserves; re-run economics if
  changed. Broadcast should use private route at maturity.

## 4. Flashloan feasibility

| Hypothesis | Provider/interface, asset, amount, fee, live read | Result / math |
|---|---|---|
| 1. Atomic flashloan of required asset (UDO) | **Biswap V2 UDO/BUSD pair `0x1f9e3432…6e69`** token0=UDO, reserve 124,435.928772493 UDO; `swapFee()=2` → 0.2%, repay `ceil(q*1000/998)`. **Pancake V2 UDO/BUSD pair `0x364952dC…8643`** token0=UDO, reserve 4,632.107743516 UDO; fee 25/10000=0.25%, repay `ceil(q*10000/9975)`. Nested both max (reserve−1 wei): borrow **129,068.036516007 UDO**, in-kind fee **260.979891334 UDO** = **$0.02703775** at pair1 price. | **FEASIBLE**, fork-tested at N=155, 3186, 5500 with exact repayment and leftover sold for BUSD (`live_state_decoded.json`, `fork_test_scenarios.log`). |
| 2. Acquisition-only flashloan | Borrow BUSD to buy UDO or borrow UDO directly | Direct UDO flash-swap dominated: UDO is the required asset; borrowing BUSD to buy 129k UDO pays BUSD price impact and 0.25% swap; only 129,068 UDO exists in BUSD pairs (so cannot stake more via market). No separate UDO lending market. **Dominated/not used.** |
| 3. LP/receipt/PT token flashloan | LP tokens of pairs; sUDO/BUSD pair `0x6e4903…481b` holds 109.985653644 sUDO / 0.003568595199607358 BUSD | sUDO pair is 109.99 sUDO = 0.0024% of 4.598m circulating sUDO; flash-borrowing it captures ~0.0024% of rewards (~$0.00001) and can't cover fee/gas; no lending market for LP/receipt. **Negligible/not applicable.** |
| 4. Flashloan + collateralized loop | Aave V3 Pool BSC `0x6807…e0cB` UDO balance 0; Balancer Vault `0xBA12…F2C8` UDO 0; Venus Comptroller `0xfD36…8384` UDO 0; DODO proxy no code; no UDO market | **Impossible/unavailable on BSC; not needed** (no collateral required; capital is gas only). |
| 5. Cross-chain / non-atomic variant | DefiLlama UnusDao chain = Binance only; early family no DEX pair/fake fBUSD; no other chain | Atomic is feasible; non-atomic route = fund 0.001 ETH→BNB, wait 151.8 days, execute one atomic tx. **No cross-chain substitute.** |
| **Final determination** | — | **Feasible** via nested Biswap + Pancake V2 pair flash-swaps; fee $0.027; also unnecessary for principal if one used small own capital for gas only. `flashloan_feasible=true`, provider above, `flashloan_fee_usd=0.027`. Evidence `evidence/flashloan_hypotheses.json`. |

## 5. Minimum capital and loopability

- **All-in minimum capital:** $1.90 = 0.001 ETH ($1.6149) + Ethereum L1 gas ($0.2838) to receive
  0.003378 BNB via LiFi/Relay; exploit gas at N=3186 is ~0.00217 BNB (~$1.01) plus approve/swap/
  bridge gas ~0.00004 BNB, all within 0.003378 BNB. Fits **$500** with $498+ headroom; no principal
  lock (flash swap), no maturity capital lock. At max N=5500 funding needs 0.002 ETH ($3.5137
  upfront outlay, overhead $0.4177) still <$5 capital.
- **Time-accrual / loopability:** The exploit is a **time-accruing epoch-backlog stream**:
  `nextEpochBlock` does not advance with blocks; each 9,600 blocks adds 1 mint of
  `0.02% * UDO.totalSupply` (~1,024 UDO at current supply), compounding. Optimized plan: wait until
  N=3,186 mints (151.84 days), execute one atomic flash-stake cycle, stop. `loopable=true`,
  `loops=1` in plan; repeating early is gas/price-impact negative and resets backlog. Cumulative
  curve (fork/calc `economics_calc.json`): N=155 (today) gross $0.4174 → all-in −$0.2459;
  N=500 (17.2 d) $1.3484 gross/$0.5807 net; N=1000 (42.3 d) $2.5735/$1.6549;
  N=1500 (67.4 d) $3.6675/$2.5984; N=2000 (92.4 d) $4.6457/$3.4264; N=2500 (117.5 d)
  $5.5215/$4.1522; **N=3186 (151.8 d) $6.5772/$5.00055**; N=4000 (192.6 d) $7.6425/$5.819;
  N=5000 (242.7 d) $8.7211/$6.5957; N=5500 (267.8 d) $9.1806/$6.8886. Stop condition: execute at
  maturity or when live preflight net ≥ desired target; if backlog resets, restart wait; if pool
  reserves/price change, recompute. Binding constraint = time/epoch backlog + gas limit (80m block
  caps ~5,700 mints) + pool BUSD exit liquidity (13.4284 BUSD total across both pairs).

## 6. Maximum profit and siblings

- **Optimized size:** flash-borrow maximum UDO from both pairs (q1=124,435,928,772,492 raw,
  q2=4,632,107,743,515 raw; borrowing max is optimal because marginal reward share ~3.3% > 0.2–0.25%
  fee). Exit split dynamically optimized: at N=3186 sell 119,409.09 UDO to pair1 and 4,968.82 UDO
  to pair2; at N=5500 sell 311,673.67 / 12,541.69 to pair1/pair2.
- **Maximum extractable:** fork-verified **N=5,500** (block 193,766,189, ~2027-09-24):
  gross **9.180584159403349148 BUSD**; gas 72,764,454 = $1.69378; entry $0.41770; exit $0.18050;
  **net $6.88860** (used `max_profit_usd`). Fork total gas at N=5500 is 72,764,454 including deploy+run (attack tx ~71.6m, deploy ~1.16m, both under 80m); N=6000 test reverted at 76,329,157 gas consumed before completion (near the 80m block cap).
  Total BUSD in both exit pools is 13.4284, so hard ceiling $13.43 gross; within one-block gas cap
  max is ~$6.9 net.
- **Sibling table:**

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| UnusDao main (primary) | BSC | UDO `0xB91e…`, Treasury `0x01CD…`, Distributor `0x9788…`, pairs `0x1f9e…`/`0x3649…` | 129,068 UDO flash liquidity; 13.4284 BUSD exit; backlog 155→3,186 mints | Today all-in −$0.2459; maturity $5.00055; max $6.8886 | LIVE; GO maturity_gated 151.84 d | `live_state_decoded.json`, `fork_test_scenarios.log`, `economics_calc.json` |
| UnusDao early family | BSC | EarlyUDO `0x8459…`, EarlyTreasury `0x8057…`, EarlyDistributor `0x1A09…`, EarlyStaking `0x1C2C…` | 49,214.94 EarlyUDO; fake fBUSD 1,036,500; zero BUSD/WBNB pair | $0 | No DEX pair / fake token; not viable | `extra_checks.json` |
| Other UDO pools | BSC | Biswap UDO/WBNB `0xef7b0d…` 1,914 UDO/$0.20; Biswap UDO/USDT `0x53eb66…` 0.115 UDO dust; Pancake UDO/WBNB `0xd8d137…` 0.256 UDO; ApeSwap UDO/BUSD `0x8e67b2…` 0.141 UDO | dust | <$0.05 net; not worth gas | Live but negligible; excluded from optimal (adding 1,914 UDO raises share <0.04%) | `live_state_decoded.json`, `duplicate_overlap_check.md` |
| sUDO/BUSD pool | BSC | `0x6e4903…481b` | 109.99 sUDO / 0.0035686 BUSD | ~$0 | negligible | `extra_checks.json` |
| Early zero-supply clones | BSC | 4 clone addresses | supply 0 | $0 | no value | addresses/unusdao.json |
| Other chains | — | DefiLlama chains = Binance only | — | — | no sibling | `extra_checks.json`? DefiLlama dossier recon |

- Duplicate/overlap: only EX-430 in `pocs/INDEX.csv`; no prior EX-01..EX-416 report mentions
  UnusDao/addresses; no double count (`evidence/duplicate_overlap_check.md`). Known prior overlaps
  unrelated. Caps: pool BUSD 13.4284, block gas 80m, owner upgrade/competition, long time.

## 7. Timing, locks and maturity

- **Gate:** `Distributor.distribute()` mints 0.02% of `UDO.totalSupply` each call while
  `nextEpochBlock <= block.number`; `nextEpochBlock` advances 9,600 per call and is currently
  140,975,789 vs block 142,463,071 (155 mints available). The backlog is **not locked**; waiting
  9,600 blocks (~1.203 h at 0.451 s/block) adds 1 mint. First block achieving N=3,186 mints is
  `140,975,789 + 3,185*9,600 = 171,551,789` (projected **2027-05-31T20:34:11Z**, 151.84 days from
  pin at 0.451 s/block). No permissionless way to accelerate block production; anyone can clear
  backlog via distribute/rebase, resetting clock. **Cannot lock principal** (flash loan atomic).
- **Dated calendar:**
  - T0 2026-12-31T00:24Z block 142,463,071: N=155; immediate all-in net −$0.2459; DO NOT execute.
  - Wait ~151.84 d while monitoring `status`; if backlog reset, recompute maturity from new block.
  - **Gate/maturity 2027-05-31T20:34Z block 171,551,789 (N=3186):** execute atomic exploit via
    private BSC RPC; buy BNB with 0.001 ETH via LiFi/Relay ~1s.
  - Exit 2027-05-31T20:40Z (~5-10 min): swap BUSD→USDT, bridge USDT→ETH ~5s; sweep residual BNB.
  - Optional max 2027-09-24T19:32Z block 193,766,189 (N=5500, 267.80 d): net $6.8886.
- **Sensitivity:** gas price 0.1 gwei → first ≥$5 at N=4912 (238.33 d, 2027-08-26T08:22Z);
  gas 0.2 gwei → max net within 80m gas ≈$1.94 (no GO). If owner upgrades/removes recipient or
  someone calls distribute/rebase, state reset/blocker; re-preflight before broadcast.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: Treasury/Distributor/Staking upgrade or pause; `mintRewards` fixed | M over 152 d | H | Preflight checks EIP-1967 impl = 0x55A6, `isRewardManager=true`, `epochLength=9600`, live codehash; broadcast aborts on change. No timelock/renounce though | M |
| Market/exit: pool BUSD reserves/price change, someone buys/sells UDO, slippage/fees | M | H | Recompute live preflight/economics; optimal on-chain split; max BUSD 13.43; entry/exit quoted live; small size vs $1.36M BUSD/USDT pair | M |
| Time/lock competition: any keeper/attacker calls `distribute`/`rebase` clearing backlog; another attacker executes first | H over 152 d | M | Broadcast preflight requires backlog>=3186 and aborts otherwise; private submission; no principal locked; worst-case loss gas/bridge ~$1–2; monitor/execute promptly at maturity | H (time) |
| Execution: gas price spike; 80m block gas limit; tx reverts/OOG | M (0.1 gwei shifts 87 d; 0.2 gwei kills) | H | Fork gas model (43.32m at N=3186); preflight `MIN_BACKLOG`; reserve gas buffer; can execute max at lower N; monitor gasPrice; private RPC | M |
| Private mempool/copycat: front-run same `run()`; BSC validator ordering | M | M | bloXroute BSC Protect/48Club/NodeReal private/own node; atomic tx; copycat wins only gas loss if ours reverts; keep backlog check | M |
| Bridge/funding: LiFi/Relay quote/fee drift, min amount, failed bridge, BSC congestion | M | M | Live quotes $0.40 entry/$0.15 exit; fallback LayerSwap/CEX; residual BNB sweep; recover funds on source if failure | M |
| Token behavior: UDO/sUDO rebase rounding, 1-wei offset, frozen/paused token, BUSD depeg | L | M | Verified UDO/sUDO source; fork exact output matches model; 1-wei diff noted; BUSD/USDT pool deep and live quote; abort on pair token order/balance mismatch | L |
| Counterparty/admin: owner EOA 0x5D09 controls ProxyAdmin/Treasury/Staking/Distributor/UDO/sUDO (nonce 2001) | M over 152 d | H | Owner has no direct drain of attacker funds; could upgrade/stop mint; preflight checks; monitor; worst-case loss gas/bridge only | M |
| Regulatory/legal: BSC stablecoin/bridge KYC/AML, tax, Smart contract exploit characterization | L | M | Use compliant venue/KYC for CEX fallback; document on-chain txs; no securities claim; value small | L |

- Worst-case loss: **~$1–2** (gas + bridge/funding overhead; no principal at risk because atomic
  flash swap). If executing immediate now and bridges are paid, all-in loss = $0.2459. At maturity
  if backlog reset before trigger, preflight aborts with only preflight RPC cost (no tx gas).
  Locked/collateral exposure = $0.

## 9. Execution package

Files: `broadcast/README.md` (commands/env/expected/abort/private-mempool/rollback/cross-chain),
`broadcast/run.sh` (`status`, default `dry-run`, guarded `--broadcast` requiring
`CONFIRM_BROADCAST=YES`, `PRIVATE_KEY`, `PRIVATE_RPC_URL`, backlog >= `MIN_BACKLOG` default 3186,
chain-id/preflight), `broadcast/submit.sh`, `broadcast/foundry.toml`, `broadcast/script/Exploit.s.sol`
(`UnusDaoExploit` nested flash-swap + rebase + optimal split; `ExploitScript` preflight +
`vm.startBroadcast(pk)` only on confirm), `broadcast/unsigned_txs.json`.
- Commands:
```sh
cd execution-campaign/reports/EX-430-unusdao-treasury-mint-rebase-inflation/broadcast
export RPC_URL=<BSC_RPC_URL>
./run.sh status
FORK_BLOCK=142463071 ./run.sh dry-run
# after maturity block >=171551789, backlog>=3186, funded signer BNB >=0.0025:
export PRIVATE_KEY=<0x_KEY_ENV>
export PRIVATE_RPC_URL=<PRIVATE_BSC_RPC_ENV>
export CONFIRM_BROADCAST=YES
./run.sh --broadcast
```
- Expected dry-run output: `backlog_mints=155 exploit_calls=154 busd_out=417435415323632309
  sender_busd_delta=417435415323632309 udo_left_in_exploit=0`. Broadcast at N=3186 expected
  `busd_out=6577168448707980067` (6.577168448707980067 BUSD), gas ≈43,320,414.
- Preflight/abort: wrong chain, missing key/RPC/confirm, impl != 0x55A6, rewardManager false,
  epochLength !=9600, low pair liquidity, backlog <3186, sender BNB <0.0025, forge revert, OOG
  80m gas, pair token0/order mismatch (checked in contract).
- Simulation/fork evidence: `evidence/fork_test_scenarios.log`, `UnusDaoForkTest.t.sol`,
  `evidence/broadcast_dry_run.log`, `broadcast_status.log`, `broadcast_abort.log`.
- Private-mempool command: `PRIVATE_RPC_URL=<bloXroute/48Club/NodeReal/own> ./run.sh --broadcast`.
- Rollback: atomic exploit reverts all state if any step fails (only gas lost); if deploy succeeds
  and run fails no assets in helper; if BUSD arrives but exit/bridge fails, BUSD remains in signer
  BSC wallet and can be retried; leftover BNB remains in signer wallet; if backlog reset before
  broadcast, preflight aborts and wait new maturity; no admin pause by attacker.

## 10. Verdict and reasoning

**GO — `maturity_gated`.** Decisive numbers:
- Live fresh pin **142463071**: Treasury impl 0x55A6 (missing `excessReserves` check),
  Distributor rewardManager true, backlog 155 mints, UDO pairs 129,068.036516007 UDO flashable,
  exit pools 13.4284 BUSD; fork-verified atomic nested flash-swap, no role/allowance/principal.
- Immediate all-in net **−$0.2459** (gross 0.417435 BUSD − gas $0.11393 − entry $0.4016 − exit
  $0.14784); therefore not executable now.
- Time-accruing backlog reaches first all-in net ≥ $5 at **N=3,186 mints, block 171,551,789,
  projected 2027-05-31T20:34:11Z (151.84 days)**: fork gross **6.577168448707980067 BUSD**, gas
  $1.00982, entry $0.4016, exit $0.1652, **net $5.00055**. Max fork-verified N=5,500 (block
  193,766,189, ~2027-09-24) net **$6.88860**. Min upfront capital **$1.90** ≤ $500; token/exit
  liquid (BUSD/USDT $1.36M pool + LiFi/Relay USDT→ETH); flash loan feasible and fork-proven
  (fee $0.027).
- Why maturity_gated and not NO-GO: live permissionless epoch-accruing stream reaches ≥$5 net of
  all costs after 151.8 d, no capital lock, no privileged role; brief explicitly requires
  classifying a time-accruing stream that reaches ≥$5 >24h as GO maturity_gated. What would flip to
  NO-GO: gas price ≥~0.15–0.2 gwei (0.2 gwei max net ~$1.94), backlog/reserve reset/owner upgrade
  or pool liquidity removed before maturity, bridge costs exploding (>~$2 extra), or inability to
  wait/keep private endpoint; what would make executable sooner: another permissionless trigger
  increasing mint rate/backlog (none found), or a larger accessible UDO flash source (only dust
  pools / inaccessible farm/safe/bond sUDO remain). Confidence MEDIUM due 151.8-day state
  persistence, competition/keeper clearing, owner upgrade, gas/bridge quote drift.

## 11. Evidence index

- `evidence/live_state_raw.json` (raw RPC log), `live_state_decoded.json` (fresh pin 142463071:
  headers, code hashes, EIP-1967 slots, tokens, Staking epoch, Distributor, Treasury, pairs, factory
  scan, lending venue balances, old-pin comparison).
- `evidence/extra_checks.py`, `extra_checks.json` — recheck block 142465770, owners/ProxyAdmin/
  deployer nonce 2001, rewardManagers, holder balances (DAO Safe/farm/bond/helper), sUDO/BUSD pair,
  early family, recheck nextEpochBlock/reserves.
- `evidence/UnusDaoForkTest.t.sol`, `fork_test_scenarios.log` — fork tests at N=155, 3174, 5500 and
  maturity N=3185/3186 with exact outputs/gas.
- `evidence/economics_calc.py`, `economics_calc.json` — full arithmetic (flash fees, optimal split,
  gas model fork-measured, bridge/exit cost stack, maturity N=3186, max N=5500, gas sensitivity,
  cumulative curve).
- `evidence/lifi_quotes_eth_bnb_usdt.json`, `lifi_quotes_usdt_busd.json`, `bridge_routes.md` —
  live LiFi/Relay quotes for ETH→BNB, USDT BSC→USDT ETH, BUSD→USDT fallback; BUSD/USDT pair reads.
- `evidence/flashloan_hypotheses.json` — all 5 hypotheses with live lender/balance/fee numbers.
- `evidence/broadcast_status.log`, `broadcast_dry_run.log`, `broadcast_abort.log` — package run logs
  (dry-run exact output; broadcast abort on backlog gate).
- `evidence/dossier_reconciliation.md`, `duplicate_overlap_check.md`, `UNVERIFIED.md`.
- `broadcast/` — README.md, run.sh, submit.sh, foundry.toml, script/Exploit.s.sol, unsigned_txs.json.
- UNVERIFIED: 151.8-day state persistence/competition/owner action; exact future bridge quotes/gas/
  block time (sensitivity documented); EIP-7702 rewardManager bytecode not re-audited; other sUDO
  holder contracts not exhaustively re-audited (dossier negative controls cited). None blocks verdict.
