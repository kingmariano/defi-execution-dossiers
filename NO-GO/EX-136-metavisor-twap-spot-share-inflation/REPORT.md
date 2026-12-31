# EX-136 — Metavisor (`MVR-WMATIC/USDC-500-A` TWAP/spot share inflation) — Polygon

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T22:26:00Z / Polygon block `99628950`
**Dossier:** `extractables/executable_now/EX-136-metavisor-twap-spot-share-inflation.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The bug is still live: `MetavisorManagedVault.deposit()` checks the 60-second TWAP ±2.5%
band but `computeShares()` values the deposit and vault reserves at raw `pool.slot0()` tick.
On the Polygon vault (`0x0c01...84db`, implementation `0x9617...7C18`), idle USDC is
`51.739092` and the out-of-range position is 100% WPOL (`34.6278` WPOL). A Balancer V2
zero-fee flash loan of `805,000 WPOL + 400 USDC` moves spot +2.49% (within band), deposits
800,000 WPOL at the inflated tick, restores spot, withdraws, repays, and leaves **0.773030
USDC gross** (fresh fork at block `99628950`). After Polygon gas (`0.5087 POL` = $0.0292),
0.0001 ETH funding, and Relay USDC→ETH exit, the **all-in net now is $0.6534** (leftover POL
marked to market $0.6799). The absolute mathematical ceiling before any manipulation cost
is **$1.267** (`Y·(k−1)/k`, `Y = 51.739092 USDC`, `k < 1.0251`), so no size, flash lender or
loop can reach the $5 GO bar. **NO-GO — economically sub-threshold**; min capital is $0.16
(well under $500), so the blocker is purely the profit ceiling.

## 1. Dossier re-derivation against live state

- **Protocol / chain:** Metavisor Automated Liquidity Vault; Polygon chain ID 137.
- **Addresses and code at fresh pin `99628950`** (`evidence/live_state_ex136.json`):
  - Vault clone `0x0c01151D4c9A35bd1A0B6De554fB6d04dc5984db` (45 B EIP-1167, codehash
    `0xa79495b160aca0c95f11cfd8cd59ddedb83b6dad7a213e9691d818da553f7efc`).
  - Implementation `0x9617Ec98f57586b44a7EF0c6ac25C61988597C18` (20,637 B, codehash
    `0x8d0387b1068e435408c8131ef1420cf4a3464d26aa4efca4354ce6a5b0e9faae`).
  - Helper library `0x498f869cdfa59076c11fed54212bcd30ababe6d2` (2,670 B, codehash
    `0xd6c31af944ac65b8da64e177145e4b29067afbb6ece9e292b8ec7827e26be6f9`).
  - Registry `0x25f47fEF4D6471a8b9Cb93197E1bdAa4a256EE23` (codehash
    `0x23e72bbde362a95e4989c691f7ed748d3a36ac179837f2fd356f624b40be0608`).
  - Pool `0xA374094527e1673A86dE625aa59517c5dE346d32` (codehash `0x230cadda...8cedca`),
    token0 WPOL `0x0d500B...f1270` (18 dec, symbol `WPOL`), token1 USDC.e
    `0x2791Bca...4174` (6 dec).
  - These hashes match the dossier and the verified solc `0.8.19+commit.7dd6d404` optimizer
    200 + viaIR compilation evidence (`evidence/compile_equivalence.json`, copied from the
    dossier harness evidence; source snippets in `evidence/verified_source_snippets.json`).
- **Verified source path:** `MetavisorManagedVault.deposit()` has
  `nonReentrant validateTwap`; `validateTwap` calls `isTwapWithinThreshold(pool, twapInterval,
  priceThreshold)` from `UniswapInteractionHelper` (lines 202–221). That check only requires
  `floor(priceCurren*10000/priceBefore) <= priceThreshold` and vice versa, where
  `priceCurren` is from current `slot0` and `priceBefore` from
  `TickMath.getSqrtRatioAtTick((tickCumulatives[1]-tickCumulatives[0])/twapInterval)`.
  `computeShares()` uses the raw `slot0` current tick to price `amount0Max`, `reserve0` and
  `reserve1`; no TWAP is used in share accounting. `deposit(...,0,0)` and
  `withdraw(...,0,0)` accept zero min amounts. No pause; `openDeploy=false`,
  `openRescale=false`; owner EOA `0xb133...7f12` is not needed.
- **Live state at fresh pin:**
  - Pool: `sqrtPriceX96 = 18830979847126455609140`, `tick = -305063`,
    `liquidity = 127,405,868,310,166,428`, fee `500`, tickSpacing `10`; pool balances
    `1,363,871.029032896432570009 WPOL` and `28,747.904312 USDC`.
  - `observe([60,0])` tickCumulatives `[-45,109,159,674,075, -45,109,177,977,855]`
    difference `-18,303,780`; 60s TWAP tick `int(-18,303,780/60) = -305063` = current tick
    (spot/TWAP ratio 1.0000 at pin).
  - Vault: `totalSupply = 93,110,496`; `ticksData = (-278050, -275050)` (range ~27,000
    ticks above current tick, so position 100% token0); `getVaultStatus()` =
    `[34,627,837,554,368,968,671 WPOL raw, 0, 0, 0, 228,056,305,241,889]`; idle WPOL
    `128,191` raw; idle USDC `51,739,092` raw ($51.739092); `vaultSpec` from
    registry = `(150, 15, 60, 10250)`; registry `openDeploy=false`, `openRescale=false`,
    `swapPercentage=5000`, feeNumerator `2000`, feeReceiver/owner `0xb133...7f12`.
  - Gas at pin: `eth_gasPrice = 276,000,100,203 wei` (276 gwei); block timestamp
    `1798148958`.
- **Fresh fork execution** (`evidence/fork_sweep_fresh.log`,
  `evidence/attacker_contract_fork.log`, exact package source
  `broadcast/src/MetavisorAttacker.sol`): at block `99628950` the atomic Balancer path
  succeeded with profit `773,030` USDC raw at D=800,000 WPOL, and 9/9 deposit-size sweep
  tests passed. Attack deploy gas `1,127,567` + attack gas `715,489` = `1,843,056` total.
- **Difference table (dossier vs fresh live):**

| Item | Dossier (pin 99540195) | Fresh (pin 99628950) | Difference |
|---|---|---|---|
| Pool tick / sqrt | `-305056` / `18837101525244564829887` | `-305063` / `18830979847126455609140` | minor market drift (7 ticks) |
| TWAP 60s tick | `-305056` | `-305063` | equals spot at both pins |
| Vault totalSupply / position / idle USDC | 93,110,496 / 34.6278 WPOL / 51.739092 USDC | same | state unchanged |
| `vaultSpec` | `(150,15,60,10250)` | `(150,15,60,10250)` from **registry** `vaultSpec(vault)` | dossier omitted that getter lives on registry; calling `vaultSpec()` on vault reverts |
| Own-capital fork profit | $0.824852 at 10,000 WPOL; $0.681374 at 3,826 | Balancer flash fresh: 0.683390 at 10,000; 0.773030 at 800,000 | fresh optimized size via zero-fee flash better; all <$5 |
| Aave 5 bps net | ~$0.3585 at 10,000 | exact math: 5 bps on ~$1,023 = ~$0.511 fee → ~$0.172 net; at D=800k fee ~$22.9 > gross | dossier Aave estimate directionally right; Aave infeasible at scale |
| Gas arithmetic | "1,042,463 × 275 gwei = 0.000286677325 POL = $0.0000162" | correct formula: `1,042,463×275e9 = 2.86677e17 wei = 0.286677325 POL = $0.0162`; fresh `1,843,056×276 gwei = 0.50868364 POL = $0.02917` | **dossier off by 1000× on gas** (still tiny, net $0.6534) |
| Pool reserves | WPOL 1,363,917.8936 / USDC 28,771.3624 | WPOL 1,363,871.0290 / USDC 28,747.9043 | minor drift only |
| Exit | dossier counted own capital marked at WPOL price | Live Relay USDC→ETH exit: `0.773030 USDC → 0.000475819847136588 ETH = $0.7448` (fee+impact $0.0284) | all-in exit cost included; net now $0.6534 |
| Flashloan | dossier evaluated Aave 5 bps | Balancer V2 zero-fee flash tested and profitable gross 0.77303 | fresh improvement, still far <$5 |

**Bug still present / reachable:** yes. `validateTwap` passes at the manipulated target
sqrt; `deposit`/`withdraw` succeed; no pause/role/allowlist gate; no victim or oracle action
needed. The exploitable condition is permissionless and atomic today, but economically
sub-threshold.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Polygon gas:** Relay v2 quote (`evidence/bridge_quotes_relay.json`,
  `eth_0001_to_poly_native` request amount `100000000000000 wei = 0.0001 ETH`): input
  `0.0001 ETH` ($0.15653 at ETH $1565.30) → output `2.167380243997989178 POL` (minimum
  `2.062262302164086703 POL`), impact `$0.032079` (20.5% due fixed fee), time **1 s**.
  Polygon exploit gas consumes `0.5086836406797404 POL` ($0.02917); leftover
  `1.6586966033182486 POL` returns via Relay to native ETH `0.000043829494410067 ETH`
  (minimum `0.000041677466234532 ETH`, impact `$0.026728`, 4.5 s;
  `evidence/relay_leftover_pol_quote.json`). Fallback: keep leftover POL for future Polygon
  gas, or use another bridge/CEX; no minimum-size failure at 0.0001 ETH (quote returned
  executable min).
- **Polygon profit → Ethereum:** primary Relay v2 `0.773030 USDC.e` (Polygon token
  `0x2791...4174`) → native ETH `0.000475819847136588 ETH` (minimum
  `0.000455454757679142 ETH`, fee+impact `$0.028416`, time **4 s**). At ETH $1565.30 that
  output is `$0.74480`. Alternative Relay to Ethereum USDC: `0.731572 USDC` (min `0.700261`,
  impact `$0.041493`, 4 s) = `$0.73136`; slightly worse. Fallback: keep USDC.e on Polygon
  (deep Curve/Uniswap liquidity, canonical bridged asset), or swap to native USDC then bridge
  / CEX. No lock or minimum issue for `0.773030 USDC` (quote min returned).
- **ETH treasury all-in:** ETH flows: −`$0.15653` funding input −`$0.00351` origin
  funding-tx gas (32,433 gas × 69,138,833 wei) + `$0.06861` leftover POL→ETH + `$0.74480`
  USDC→ETH exit = **$0.65337 net**. Polygon gas (`$0.02917`) is paid out of the bridged
  POL (reducing leftover from 2.167 POL to 1.659 POL); funding impact `$0.03208` and
  leftover return impact `$0.02673` are embedded in the POL in/out values. Leftover POL
  marked to market instead of returned: `$0.6799`. See `evidence/calculations_ex136.json`.
- **Failure modes:** Relay solver delay/quote expiry (retry or USDC fallback; existential
  funds bounded to $0.16 funding input), USDC.e ⇄ USDC conversion if alternative route
  (canonical bridged USDC has deep exit and direct Relay support), Polygon finality/reorg
  risk minimal at 4s solver settlement. No L1 data fee applies to Polygon PoS gas (POL is
  the native gas token; Relay fees already include execution).

## 3. Private mempool / front-running

- **Polygon PoS:** there is no permissionless Flashbots-style relay equivalent to Ethereum
  mainnet; use a protected/private RPC (bloXroute Polygon protected endpoint, dRPC protected
  endpoint, or your own node) set as `RPC_URL` for `broadcast/submit.sh`; submission command:
  `CONFIRM_BROADCAST=YES_I_UNDERSTAND_BROADCAST RPC_URL="$POLYGON_PRIVATE_RPC" PRIVATE_KEY="$PRIVATE_KEY" ./submit.sh`.
  Mempool is public on default RPCs; do not use a public endpoint for broadcast.
- **Package ordering:** `Exploit.s.sol` deploys `MetavisorAttacker` then calls
  `attack()`; `attack()` is `onlyOwner` so a copycat cannot call the deployed contract, but
  a searcher could copy the vulnerability using their own contract after seeing either tx.
  The exploit itself is atomic inside `attack()` (Balancer flash → manip → deposit → restore
  → withdraw → repay), so no interleaving inside the profitable transaction is possible;
  copying only denies profit (no principal at risk because the flash loan is atomic). A
  reverted/denied attack costs only gas (~$0.029) and funding bridge fees (~$0.032).
- Because expected net is only ~$0.65, rational MEV competition is negligible; still use a
  protected endpoint as good practice.

## 4. Flashloan feasibility

1. **Atomic flashloan of required assets — FEASIBLE (tested/fork-proven):**
   - **Selected provider:** Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8`,
     interface `flashLoan(IFlashLoanRecipient, IERC20[] tokens, uint256[] amounts, bytes)`.
     Live balances at pin (`evidence/lenders_ex136.json`): WPOL
     `869,208.875644342079599832`, USDC `399,523.482214`; flash fee **0%**
     (`feeAmounts=0` verified in fork). Borrowed: `805,000 WPOL` (`800,000` deposit +
     `5,000` buffer, 805,000 ≤ 869,208.88) + `400 USDC` (0.400 ≤ 399,523.48). Exact
     repayment = same amounts (0 fee). Fork test at pin `99628950`:
     `profit = 773,030 USDC raw` (`0.773030 USDC`), gas `1,843,056` total. This is the
     best feasible path.
   - **Aave V3 Polygon Pool** `0x794a61358D6845594F94dc1DB02A252b5b4814aD`:
     `FLASHLOAN_PREMIUM_TOTAL() = 5` bps (live); aWPOL `0x6d801...ea97` underlying
     liquidity `28,308,031.973041716541249952 WPOL`; aUSDC `0x625e...4cd` underlying
     `1,727,880.582658 USDC`; interface `flashLoanSimple`/`flashLoan`. Exact math at D=10k
     (borrow 11,000 WPOL + 400 USDC ≈ $1,022.8): premium `0.0005×1,022.8 = $0.5114` vs
     gross `$0.6834` → net ~`$0.172` before gas; at D=800k borrow notional
     `~$45.9k`, premium `~$22.95` vs gross `$0.773` → net negative. **Economically
     infeasible** at scale; rejected.
   - **Uniswap V3 WPOL/USDC 0.05% pool** (`0xA374...6d32`): flash fee is the pool fee
     (0.05% = 5 bps) on borrowed amounts, same ~$22.9 cost at D=800k and ~$0.51 at D=10k
     → net negative at scale; not selected.
   - **Morpho/Euler/other lenders:** not needed; even a hypothetical zero-fee unlimited
     lender cannot exceed the absolute share-accounting ceiling of `$1.267` gross before
     manipulation cost (see §6), which is < $5. No lender can make this GO.
