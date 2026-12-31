# EX-67 — YFDAI legacy `YfDAIstaking` reward-pool drain — Ethereum mainnet

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-22T01:06:35Z / Ethereum block **26,682,540** (chain ID 1)
**Dossier:** `extractables/conditional/EX-67-yfdai-old-staking-reward-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The legacy `YfDAIstaking` pool `0xbeB955A0Af41C6553221DAeC9c9BeB9B7Ec216D9` still holds
`3.606510658501163750` YFDAI (unchanged from the dossier pin), still pays 72% APR
`claimDivs()` from its unsegregated principal, and the path is still unprivileged and
reproduced on a fresh fork at block **26,682,540**. However, the **entire** legacy balance
is worth only **$4.4483 gross** at live ETH/USD `$1,479.4314` — below the $5 campaign bar
before any fees, slippage, or gas. The dossier's stated `$1,797.88` ETH/USD at its pin is
wrong (actual Chainlink at block 26,680,785 = `$1,478.8681`), so its `$2.77` net is
overstated; the live 61-YFDAI 30-day cycle is **$2.4245 gross / $2.3134 net** after
conservative gas, and the full-drain wait is **30.43 days** (maturity
**2027-01-21T11:23:43Z**). Fits the $500 budget (all-in ~**$76.71**) but is **NO-GO**:
profit ceiling < $5, >24h lock, one-shot/not loopable, and existing holders can claim the
same legacy balance first.

## 1. Dossier re-derivation against live state

- **Chain / pinned block:** Ethereum mainnet, chain ID 1. Fresh pin **26,682,540**
  (`0xc13fd189a7853d9a585b15fe4f8305d84d52d4006ea9bb441b4bc3b0fdab6a2e`, timestamp
  `1797901595` = **2026-12-22T01:06:35Z**, baseFee `82,329,129` wei = `0.082329129 gwei`,
  gasLimit 60,000,000). Chain liveness confirmed blocks 26,682,535–26,682,540
  (`evidence/liveness.json`). Dossier pin 26,680,785 (`0x7e088e6458acd2…`, timestamp
  `1797880511` = 2026-12-21T19:15:11Z).
- **Deployed addresses / bytecode (live at pin, `evidence/code_hashes.json`):**
  - Legacy `YfDAIstaking` `0xbeB955A0Af41C6553221DAeC9c9BeB9B7Ec216D9`: runtime **6,688 B**,
    codehash `0x72bbf4bf92ebb4f8a0fab3c0b044a360bbfd457a09a9da72a353461622374c91`
    (identical at dossier pin and live; verified Etherscan source v0.6.12,
    `evidence/YfDAIstaking_old_verified.sol`).
  - YFDAI token `0xf4CD3d3Fda8d7Fd6C5a500203e38640A70Bf9577`: **3,894 B**, codehash
    `0x3148de6a19ab427aca04d337721003c6d1a0f0c4cf68f71f4c932cbcf656a97e`; 18 decimals;
    `totalSupply = 21,000,000e18`; standard ERC-20 (no fee/rebase), owner can mint? no
    mint function (source verified).
  - YFDAI/WETH Uniswap V2 pair `0x84E34df6F8F85f15D24Ec8e347D32F1184089a14`: **11,293 B**,
    codehash `0x5b83bdbcc56b2e630f2807bbadd2b0c21619108066b92a58de081261089e9ce5`;
    `token0=WETH`, `token1=YFDAI`; reserves **3.416418866354742324 WETH /
    4,097.920695941869335874 YFDAI** (unchanged from dossier pin).
  - Router `0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D` codehash `0xa324bc7d…`; WETH
    `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2`; Chainlink ETH/USD
    `0x5f4eC3Df9cbd43714FE2740f5E3616155c5b8419`.
- **Exact bug path in verified deployed source:**
  - `deposit(uint amount)`: `transferFrom` full amount; `updateAccount(msg.sender)` pays
    any prior pending; fee `amount*150/1e4` (1.5%) transferred to `owner`; remaining
    `amount*9850/1e4` credited to `depositedTokens`; first-time holders get
    `stakingTime = now`.
  - `getPendingDivs(holder)`: `depositedTokens[holder] * 7200 * (now - lastClaimedTime) /
    (365 days * 1e4)` — no emission budget, end time, cap, or reward-funded accounting.
  - `claimDivs()` / `updateAccount`: transfers pending YFDAI from the contract's own
    balance, which is not segregated from stakers' principal; `transferAnyERC20Tokens` can
    only sweep YFDAI up to `getStakingAndDaoAmount()` which is **0** because
    `totalClaimedRewards = 7,357,713.480310280487392e18` already exceeds the `7,350e18`
    cap. Owner cannot sweep the legacy balance.
  - `withdraw(amount)`: requires `depositedTokens >= amount` and
    `now - stakingTime > 72 hours`; calls `updateAccount` (pays pending first); charges
    `amount*50/1e4` (0.5%) to owner and returns 99.5%.
- **Live state reads (raw in `evidence/live_state_26682540_raw.json`):**
  - `YFDAI.balanceOf(old_staking) = 3,606,510,658,501,163,750` (`3.606510658501163750`
    YFDAI) — unchanged from dossier.
  - `getNumberOfHolders() = 24`; `totalClaimedRewards() = 7,357,713.480310280487392e18`;
    `getStakingAndDaoAmount() = 0`; `owner() = 0xf29b6cfD7019df58267fBcBa3c0915F66bACa08e`.
  - `rewardRate() = 7200`; `rewardInterval() = 31,536,000` (365d);
    `stakingFeeRate() = 150`; `unstakingFeeRate() = 50`; `cliffTime() = 259,200` (72h).
  - `Chainlink.latestRoundData()` at pin: round `129127208515966899208`, answer
    `147,943,141,913` = **$1,479.43141913**, updatedAt `1797901283`.
  - `getAmountsIn(61e18,[WETH,YFDAI]) = [51,779,227,907,062,900, 61e18]`;
    `getAmountsOut(63.34e18,[YFDAI,WETH]) = [63.34e18, 51,848,862,921,101,381]` (initial
    reserves; fork sequential roundtrip actually yields `53,418,012,797,282,002` wei after
    the buy leg depletes YFDAI — see below).
  - Sibling balances (same pin, `evidence/sibling_balances_26682540.json`):
    `0x44d771D0…` 0.006695851241187226 YFDAI; `0x4599cDa2…` 0.032436247557516194 YFDAI;
    bridge `0xe9Dd…` 0.2 YFDAI (signer-gated); WETH vault 0.191913658484355612 YFDAI; DAI
    vault 0.000090429944875298; YFDAI token contract 7.360990747623535883; VaultProRata /
    FarmProRata / ConstantReturnStaking / DAO1 have only dust or no unprivileged YFDAI
    path (dossier lineage re-checked; see §6).
- **Still present / reachable?** Yes. Code hashes and balances are byte-for-byte unchanged
  from dossier pin; no pause/upgrade/owner-sweep guard; only requires public capital and
  time (72h cliff; ~30.43d to accrue the full legacy balance at 61 YFDAI).
- **Difference table (dossier vs live):**

| Item | Dossier claim (block 26,680,785) | Live observation (block 26,682,540) | Difference / finding |
|---|---:|---:|---|
| Legacy YFDAI balance | 3.606510658501163750 YFDAI | 3.606510658501163750 YFDAI | unchanged |
| Holders / codehash | 24 / `0x72bbf4bf…` | 24 / `0x72bbf4bf…` | unchanged |
| YFDAI pair reserves | 3.416418866354742324 WETH / 4097.920695941869335874 YFDAI | identical | unchanged |
| ETH/USD reference | **$1,797.88** claimed Chainlink | **$1,479.4314** live; at dossier block 26,680,785 Chainlink answer was **$1,478.86813762** | **dossier wrong by +21.6%**; overstates USD |
| Gross 30d 61-YFDAI profit | 0.001638784890219102 ETH = $2.9463 | 0.001638784890219102 ETH = **$2.4245** | same ETH; USD -17.7% from ETH price error |
| Base fee / gas | 0.127644522 gwei; 765,106 gas=$0.1756 | 0.082329129 gwei; 765,106 gas=$0.0932 (conservative 912,106 incl 7 tx intrinsic=$0.1111) | lower gas now |
| Net 30d USD | $2.7708 | **$2.3134** conservative ($2.3313 measured gas) | dossier overstated ~$0.46 |
| Capital locked | ~$92.8 (61 YFDAI) | buy 0.051779 ETH=$76.60 + gas $0.111 = **$76.71** | lower due ETH price |
| Breakeven base fee | "~10× pinned" (~1.28 gwei) | 0.00163878 ETH / 765,106 gas = **2.142 gwei** (conservative 1.797 gwei) | dossier mis-stated break-even multiple; still low-gas positive |
| Best wait for full legacy | 30 days (claims 3.5557, leaves 0.0508) | **30.43 days** claims full 3.606510658501163750, net 0.00168096 ETH=$2.4869 gross | 30d is near-max but leaves dust; 30.43d is full-drain |
| Max profit at live state | not computed (dossier only 61/30d) | **$4.4483 gross ceiling**; grid max 1 YFDAI (5.09y) **$4.3992 gross / $4.2881 net** after conservative gas; S→0 ceiling net ~$4.32 | below $5 threshold at any size |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **Treasury chain = target chain = Ethereum mainnet (chain ID 1).** No cross-chain bridge
  is required for funding or repatriation.
- **ETH → target chain:** none; native ETH on Ethereum is both principal and gas token.
  Fee $0, time instant, minimum any. If capital originates off Ethereum, fallback is a
  native rollup bridge / Across / Stargate to Ethereum (not needed, not priced; adds
  fee/time/contract risk).
- **Target chain → ETH:** native ETH directly from Uniswap V2 Router
  `0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D` `swapExactTokensForETH(YFDAI→WETH→ETH)`.
  0.3% fee + measured price impact; <1 minute; min any. Fallback venues checked:
  Uniswap V3 YFDAI/WETH 0.3% `0xe3df1cf8…` has only `0.031298 YFDAI / 0.00011566 WETH`
  (dust); V3 1% `0x00ef3b7e…` has 23/20 wei and zero liquidity; Sushi V2 has no pair.
  Hold YFDAI or CEX/OTC is **UNVERIFIED** and not relied on.
- **Gas-token acquisition:** native ETH already treasury; no swap/bridge.
- **Net repatriated value (30d 61 YFDAI):** final ETH `0.053418012797282002` = **$79.03**
  at ETH $1,479.4314; buy cost `0.051779227907062900 ETH` = $76.60; gross **+$2.4245**;
  gas `0.0000750889 ETH` = $0.1111 conservative → **$2.3134 net**, bridge cost $0.
  Details in `evidence/funding_exit_routes.md` and `evidence/exit_and_bridge_checks.json`.

## 3. Private mempool / front-running

- **Ethereum mainnet EVM:** use **Flashbots Protect** `REDACTED`
  (default `BROADCAST_RPC_URL`) or **MEV Blocker** `https://rpc.mevblocker.io`; exact
  guarded command:
  `BROADCAST_RPC_URL=REDACTED CONFIRM_BROADCAST=YES_BROADCAST_EX67 ./run.sh --broadcast --stage enter`
  followed (after lock) by same with `--stage exit`. bloXroute protected / Merkle / Titan /
  `eth_sendBundle` to `https://relay.flashbots.net` are alternatives for atomic bundles;
  entry and exit are separated by the >30-day lock and cannot share a bundle.
- **Why private:** the YFDAI/WETH pair is thin (~$5k/side); a public buy/deposit can be
  sandwiched, and once a deposit is visible a copycat can stake a larger amount to accrue
  and claim the 3.6065 YFDAI legacy balance first (or existing holders can claim it
  themselves). Public mempool submission risks losing the entire edge.
- **Copycat analysis:** searcher sees Router `swapETHForExactTokens` or `deposit` on
  `0xbeB955…`; reaction next block/bundle. A copycat deposit dilutes/races for the same
  fixed legacy balance `L`; whoever claims first drains it. The temporal gate (72h+ lock)
  is known on-chain, so monitor legacy balance immediately before exit; private orderflow
  mitigates but does not eliminate existing-holder races.

## 4. Flashloan feasibility

- **Atomic flashloan of required asset (WETH/YFDAI): impossible.** The path requires
  `deposit` then >72h cliff (fee break-even ~10.25d ignoring DEX/gas; ~14d all-in) and
  ~30.43d at 61 YFDAI to accrue the legacy balance; repayment cannot occur in the same
  transaction/block.
- **Provider / interface / fee math (if it were atomic, for completeness):** Aave V3
  `Pool.flashLoanSimple(WETH, 0.051779227907062900e18, ...)` premium 5 bps = `0.0000258896 WETH`
  ($0.0383); Balancer V2 Vault flashLoan fee 0; Uniswap V2 pair flash-swap fee 0.3% =
  `0.0001553 WETH` ($0.230); Uniswap V3 0.3% pool fee = `0.0001553 WETH`. All irrelevant
  because temporal lock prevents atomic repayment.