2. **Acquisition-only flashloan:** `computeShares` requires depositing `800,000 WPOL`
   (~$45.3k) while the manipulation needs `~$368 USDC` swap input; Balancer simultaneously
   borrows both assets; borrowing only WPOL still needs own `~400 USDC` (min capital ~$400,
   still <$500) but yields the same or slightly lower net `$0.65` after funding; no
   improvement. Borrowing only USDC cannot acquire the WPOL deposit position. Not selected.
3. **LP/receipt/PT token flashloan:** vault share `MVR-WMATIC/USDC-500-A` is **not listed on
   Aave** (`getReserveTokensAddresses(vault)` returns zero aToken/stable/variable debt words
   at `0x69FA...654`), has **no Uniswap V3 pool** vs WPOL or USDC at any fee tier
   (`0x1F984...F984` `getPool` returns zero for fees 100/500/3000/10000), and Balancer Vault
   holds `0` of it. No secondary market, no flashloan source; even if borrowed, burning
   borrowed shares to withdraw cannot be repaid in shares without re-depositing, which
   destroys the edge. Not applicable.
4. **Flashloan + collateralized loop:** no lending market accepts the vault share as
   collateral, no protocol accepts it, and there is no profitable loop: every pass' profit
   is `(k−1)/k ×` idle USDC withdrawn, and total idle USDC is `$51.739092`; the geometric
   sum over all passes is bounded by `Y(k−1)/k = $1.2669` before manipulation costs, and
   one optimized pass consumes ~99.9% of idle USDC (withdraw `51.679128 USDC` at D=800k,
   leaving ~$0.06 idle). A second pass yields ≤~$0.0015. Not loopable (`loopable=false`,
   `loops=0`).