- **Acquisition-only flashloan:** impossible — borrowed WETH/YFDAI converts into a
  30-day staking position; no same-tx unwind; no non-atomic lender offers 30-day flash
  loans at flash fees.
- **LP/receipt token flashloan:** Uniswap V2 pair LP token is ERC-20 but no verified
  flashloan venue lends substantial YFDAI/WETH LP; even if borrowed, it cannot bypass the
  staking time lock. No YFDAI receipt token exists for the legacy pool.
- **Flashloan + collateralized loop:** no verified YFDAI lending/collateral market; the
  legacy pool is non-proxy and has no borrow path; looping is not applicable.
- **Non-atomic substitute:** own capital `0.051779 WETH` locked ~30.43 days. Verdict:
  **flashloan impossible/non-atomic**; `flashloan_feasible=false`, fee `$0` in the actual
  path.

## 5. Minimum capital and loopability

- **All-in minimum (61 YFDAI, 30.43-day full drain):** principal `0.0517792279 WETH` =
  **$76.60**; conservative gas `0.00007509 WETH` = **$0.1111** (912,106 gas at pinned
  0.082329 gwei incl 7 tx intrinsic; measured call gas 765,106 = $0.0932); bridge $0;
  flashloan fee $0; slippage included in router quotes; lock **30.43 days**. **All-in
  ≈ $76.71**, fits the $500 budget (no shortfall; uses ~15% of budget).
  Smaller size 1 YFDAI: buy `0.0008364084 WETH` + gas ~$0.11 = **$1.35** fits but locks
  **1,856 days (5.09y)**. At 5 YFDAI lock 371d; 10 YFDAI 186d; 20 YFDAI 92.8d; 30 YFDAI
  61.9d; 50 YFDAI 37.1d.