5. **Cross-chain / non-atomic variant:** not needed; exploit is atomic on Polygon; cross-chain
   only for gas funding (0.0001 ETH → POL, 1s) and profit exit (USDC → ETH, 4s), non-atomic
   but bounded to `$0.16` funding; cross-chain adds risk and reduces net, does not unlock
   more value.
6. **Final determination: feasible** — Balancer V2 WPOL/USDC zero-fee flash, exact repayment
   proven on fork; `verdict.json` `flashloan_feasible=true`,
   `flashloan_provider="Balancer V2 Vault 0xBA12222222228d8Ba445958a75a0704d566BF2C8 (0% fee, 805,000 WPOL + 400 USDC fork-tested; Aave V3 5 bps rejected economically)"`,
   `flashloan_fee_usd=0`. Even with this free loan, net all-in is `$0.6534 < $5` → NO-GO.

## 5. Minimum capital and loopability

- **All-in minimum capital:** Balancer flash principal = `0` (borrowed 805,000 WPOL + 400
  USDC, repaid same tx, zero fee). Need Polygon gas `0.50868364 POL` ($0.02917) and bridge
  funding: `0.0001 ETH` input ($0.15653) + Ethereum funding deposit-tx gas ~`0.00000224 ETH`
  ($0.00351) = **$0.1600** minimum treasury outlay (leftover POL returned later). Fits
  `$500` by >3000×. No lock; no principal at risk. If POL gas is pre-funded on Polygon,
  marginal capital is `$0.029`.
- **Loopability:** `loopable=false`, `loops=0`; binding constraint is vault idle USDC
  (`51.739092 USDC`) and the TWAP-band formula. Single optimized pass: gross `$0.77280`;
  USDC→ETH exit `$0.74480` (exit fee+impact `$0.02842`); funding net cost `$0.09143`
  (`$0.15653` input − `$0.06861` leftover POL→ETH + `$0.00351` origin gas, including
  `$0.02917` Polygon gas and `~$0.0588` bridge fee/impact); **all-in net `$0.65337`**. A second pass can take
  at most `~$0.0015` (remaining idle $0.06); cumulative across all passes is mathematically
  capped at `$1.2669` gross before manipulation costs. Stop condition: idle USDC depleted or
  `validateTwap` fails; contract is not designed to loop and looping is not economically
  meaningful.

## 6. Maximum profit and siblings

- **Optimized size / ceiling:**
  - Idle token1 `Y = 51,739,092` raw = `$51.739092`; vault token0 position `X = 34.6278
    WPOL × $0.05662 ≈ $1.96`. Threshold is `floor(priceNow*10000/priceTwap) <= 10250`, so
    `k = priceNow/priceTwap < 1.0251`. Share math profit:
    `P(A) = A(k−1)Y / (kX + Y + kA)`, monotonically increasing to `Y(k−1)/k =
    51.739092×0.0251/1.0251 = $1.26685` as `A→∞`, **before** manipulation cost. This
    absolute ceiling is `< $5` by 4×; no trade size or lender can cross the bar.
  - Fork sweep of Balancer zero-fee flash sizes (USDC raw): 1,000 WPOL → 243,111; 3,826 →
    563,559; 5,000 → 605,798; 10,000 → 683,390; 20,000 → 726,963; 50,000 → 754,867;
    100,000 → 764,482; 300,000 → 770,984; **800,000 → 773,030 (optimal within Balancer's
    869,208.88 WPOL)**. Fresh gross profit `$0.77280`; all-in net after exit/funding/gas
    `$0.6534`. `max_profit_usd = 0.6534` (best feasible net now within budget; even the
    no-cost theoretical bound `$1.2669` gross is far below $5).
  - The ~$1.267 ceiling vs actual $0.773 gross gap is manipulation cost: round-trip 2.49%
    spot move + 0.05% pool fee + WPOL buyback; manipulation alone costs ~$0.36–$0.40, plus
    buyback ~$0.08 at D=800k. Any zero-fee lender shares this cost.