- **Binding constraint:** total legacy balance `L = 3.6065 YFDAI` (profit ceiling
  ~$4.4483 gross) and the time needed to accrue it (`t = L*365d*1e4/(0.985*S*7200)`);
  existing-holder race; thin V2 pool. Not capital.
- **Loopability:** **not loopable; one-shot.** After the first claimant drains `L`, the
  contract's YFDAI balance is only the attacker's own principal minus fees; a second
  cycle accrues rewards on new stake but there is no legacy surplus left, so net =
  `-1.9925%` of stake minus DEX fees + gas (negative). No repeatable loop; `loops = 0`.
  Decay: loop 1 extracts up to `L`; loop 2+ profit ≈ 0/negative; stop condition
  `balanceOf(old_staking) <= pending+credited` or legacy balance 0. There is no way to
  replenish the legacy balance except another victim staker depositing (not attacker-
  controlled), which would be a new one-shot target.

## 6. Maximum profit and siblings

- **Optimized size against live state:** absolute gross ceiling is the value of the
  entire legacy balance: `3.606510658501163750 YFDAI × 0.000833695700782592 ETH/YFDAI ×
  $1,479.4314 = $4.4483`. Fork-executed wait-for-legacy grid (`evidence/fork_test.log`,
  `evidence/calculations.json`); net USD subtracts conservative gas $0.1111:

| Size YFDAI | Wait days | Gross net ETH | Gross USD | Net USD after cons. gas |
|---:|---:|---:|---:|---:|
| 0.1 | 18,561.4 | 0.00299293 | $4.4278 | $4.3167 (formula-only) |
| 0.5 | 3,712.3 | 0.00298432 | $4.4151 | $4.3040 (formula-only) |
| 1 | 1,856.1 | 0.00297355 | $4.3992 | **$4.2881** (fork grid) |
| 5 | 371.2 | 0.00288740 | $4.2717 | $4.1606 |
| 10 | 185.6 | 0.00277972 | $4.1124 | $4.0013 |
| 20 | 92.8 | 0.00256432 | $3.7937 | $3.6826 |
| 30 | 61.9 | 0.00234891 | $3.4750 | $3.3639 |
| 50 | 37.1 | 0.00191800 | $2.8376 | $2.7265 |
| 61 | 30.4 | 0.00168096 | $2.4869 | $2.3758 (30d cycle $2.3134) |
| 80 | 23.2 | 0.00127146 | $1.8810 | $1.7699 |
| 100 | 18.6 | 0.00084032 | $1.2432 | $1.1321 |

  Arithmetic for the dossier 30d 61 YFDAI cycle: `credited = 61*0.985 = 60.085`;
  `pending = floor(60.085*7200*30*86400/(365*86400*10000)) = 3.555715068493150684`;
  `yout = pending + 60.085*0.995 = 63.340290068493150684`; buy cost
  `getAmountsIn = 0.051779227907062900 WETH`; after buy reserves are
  `3.468198094261805224 WETH / 4036.920695941869335874 YFDAI`; selling 63.340290068493150684
  YFDAI returns `0.053418012797282002 WETH`; net `0.001638784890219102 ETH` =
  **$2.4245**; conservative gas `$0.1111` → **$2.3134**. At 30.43d pending hits `L` cap,
  leaving nothing; net `0.00168096 ETH` = $2.4869 gross / $2.3758 net.
- **Sibling / duplicate table:**

| Target | Chain | Address | TVL / balance at 26,682,540 | Est. extractable | Status / evidence |
|---|---|---|---:|---:|---|
| Legacy `YfDAIstaking` (primary) | Ethereum | `0xbeB955A0Af41C6553221DAeC9c9BeB9B7Ec216D9` | 3.606510658501163750 YFDAI | ceiling $4.4483 gross / $4.29 net (1 YFDAI, 5.09y); 61/30d $2.31 net | live vulnerable, unchanged; fork-proven |
| `YfDAIstaking` staking `0x44d7…` | Ethereum | `0x44d771D0C998f524ff39aB6Df64B72bce1d09566` | 0.006695851241187226 YFDAI | <$0.01 (dust, gas-negative) | same template, live; `sibling_balances` |
| `YfDAIstaking` safetrade `0x4599…` | Ethereum | `0x4599cDa238Fb71573fd5A0076C199320e09BCfF0` | 0.032436247557516194 YFDAI | <$0.04 (dust, gas-negative) | same template, live |
| `Bridge` proxy | Ethereum | `0xe9Dd4B1E832845e3c3d0D677033Ef0632EC018E6` | 0.2 YFDAI | $0 | signer-signed claim, `getClaimCount=0`, replay guard; not unprivileged |
| `WethVaultTimely` / `DaiVaultTimely` | Ethereum | `0x290e5484…` / `0x7e537E8B…` | 0.191913658484355612 / 0.000090429944875298 YFDAI reward balances | $0 | reward balances dust below holder liabilities; claim reverts (self-DoS) |
| `VaultProRata` vaults | Ethereum | `0x75E9F410…`, `0x8D704D41…`, `0x26572Bf2…`, `0x175d6cbA…` | LP-token deposits; YFDAI dust | $0 | reconcile to LP balances; owner-gated/beneficiary-proportional; re-checked dossier |
| `FarmProRata` / `ConstantReturnStaking` | Ethereum | `0xc0c135D2…`, `0x6579f9cC…`, `0x510bCA78…` | 4.766223 YFDAI / 56,453.8 VEN; 85,675.2 VEN | $0 | deposits closed/outside reward window; no unprivileged YFDAI path |
| YFDAI token / DAO1 token | Ethereum | `0xf4CD…` / `0xCE3f6f…` | 7.36 YFDAI / 111.605 USDT | $0 | no sweep; token balances not attacker-accessible |
| YFDAI V3 pools | Ethereum | `0xe3df1cf8…` (0.3%), `0x00ef3b7e…` (1%) | 0.0313 YFDAI / 0.000116 WETH; 23/20 wei | $0 | dust exit only; `yfdai_v3_pools_26682540.json` |
| Other EX dossiers overlap | — | EX-01..EX-83 | — | none | only EX-67 covers YFDAI (grep extractables/pocs/reports) |

- **What caps total:** legacy YFDAI balance `L` (3.6065 YFDAI = $4.4483 gross ceiling),
  thin V2 slippage, conservative gas, and time/existing-holder race. Nothing bridges or
  scales it above the legacy balance.

## 7. Timing, locks and maturity

- **Gate:** none external/oracle/keeper; only conditions are `balanceOf(old_staking) > 0`,
  72h cliff (`cliffTime=259200`), and accrual time. Permissionless immediately; the wait
  cannot be shortened (no early-exit, no transfer of pending receipt, no borrow against
  pending claim; secondary market absent).