- **Sibling table (refreshed live at fresh pins; `evidence/siblings_fresh.json`):**

| Target | Chain / pin | Vault / pool | TotalSupply; idle token1 | Theoretical bound `Y(k−1)/k` | Status / evidence |
|---|---|---|---|---:|---|
| **EX-136 main vault** | Polygon 99628950 | `0x0c01...84db` / `0xA374...6d32` | 93,110,496; 51.739092 USDC | $1.2669 | Live; fork net $0.6534; NO-GO |
| Metavisor vault A (USDC/WETH) | Ethereum 26703150 | `0x4B3E...8CDF` / `0x88e6...5640` | 1,394,914,733,095,377,171; idle 0.029434 WETH ($46.06) | $1.1278 | Idle exists but pool depth 9.596M USDC/31,231 WETH; 2.5% move costs ~$340 (dossier + live liquidity), no profit; NO-GO |
| Metavisor vault B (USDC/USDT) | Ethereum 26703150 | `0x5A1a...10b9` / `0x3416...27c6` | 7,422,493; idle0=0, idle1=0 | $0 | No idle token1 to steal; position 1.06 USDC/6.36 USDT, tiny; NO-GO |
| Metavisor vault C (token/WETH) | Ethereum 26703150 | `0xb243...3A2` / `0x824a...0673` | 0; idle 0 | $0 | Zero supply/position; no target |
| Metavisor USDT/BUSD | BSC 141297200 | `0x58E6...C4E3` / `0xc98f...718f` | 228.11e18; idle 61.999857 BUSD | $1.5180 | Bound <$5 before manipulation; pool 34.2k USDT/10.4k BUSD deep, manipulation cost > bound; NO-GO |
| Metavisor USDC/WBNB | BSC 141297200 | `0x37A5...7232` / `0x5289...fec` | 0; idle 0 | $0 | Zero supply/idle; no target |
| Metavisor OP/USDC | Optimism 161276380 | `0x7Af8...80d3` / `0x1c31...1d36` | 26,440,991; idle 6.249169 USDC (idle0 0.000040463 OP) | $0.1525 | Bound <$0.16 before manipulation; pool 58.1k OP/6.83k USDC; NO-GO |
| Metavisor WETH/USDC | Arbitrum 536414195 | `0xA246...7411` / `0xc31e...443` | 19,417; idle0 0.00001 WETH, idle1 0 | ~$0.0000003 | Dust; gvs zeros; NO-GO |

  All 8 vaults across 5 chains (Ethereum 3, BSC 2, Polygon 1, Optimism 1, Arbitrum 1) use
  the same immutable implementation/helper; registry `getAllVaults()` on each chain matched
  this list. Grove/other chains: none. Duplicate/overlap check: `pocs/INDEX.csv` has only
  EX-136 for Metavisor; no prior EX-01…EX-83 report mentions Metavisor/TWAP vault; no
  duplicate with other EX dossiers. Largest sibling idle token1 is BSC $61.9999 BUSD with
  bound $1.518 <$5; nothing can reach $5.
- **Cap:** idle token1 USDC (51.74) and ±2.5% TWAP band; exit not liquidity-limited (USDC
  deep, Relay exits, but fixed costs ~$0.09 reduce net).

## 7. Timing, locks and maturity

- **Gate:** none beyond pool/TWAP state; no epoch/keeper/oracle print/victim action. At pin
  spot = TWAP so `validateTwap` passes at start and at the manipulated target (verified in
  fork) and after restore. Any block with same state qualifies; pool drift by a few ticks
  changes little because the target is computed dynamically from `sqrt0` and the helper
  recomputes TWAP at deposit; if TWAP diverges from spot by >~2.5%, the attack simply
  reverts (no partial state).
- **Locks/maturity:** `maturity_days=0`, `maturity_date=""`; atomic transaction, no lock.
- **Dated calendar (T0):** T0 preflight codehash/liquidity/spec on Polygon RPC; T0+0s Relay
  ETH→POL `0.0001 ETH` (~1 s); T0+~10s deploy `MetavisorAttacker` then `attack()` on
  Polygon via protected RPC (~1–2 s block); T0+~1min Relay USDC.e→ETH `0.773030` (~4 s);
  T0+~2min return leftover POL → ETH (~4.5 s) or keep as gas; T0+~3min profit in ETH
  treasury. Total <5 min; no wait permitted/needed. Shortening/bypass irrelevant (no lock).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: vault/helper/pool codehash changed or implementation upgraded | L | H | Preflight codehash checks in `run.sh`; clone target points to immutable vaultMaster; abort on mismatch | Very low |
| Smart contract: `validateTwap` reverts after manipulation (pool/TWAP drift, expired block state) | M | L | Attack atomic; target computed from live `sqrt0` (factor 1.012380, ratio 1.0249 ≤ 1.025); revert leaves no partial state, loss gas only | Gas ~$0.03 |
| Smart contract: `computeShares`/vault logic differs or idle reserve swept/withdrawn by others | L | M | Live reads of vaultSpec, idle USDC ≥50 USDC, codehash; fork-tested exact source; preflight abort | Low |
| Market: WPOL/USDC price moves / thin pool depth changes manipulation cost or profit | M | L | Fresh fork sweep at pin; profit margin only $0.77 so drift can flip to loss; preflight live dry-run; NO-GO anyway | Loss bounded to gas/funding ~$0.09 |
| Market: idle USDC reserve reduced by other users' withdrawals before attack | M | M | Any withdraw reduces Y (top of vault) proportionally; preflight `vault USDC >= 50e6`; NO-GO expected profit already <$5 | Low impact; still NO-GO |
| Execution: gas spike (276 gwei), RPC failure, nonce/order conflict, deploy+attack multi-tx | M | L | Use protected RPC, gas priced 400 gwei max, 1.4M/0.9M gas limits, atomic attack; if deploy succeeds and attack reverts, abandon contract (gas only) | ~$0.03–0.09 |
| MEV/front-run: copycat sees exploit/deploy and copies or denies | M | L | Protected RPC; `attack()` onlyOwner; atomic flash tx; copycat cannot steal flash principal; loss bounded to gas/funding | ~$0.09 |
| Bridge: Relay solver delay/quote expiry/rate limit; USDC.e bridge asset | M | L | Captured min outputs; fallback Relay USDC→ETH USDC (0.731572) or keep USDC.e on Polygon; funding bounded to $0.16; $0.77 profit small but no principal at risk | Funding ≤$0.16 |
| Bridge: USDC.e depeg/bridge contract failure | L | L | USDC.e canonical PoS bridged USDC with deep liquidity; alternative native USDC swap/Curve; no long lock | Low |
| Regulatory/legal: token classification / sanctions / CEX fallback | L | L | Self-custody DEX/Relay only; no CEX required; lawful jurisdiction | Low |
| Counterparty/admin: registry owner EOA, feeReceiver, upgrade/parameter change | L | L | Exploit unprivileged; preflight spec/codehash; no owner dependency | Low |
| Token behavior: WPOL/USDC standard, no fee-on-transfer | L | L | Verified live balances/fork transfers; balance-delta math in vault | Low |
| Flashloan/liquidity: Balancer WPOL balance insufficient or fee changes | L | M | Live balances 869,208.88 WPOL / 399,523.48 USDC; preflight thresholds 805k/400; fee 0 confirmed in fork; Aave fallback is uneconomic | Low |
| Worst-case loss if attempted: gas 0.5087 POL ($0.0292) + funding input 0.0001 ETH ($0.1565, mostly recovered as POL; round-trip fees ~$0.059) + origin tx gas (~$0.004) + possible slippage/bridge revert ≈ **$0.09–$0.16**; flash principal always atomic/never at risk; upside only $0.65, so risk/reward not worth it | — | — | NO-GO; do not broadcast; if broadcasting as audit test, cap funding at 0.0001 ETH and use protected RPC | ≤$0.16 |