- **Locks >24h:** minimum cliff 72h, but fee break-even is **~10.25 days** for the 1.9925%
  round-trip fees ignoring DEX/gas (~14 days all-in; fork 10d/11d loss, 15d
  +0.00016188 ETH before gas). At 61 YFDAI full legacy accrual is **30.43 days** from
  deposit; exact maturity from live T0 `2026-12-22T01:06:35Z` = **2027-01-21T11:23:43Z**
  (30d dossier cycle matures 2027-01-21T01:06:35Z). At 1 YFDAI the maturity is
  5.09 years; nothing shortens it except larger capital (and larger capital lowers net
  YFDAI due to 1.5% deposit fee).
- **Dated calendar (UTC):**
  - **2026-12-22T01:06:35Z (T0):** preflight at block 26,682,540; if proceeding, private-mempool
    swap ETH→61 YFDAI and `deposit` (stage enter).
  - **2026-12-25T01:06:35Z (T0+72h):** cliff passes; still loss-making (~-$0.49 at 61 YFDAI
    at 10d/11d; break-even ~14d all-in).
  - **2027-01-05T~07:00Z (T0+~14d):** approximate all-in fee/DEX/gas break-even.
  - **2027-01-21T01:06:35Z (T0+30d):** pending = 3.555715 YFDAI, leaves 0.0508 legacy.
  - **2027-01-21T11:23:43Z (T0+30.43d):** full legacy L accrued; `claimDivs()` +
    `withdraw(credited)` + sell YFDAI→ETH; native ETH repatriation same block/day.
  - Stop/abort: if legacy balance drops before exit or expected net after gas <$5 (always
    at current state), do not execute; if holder race drains L, skip exit.
  - Note: the dossier's "30-day holding period" is a chosen PoC horizon, not a contract
    requirement; the contract only enforces >72h cliff.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: `claimDivs`/`withdraw` reverts if legacy balance drained or `pending + credited > balance` | H (existing holders can act) | H (loses gas/opportunity, not principal) | Preflight checks `poolBal >= pending+credited`, `getStakingAndDaoAmount=0`, codehash; private tx; monitor balance | Holder race can still drain before exit; claim reverts if L < pending |
| Smart contract: source/bytecode mismatch or hidden guard | L | H | Verified Etherscan source v0.6.12 + live codehash `0x72bbf4bf…`; fork execution; negative controls | None observed; source equivalence via Etherscan only |
| Market: YFDAI price/ETH price moves; thin V2 slippage | M | M | Use live `getAmountsIn`/fork quote, `EX67_MIN_ETH_OUT`, small size; ceiling already below $5 | ETH/YFDAI drop reduces already-subthreshold profit; wider pool could raise ceiling only if ETH>~$1663 or L increases |
| Execution: gas/basefee spike >~1.8–2.1 gwei; RPC/nonce failure; key handling | M | M | Preflight basefee print; `run.sh` chain-id/codehash/balance gates; dry-run default; private RPC; never store key | At 25 gwei gas > gross; failed tx loses gas only; key handling user-side |
| MEV/front-running: copycat deposit claims legacy first; sandwich of 61-YFDAI buy/sell | M | H (erases $2–4 edge) | Flashbots Protect / MEV Blocker / private bundle stages; check `balanceOf(old)` immediately before exit; split? (split increases fees) | Builder censorship; existing holders/other searchers still can claim first |
| Bridge: none (Ethereum→Ethereum) | L | L | No bridge in base path; native ETH gas; fallback bridge only if capital elsewhere | None in base path |
| Regulatory/legal: unauthorized protocol access characterization; jurisdiction/AML | L | M | Public permissionless contract, no KYC/allowlist on V2; user confirms jurisdiction; value dust | Legal risk dominates if value were material; not legal advice |
| Counterparty: owner/admin/upgrade | L | L | Contract non-proxy, codehash fixed; owner sweep blocked by `getStakingAndDaoAmount=0`; no pause | Owner could only transfer non-YFDAI ERC-20; no YFDAI access verified |
| Counterparty: existing stakers (24 holders) race | H | H | Monitor on-chain balance; act immediately at desired maturity; private tx | Unavoidable; holders have equal claim and may withdraw/claim at any time |