## 9. Execution package

- **Files:** `broadcast/README.md` (commands, addresses, expected output, abort conditions,
  private-mempool route, exit/rollback), `broadcast/run.sh` (dry-run default, preflight
  checks including codehash/Balancer liquidity/vaultSpec/idle USDC, guarded `--broadcast`),
  `broadcast/submit.sh` (requires `CONFIRM_BROADCAST`), `broadcast/foundry.toml`,
  `broadcast/src/MetavisorAttacker.sol` (atomic Balancer flash, dynamic target
  `sqrt0×1.012380`, 800,000 WPOL deposit, 5,000 WPOL buffer, 400 USDC borrow, profit
  forwarded to owner), `broadcast/script/Exploit.s.sol` (Forge script reading
  `PRIVATE_KEY` from env; deploys and calls `attack()`), `broadcast/unsigned_tx_deploy.json`
  (chain 137, freshly compiled creation bytecode, gas 1.4M, maxFee 400 gwei),
  `broadcast/unsigned_tx_attack.json` (`attack()` selector `0x9e5faafc`, gas 0.9M, maxFee
  400 gwei; `to` placeholder).
- **Env vars (names only):** `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`. Never commit
  values; scripts never print keys.
- **Exact commands (from `broadcast/`):**
  ```bash
  # dry-run / audit reproduction (no broadcast)
  RPC_URL="$POLYGON_RPC" PRIVATE_KEY="$PRIVATE_KEY" ./run.sh
  # broadcast only with explicit confirmation (NO-GO recommendation: do not)
  CONFIRM_BROADCAST=YES_I_UNDERSTAND_BROADCAST RPC_URL="$POLYGON_PRIVATE_RPC" PRIVATE_KEY="$PRIVATE_KEY" ./submit.sh
  ```
- **Preflight checks / abort conditions:** chain id 137; implementation/helper/pool
  codehash; Balancer WPOL ≥805,000e18 and USDC ≥400e6; registry `vaultSpec` threshold
  10250; vault idle USDC ≥50,000,000 raw; explicit confirmation env. See README for full
  list.
- **Expected output:** `Profit(USDC, 773030)` and `0.773030 USDC` received by broadcaster
  EOA at pinned state; ~1,843,056 gas (~0.5087 POL = $0.0292); explorer links in README
  (`polygonscan.com`).
- **Simulation/fork evidence:** `evidence/fork_sweep_fresh.log` (9/9 sizes pass, max
  $0.773030 gross at 800k); `evidence/attacker_contract_fork.log` (exact package contract
  `attack()` PASS, profit 773,030 raw, gas 1,843,056 total).
- **Private-mempool submission:** set `RPC_URL` to a protected Polygon RPC (bloXroute/dRPC
  protected or own node); run `submit.sh`.
- **Rollback/exit plan:** `attack()` atomic; failure reverts all Balancer/pool/vault state
  with no approvals or tokens left; if deploy succeeds but attack fails, abandon deployed
  contract (loss = deploy gas only). If attack succeeds, send USDC profit through Relay
  USDC.e→native ETH and optional POL→ETH; no residual funds in contract (forwards all USDC
  profit to owner). Never broadcast for profit given NO-GO.

## 10. Verdict and reasoning

**NO-GO — `no_go`.** Decisive verified blockers:
1. **Economics / $5 threshold:** fresh live fork at block `99628950` gives a maximum gross
   `0.773030 USDC` (`$0.77280`) with the best feasible zero-fee Balancer V2 flash loan
   (805,000 WPOL + 400 USDC). Exit to ETH yields `$0.74480` (fee+impact `$0.02842`);
   funding input `$0.15653` − leftover POL→ETH `$0.06861` + origin gas `$0.00351` nets
   `$0.09143` (including `$0.02917` Polygon gas); **all-in net `$0.6534`**. The absolute mathematical ceiling
   before any manipulation cost is `$1.26685`, still far below `$5`. No size, lender or loop
   can make this GO.
2. **Aave V3 / other fee lenders worse:** 5 bps on the required notional is ~$0.51 at D=10k
   and ~$22.9 at D=800k, wiping out gross; Balancer V2 zero-fee is the only feasible lender
   and still yields only $0.65 net.
3. **Looping:** non-loopable; profit per pass is `(k−1)/k ×` idle USDC withdrawn; single
   optimized pass consumes ~99.9% of `$51.739` idle USDC; total over any passes ≤`$1.267`
   gross and decays to ~$0.
- **What would flip the verdict:** a much larger idle token1 USDC reserve (roughly > $200+
  at this band/cost, or >$5 net) in this vault or a sibling with equally shallow pool depth;
  a higher `priceThreshold`/longer exploitable band or zero manipulation cost; or a
  substantially lower-cost bridge/exit (currently ~$0.09 fixed against <$1 gross, ~12%).
  None exists at live state (largest sibling idle is BSC ~$62 BUSD with deep stable pool
  and <$1.52 bound).
- **Residual caveats:** `vaultSpec` lives on registry not vault (dossier imprecision);
  dossier gas arithmetic was 1000× too low (still small vs ceiling); Bridge/Relay quotes are
  live API snapshots to be re-quoted; no UNVERIFIED blockers for the core path (all exact
  live reads and fork proofs completed). Min capital $0.16 ≤ $500, so capital is not the
  blocker; profit is.

## 11. Evidence index

- `evidence/live_state_ex136.json` — raw RPC reads at Polygon block `99628950`
  (`0xd3c467...0b37`, timestamp 1798148958): block/gas, code hashes/sizes, pool slot0/liquidity/
  observe, vault state/getters/balances, registry/vaultSpec/owner, Aave/Balancer lender
  balances, listing checks, gas price.
- `evidence/compile_equivalence.json` — solc 0.8.19 viaIR-200 deployed bytecode hashes
  matching the live impl/helper at all five chains; `evidence/verified_source_snippets.json`
  — verified source excerpts for `computeShares`, `isTwapWithinThreshold`, `deposit`,
  `withdraw`, `validateTwap`, and registry `vaultSpec`.
- `evidence/fork_sweep_fresh.log` — 9 Balancer flash deposit-size tests at pin; all PASS;
  optimal D=800,000 → profit 773,030 USDC raw.
- `evidence/attacker_contract_fork.log` — exact broadcast `MetavisorAttacker.sol` attack
  fork test at pin (profit 773,030 raw, gas 1,843,056; deploy-only gas 1,127,567 in
  `live_state`/calculation derivation).
- `evidence/calculations_ex136.json` — full fresh arithmetic: theoretical ceiling
  `$1.26685`, gross `$0.77280`, exit `$0.74480`, funding/POL costs, net full repatriation
  `$0.6534` / MTM `$0.6799`, min capital `$0.16`.
- `evidence/bridge_quotes_relay.json`, `evidence/relay_leftover_pol_quote.json` — live Relay
  quotes for ETH→POL funding, USDC.e→ETH exit (primary + USDC fallback), leftover POL→ETH.
- `evidence/lenders_ex136.json` — Aave V3 (5 bps premium, aWPOL/aUSDC liquidity) and Balancer
  V2 Vault balances (WPOL 869,208.88; USDC 399,523.48; 0% fee), vault share balances 0.
- `evidence/market_listing_check.json` — vault share not listed on Aave, no Uniswap V3 pool
  vs WPOL/USDC at any fee tier, no secondary market.
- `evidence/siblings_fresh.json` — fresh state of all 8 Metavisor vaults across Ethereum
  (pin 26703150), BSC (141297200), Polygon (99628950), Optimism (161276380), Arbitrum
  (536414195) with idle reserves, vaultSpec, pool balances/liquidity/tick.
- `evidence/prices_defillama.json` — fresh ETH/POL/USDC/BNB prices at capture.
- `UNVERIFIED`: none for the core blocker; Relay quotes are external API snapshots (re-quote
  before any execution); Aave V3 flash route was math-checked, not fork-executed (it is
  strictly worse than fork-proven Balancer zero-fee); `origin_tx_gas_est=32,433` is from
  Relay quote deposit transaction gas (difference of a few thousand gas is <$0.001).