- **Worst-case loss:** principal at risk up to `0.051779 ETH` (~$76.60) if YFDAI price
  collapses/pool is drained or holder race leaves claim reverting; plus gas **$0.093–
  $0.111** per attempt (conservative), total worst case **~$76.8** (no bridge/flashloan
  fee). Smaller size 1 YFDAI worst case ~$1.35 but 5-year lock. Expected upside $2.31
  (30d) / ceiling $4.45 gross, so risk/reward is poor even before legal risk.

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`,
  `broadcast/script/Ex67Yfdai.s.sol`, `broadcast/test/Ex67YfdaiFork.t.sol`,
  `broadcast/foundry.toml`, `broadcast/unsigned_tx.json`, `broadcast/calldata.txt`.
  No vendored libraries; no secrets.
- **Exact commands (from `broadcast/`, env names only):**
  - Dry-run enter (no key): `export RPC_URL="<full-ethereum-mainnet-rpc>"; export ATTACKER_ADDRESS="<staker>"; ./run.sh --dry-run --stage enter`
  - Fork sim at block 26,682,540: `./run.sh --fork-sim` (archive RPC needed)
  - Dry-run exit after stake: `./run.sh --dry-run --stage exit`
  - Broadcast enter: `export PRIVATE_KEY="<key-in-env>"; export CONFIRM_BROADCAST="YES_BROADCAST_EX67"; export BROADCAST_RPC_URL="REDACTED"; ./run.sh --broadcast --stage enter`
  - Broadcast exit: same env, `./run.sh --broadcast --stage exit`; alternative `./submit.sh --stage enter|exit` requires the confirm env.
- **Preflight checks / abort conditions:** chain ID 1; codehash checks (old staking, YFDAI,
  pair); `cliffTime=259200`, fees 150/50, rewardRate 7200, `getStakingAndDaoAmount=0`;
  old balance >0; `EX67_STAKE_YFDAI` in `(0,200e18]`; fresh address for enter; exit
  requires depositedTokens>0, cliff elapsed, pending>0, pool covers pending+credited;
  broadcast requires confirm env, key, sender match, broadcast RPC chain 1, sender ETH
  balance > buy cost + 0.01 ETH buffer. Full list in `broadcast/README.md`.
- **Expected output:** preflight prints `legacy ceiling = 3.606511 YFDAI = $4.4483 gross
  -- BELOW $5`, 30d cycle net `~0.00163878 ETH = $2.4245 before gas`, days to accrue
  legacy `30.43`, all-in capital `~$76.75`; forge dry-run plans 3 enter txs (swap value
  51,779,227,907,062,900 wei, approve, deposit 61e18) with no broadcast; fork sim 3/3 PASS
  with logs in `evidence/fork_test.log`.
- **Simulation/fork evidence:** `evidence/fork_test.log` (positive 30d, wait grid,
  negative controls: no-stake roundtrip -305,605,350,009,799 wei; early withdraw reverts;
  owner sweep reverts; 3-day cycle -1,020,555,226,258,367 wei) at block 26,682,540;
  `evidence/broadcast_dryrun_preflight.log`; `evidence/calculations.json`.
- **Private-mempool submission:** command above with `BROADCAST_RPC_URL=REDACTED`
  (alt `https://rpc.mevblocker.io`; bundle alternative `eth_sendBundle` to
  `https://relay.flashbots.net`). Do not use public mempool.
- **Rollback/exit plan:** if enter buy lands but approve/deposit fails, hold/sell 61 YFDAI
  (roundtrip loses `0.0003056 ETH`); if deposit lands, wait >cliff and use exit; if
  `claimDivs` lands but withdraw fails, retry withdraw/sell; if sell minOut reverts, hold
  YFDAI and retry with minOut 1; if holder race drained legacy before claim, claim may
  revert—skip exit and sell principal (loss ~fees/slippage). No approvals beyond max to
  pool/router (can be revoked). Failed txs lose only gas.

## 10. Verdict and reasoning

**NO-GO · `no_go` · HIGH confidence.** Decisive numbers at block **26,682,540**:
- Legacy balance `3.606510658501163750 YFDAI`; gross **ceiling $4.4483** (below $5)
  before any fees/gas.
- 30-day 61 YFDAI cycle: gross **$2.4245**, conservative gas **$0.1111**, net **$2.3134**;
  max practical fork-grid net **$4.2881** at 1 YFDAI / 5.09-year lock; theoretical ceiling
  net **$4.3199**.
- All-in minimum capital **$76.71** (fits $500; no shortfall); lock **30.43 days**
  (maturity **2027-01-21T11:23:43Z**); flashloan impossible; one-shot/not loopable.
- **Dossier errors:** ETH/USD `$1,797.88` is wrong (actual Chainlink at its pin
  `$1,478.8681`), so `$2.9463 gross / $2.7708 net` is overstated; live gross/net are
  `$2.4245/$2.3134`. Breakeven base fee is ~1.8–2.1 gwei, not ~10× pinned base fee
  (~1.28 gwei); capital at risk is ~$76.7, not $92.8. Mechanism, balances, 30d PoC ETH
  result (`0.001638784890219102 ETH`) and 72h cliff are otherwise correct.
- **Decisive blocker:** gross ceiling < $5 at current ETH price/liquidity; the route is
  additionally a >30-day lock and one-shot with existing-holder race. Per brief, profit
  <$5 with no trivial loop → NO-GO.
- **What flips to GO:** ETH/USD above **~$1,663** (gross ceiling >$5; ~$1,780+ for
  >$5 net after fees/gas) while YFDAI/ETH pool price stays constant, or the legacy pool
  receives additional YFDAI (balance >~4.06 YFDAI for $5 gross at current price), or a
  deeper YFDAI venue/CEX price materially above on-chain quote, AND holder race remains
  favorable; even then category would be `maturity_gated` (30+ days) or `capital_gated`
  for the 1-YFDAI/5-year optimum, not executable now.
- **Residual caveats for parent:** source verified via Etherscan v0.6.12 (local bytecode
  hash matches); cross-chain YFDAI siblings and CEX liquidity UNVERIFIED; small gas
  priority fee unknown; full-drain 30.43d vs dossier 30d minor; package dry-run/fork
  tested, no secrets/broadcast.

## 11. Evidence index

| File | Contents / block |
|---|---|
| `evidence/block_26682540.json` | raw Ethereum header at pin (hash, timestamp 2026-12-22T01:06:35Z, baseFee 82,329,129 wei) |
| `evidence/block_26680785.json` | raw Ethereum header at dossier pin 26,680,785 |
| `evidence/live_state_26682540_raw.json` | raw RPC reads at 26,682,540: balances, holders, fees, pair reserves, Chainlink, router quotes, siblings, codes/liveness |
| `evidence/liveness.json` | chain ID 1 and blocks 26,682,535–26,682,540 progression |
| `evidence/code_hashes.json` | code sizes/keccak at dossier and live pins (all unchanged) |
| `evidence/YfDAIstaking_old_verified.sol`, `evidence/YfDAIfinance_verified.sol` + source_meta | verified deployed sources (YfDAIstaking v0.6.12, YfDAIfinance v0.6.7) |
| `evidence/sibling_balances_26682540.json`, `evidence/pool_venues_26682540.json`, `evidence/yfdai_v3_pools_26682540.json` | all lineage sibling YFDAI balances and V2/V3/Sushi venue checks |
| `evidence/calculations.json` | exact arithmetic: ceiling, 30d cycle, wait grid, gas, capital, maturity, dossier differences |
| `evidence/fork_test.log`, `evidence/fork_test_source.sol` | Foundry fork at 26,682,540: 30d cycle, 9-size wait grid, 4 independent negative controls; 3/3 PASS |
| `evidence/broadcast_dryrun_preflight.log` | `run.sh --dry-run --stage enter` preflight + forge script simulation (no key/broadcast) |
| `evidence/exit_and_bridge_checks.json`, `evidence/funding_exit_routes.md` | ETH→chain/chain→ETH routes, fees, time, minimum, fallbacks, gas token, net |
| `evidence/UNVERIFIED.md` | exact blockers for cross-chain sweep, future holder race, CEX quote, priority fee, multi-decade optimum, source equivalence details |

**UNVERIFIED blockers:** (1) cross-chain YFDAI siblings beyond Ethereum (no multi-chain
RPC/verified deployment list); (2) future existing-holder claims/withdrawals (adversarial
off-chain behavior); (3) CEX/OTC YFDAI price/liquidity; (4) exact priority fee/tip;
(5) multi-decade S→0 theoretical optimum (formula-only); (6) exact Etherscan source
build reproduction beyond metadata/live codehash. All decisive claims (live balance,
parameters, negative controls, 30d PoC, grid, exit quote, ETH price, holder race risk)
are verified at block 26,682,540.
