# EX-180 — EL-Casino Rooms — V6 HiLo two-step LP exit — Robinhood Chain

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:03:54Z / Robinhood Chain block **145888100**
(`0x82f75b2afdf808e419b0298d70b954c561ed1b3cee6b1e2cfee913da2c79bb34`)
**Dossier:** `extractables/conditional/EX-180-el-casino-rooms-v6-hilo-lp-exit.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **The V6 HiLo two-step exit bug is real, live and fork-proven** at block 145888100: target room
  `0x7Fa8...` (`poolBalance` 1,999,102.891 WTF, `lockedLiability` 0, `totalShares` 1,998,000.000, `totalStreaks` 0)
  pays a gross share value on `claimUnstake()` while ignoring `lockedLiability`; opening 20 SAFE `start()` runs,
  revealing, requesting+claiming exit after 244 L2 blocks, then settling after 36,000 L2 blocks returns
  **689,783.035952489732194949 WTF** token profit (fork gas 6,404,210).
- **The dossier's profit is a false $1.41 net because it mispriced and misread exit liquidity.** Dossier used
  WTF = $0.000002332; live on-chain pool `slot0` gives **$1.537e-6/WTF** (overstated 1.52×). Worse, dossier
  called the 899.84M WTF reserve "$2,108.58" while the pool's **WETH side is only 0.000180423 WETH = $0.2761**
  (WETH balance `180423336844860` wei). A fork swap of the 689,783 WTF proceeds extracts **180,423,336,844,850 wei
  WETH ($0.2765)** at most; a full WETH→buy WTF→exploit→sell WTF round trip (optimal `BUY_WETH=0.0037`) yields
  **+0.000143423 WETH = $0.2195 before gas**.
- **All-in net now (ETH treasury):** +$0.2195 WETH extraction − gas 6,690,021 @ 20,046,000 wei = $0.2052 −
  Across funding/repatriation fees $0.0403 − L1 data ~$0.0002 = **−$0.0262**. No positive net at any size;
  target `max_profit_usd = 0`.
- **Decisive blocker:** realizable exit liquidity is dust. Hard ceiling across WTF and TEST HiLo pools is
  0.000422534 WETH = **$0.6465**, far below the $5 GO floor even before gas/fees; WTF is unsupported by Across
  (`INVALID_PARAM Unsupported token on given origin chain`) and single-room profit is below Across minDeposit.
- **Capital / lock:** all-in min capital ~0.0037 WETH + gas + bridge ≈ **$5.90** (fits $500); target room needs
  244 L2 blocks (~25-60s) to claim and 36,000 L2 blocks (~1h) to settle; no >24h maturity.
- **Verdict: NO-GO.** Do not broadcast for profit. What flips it: WTF/WETH pool WETH-side depth ≥ ~$5.4 (or
  WTF acquiring a real exit market with ≥$5.4 WETH liquidity), removing the gas/exit cap; the V6 bug itself is live.

## 1. Dossier re-derivation against live state

- **Chain/deployment:** Robinhood Chain, chain id 4663, single deployment. Fresh pin **145888100**
  (`0x82f75b2a...`, ts 1798142634 = 2026-12-24T20:03:54Z, baseFee 20,014,000 wei, eth_gasPrice 20,046,000 wei,
  latest at collection 145,897,875). Dossier pin 145270000 (`0xf0252376...`, 2026-12-24T00:40:57Z) was re-read
  live via archive RPC: key game state is identical (poolBalance, totalShares, lockedLiability, totalStreaks,
  version, paused, config, owner — see `evidence/raw_rpc_pinned_145888100.json` state vs old_game_* fields).
- **Code unchanged:** target `0x7Fa82e87c6b72c323aA60E215376450A30536d61` runtime **16,833 B** keccak
  `0x4ec4f84b659620c135dd2f9dde49a6376224cf72e7f543307a8880440063ea10` (identical at 145270000 and 145888100);
  sibling TEST `0x666C9c3C327047B6E57e0c2e12bff43374DB95F3` 16,833 B `0x9ac0bcdb...`; WTF token 6,692 B
  `0x48370e81416e49d4b3d10891471825ca7a6bd6fc074dc4404c9e465bf55a391b`; factory `0x69EeAB...` 24,461 B
  `0xdfcb095c...`; hub `0x66DF90B6...` 796 B; WTF/WETH pool `0x8c0C...` 22,142 B
  `0xefa1ad66...`. Sourcify exact source for game/WTF/factory saved in `evidence/source/`.
- **Bug path (deployed source):** `CasinoGameBaseV6._assetsForShares()` line 291 =
  `(shares * (poolBalance + 1e6)) / (totalShares + 1e6)` uses **gross** `poolBalance`, which includes
  `lockedLiability` reserved for open bets. `requestUnstake()` (L315-326) snapshots that gross value into
  `exits[msg.sender]` and sets `readyBlock = now + EXIT_DELAY` (`REVEAL_DELAY 2 + REVEAL_WINDOW 240 + 2 = 244`
  L2 blocks). `claimUnstake()` (L328-348) computes `amount = min(_assetsForShares(shares), e.value)`, checks only
  `amount <= availableLiquidity()` (`poolBalance - lockedLiability`), then removes `shares` from `totalShares` and
  `poolBalance` and transfers `amount`. With the right reserve ratio, gross `amount` passes the
  `availableLiquidity` guard and an LP exits before a known pending payout, shifting that payout's loss onto the
  remaining (owner) LP. HiLo `_expireBet()` (HiLoGameV6 L214-231) pays a `SAFE` streak after
  `IDLE_BLOCKS = 36000` L2 blocks via `_cash()` at `bet × 1 × rtp (9400)` to the player (deterministic, independent
  of dealt cards). V7 fixes this by pricing exits on `availableLiquidity()` (`CasinoGameBaseV7._exitValue`,
  `claimUnstake` L430-436).
- **Live state read at pin 145888100** (`evidence/raw_rpc_pinned_145888100.json`):
  - `version()=6`, `paused()=false`, `token()=0x334e...`, `owner()=0xEFe0...`, `factory()=0x69Ee...`,
    `hub()=0x66DF...`, `version factory=6`, `allowlistEnabled=false`, `getTotalGames()=2`, hub `feeInfo()=
    (0xB652489Fd7c54fae145AFa91300BE1c31832988f, 100)` (1% platform; creator 1%).
  - `poolBalance=1999102891266431525139539` (1,999,102.891266431525139539 WTF),
    `lockedLiability=0`, `totalShares=1998000000000000000000415` (1,998,000.000000000000000415),
    `totalStreaks=0`, `availableLiquidity=1999102891266431525139539`, `stakerCount=1`,
    `stakerShares(owner)=1998000000000000000000415`, `costBasis(owner)=1998000000000000000000415`,
    `config()=(9400,0,500,1000000000000000000,200)` (rtp 94%, LP fee 0, maxWin 5%, minBet 1 WTF,
    maxBetPoolRatio 200 bp), token balance of game = `1999102891266431525139539`, ETH balance 0.
  - Pool `0x8c0C...`: `token0=0x0Bd7D308...WETH`, `token1=0x334e...WTF`, `fee=10000` (1%), `liquidity=
    28521780052336390563834`, `slot0=(2499532487913350224670393808143298, tick 207196, ...)`,
    WETH balance `180423336844860` wei, WTF balance `899841327372705701620785863` wei.
    Price: `(sqrtP/2^96)^2 = 995,310,084.416 WTF/WETH` → `1 WTF = 1.004712e-9 WETH` = **$1.5373e-6**
    at ETH $1,530.1458. Uniswap V3 factory `0x1f7d7550...` `getPool(WETH,WTF,10000)` is this pool; all other fee
    tiers (100/500/3000) return 0. Sibling TEST pool `0xcCa4...`: WETH balance `242111120208033` wei,
    TEST 899,759,417.372 WTF, fee 10000.
  - Sibling V6 HiLo room `0x666C...`: `poolBalance=2005816480000000000000415` (2,005,816.48 TEST),
    `totalShares=1998000000000000000000415`, `lockedLiability=0`, `totalStreaks=1`, `paused=false`,
    `token=0xF60E...TEST`, token balance 2,005,976 TEST.
- **Fork proof (fresh pin 145888100, `evidence/fork_fresh_pin.log`):** 3/3 tests PASS:
  - `test_target_WTF_fresh_pin` PASS gas 6,404,210: p0 `1999102891266431525139539`, attacker shares
    `1998896613804872400932184`, B `1603736633637044072019730`, preClaimPool `5570764792230734715718895`,
    preClaimLocked `1507512435618821427698539`, available `4063252356611913288020356`, claimed
    `2786007233970712376516140`, profit_wei `689783035952489732194949`, finalPool
    `1277245122641200911504216`, finalLocked 0, finalTotalShares `1998000000000000000000415`.
  - `test_sibling_TEST_fresh_pin` PASS: profit `689621497300127821129437` TEST.
  - `test_negative_control_no_bets_no_profit` PASS: claimed 1,999,999.999999999999999999, profit 0.
- **Dossier difference table:**

| Dossier claim at block 145270000 | Live observation at block 145888100 | Difference |
|---|---|---|
| WTF price $0.000002332155662 (reserve $2,108.58) | `slot0` price $1.5373e-6/WTF; pool WETH side only 0.000180423 WETH ($0.2761) | Dossier used inflated price (~1.52×) and counted 899.84M WTF nominal value as reserve, ignoring that the only exit asset WETH is $0.28. Token reserve at spot is $1,383.7 nominal, not $2,108.58; WETH dribble is the real exit. |
| Gross profit 689,783.0359 WTF = $1.6087; net +$1.4126 after gas $0.1961 | Token profit fork-identical 689,783.036 WTF; on-chain nominal $1.0603; round-trip WETH realization +0.000143423 WETH=$0.2195 before gas; all-in net −$0.0262 | Dossier overstated gross by 1.52× and ignored 1% buy/sell pool fees, price impact, bridge min/fees and actual WETH-side depth. |
| Gas 6,406,014 average → 0.0001284 ETH = $0.1961 | `RoundTrip` measured 6,690,021 gas (exploit + both swaps) × 20,046,000 wei = 0.0001341 ETH = $0.2052 at ETH $1,530.15 | +$0.0091; still dwarfed by exit/fee unreality. |
| Capital A+B=3,603,737 WTF ≈ $8.40; no flashloan/bridge | Optimal buy 3,631,108 WTF for 0.0037 WETH ($5.66); all-in min capital ≈ $5.90 incl gas/bridge | Dossier capital ~1.4× too high due price; actual still fits $500. |
| Sibling TEST room poolBalance 2,005,816.48, totalStreaks=1 | Exact live match; WETH side only 0.000242111 WETH ($0.3705) | Dossier noted room but did not quantify WETH exit; combined exit cap $0.6465. |
| Gate ETH <0.165 gwei for $1.61 gross | Current ETH price lower/gas 0.020 gwei; even at zero gas, WETH exit cap $0.276 target / $0.646 combined < $5 | Gas gate irrelevant; structural exit cap dictates NO-GO. |
| Other V6 rooms candidates | 42 V6 rooms across 20 V6 factories (dossier inventory); all WTF/TEST they hold feed same tiny WETH pools; game-specific paths UNVERIFIED | Cannot raise total WETH exit above $0.6465 for WTF/TEST tokens; no cross-chain deployment. |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Robinhood Chain:** canonical Arbitrum Nitro Delayed Inbox on Ethereum
  `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D`, `depositEth()` selector `0x439370b1`, ~10 min, L1 gas only
  (~$0.01-0.02 at 96.7M wei L1 gas). Fast fallback (live): Across native ETH **0.0065 ETH → 0.006494972 ETH**,
  fee `5,027,947,380,479` wei (0.000005028 ETH ≈ $0.0077), fill ~2s, minDeposit 0.000324364 ETH, max ~140 ETH.
  Gas token is native ETH; capital needed is ~0.0037 WETH + ~0.000134 ETH gas on Robinhood. Live quote saved:
  `evidence/bridge_quotes.json` (`eth_to_rh_0.0065`).
- **Robinhood → ETH treasury:** profit asset WTF is **unsupported by Across** (WTF→ETH/USDC query returns HTTP
  400 `INVALID_PARAM: Unsupported token on given origin chain`). The only exit is WTF→WETH on the official 1%
  pool `0x8c0C...`, which can output at most the pool's WETH balance `0.000180423 WETH` ($0.2761) — fork-measured
  output for 689,783 WTF is 180,423,336,844,850 wei (leaves 10 wei). Then native ETH/WETH across: Across
  **0.0065 ETH → 0.006478693 ETH**, fee `21,306,931,605,284` wei (0.000021307 ETH ≈ $0.0326), fill ~6s,
  minDeposit 0.000324181 ETH, max ~140 ETH. A single-room profit 0.0001434 WETH is **below minDeposit** (Across
  HTTP 400 `Sent amount is too low relative to fees` in both directions); canonical 7-day Outbox
  `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9` requires L1 claim gas ≥ $0.01-0.05, exceeding profit. CEX
  fallback: WTF not listed on any known CEX; Relay/LiFi WTF WTF unsupported/unverified.
- **Net repatriated value at target scale:** gross extraction $0.2195 − target gas $0.2052 − round-trip Across
  fees $0.0403 − L1 data ~$0.0002 = **−$0.0262**. Combined both verified HiLo rooms hard WETH cap = 0.000422534
  WETH = $0.6465 < $5, and any meaningful acquisition fees/gas reduce it further. No economical repatriation path
  exists for a $0.22 single-room profit; NO-GO reinforced.

## 3. Private mempool / front-running

- Robinhood Chain is an Arbitrum Nitro L2 with a centralized sequencer, **no public pending-tx mempool and no
  known Flashbots Protect/MEV-Blocker/bloXroute/Merkle/Titan private relay**. Submit only via the official
  sequencer RPC `https://rpc.mainnet.chain.robinhood.com/` or a trusted private RPC (`PRIVATE_RPC_URL`);
  sequencing is FIFO. All calls in `run.sh`/README show the exact command pattern; default is dry-run.
- **Copycat analysis:** the strategy is permissionless and visible once sequenced; a copycat would need to buy
  WTF, open SAFE bets, reveal, request/claim, wait 36,000 blocks and settle. They could copy our addresses/state;
  because total realizable WETH is ≤$0.276 per pool and gas is ~$0.20/room, copying is value-destructive. Worst
  case copycat can force us to spend gas; at most ~$0.21 target gas (plus $5.66 capital remains in WTF which can
  be sold partially/held), no direct theft of external funds. Multi-stage nature means competition/state changes
  are possible during the 1h IDLE window; mitigations: private submission, preflight exact state, small size, do
  not announce txs. Still NO-GO on economics.

## 4. Flashloan feasibility

All hypotheses were tested with exact live balances/math:

1. **Atomic flashloan of required asset (WTF):** No verified Aave V3/Balancer V2/Morpho/Euler/chain-native
   lending market exists on Robinhood Chain that lists WTF. The only on-chain lender-like source is the
   Uniswap V3 WTF/WETH 1% pool `0x8c0C...` itself via `flash(address recipient, uint256 amount0, uint256
   amount1, bytes data)`: it holds `899,841,327,372,705,701,620,785,863` WTF, ample for the 3,603,737 WTF
   needed; pool flash fee = 1% fee tier = `3,603,737 * 0.01 = 36,037.37 WTF` fee and repayment `3,639,774.37 WTF`
   in the same transaction. **Atomic execution is impossible regardless of provider:** the exploit requires
   `start()` → wait ≥2 L2 blocks → `reveal()` → `requestUnstake()` → wait `EXIT_DELAY=244` L2 blocks → `claimUnstake()`
   → wait `IDLE_BLOCKS=36,000` L2 blocks for `settleExpired()`; a same-tx flashloan cannot span these block/timing
   gates, so repayment in the same transaction cannot happen. Any atomic flashloan attempt either fails the
   timing checks or cannot capture the 0.94B payout.
2. **Acquisition-only flashloan:** borrowing the 0.0037 WETH to buy 3.6M WTF and repaying from sale after the
   1h settle would be non-atomic (`>1h`), unsupported by any verified WETH lender on Robinhood Chain; WETH/WTF
   pool flash requires same-tx repayment. Not feasible; not needed (capital is dust $5.90 << $500).
3. **LP/receipt/PT token flashloan:** game LP shares are internal `mapping(address=>uint256) stakerShares`, not
   an ERC20; no LP/receipt/PT token exists for the game. Uniswap V3 LP positions are NFTs, not flash-lendable.
   The only expiring ERC20 is WTF, already covered above; **not applicable**.
4. **Flashloan + collateralized loop:** no verified lending market accepts WTF or internal game shares as
   collateral on Robinhood Chain; even a hypothetical loop cannot enlarge the WETH exit pool (0.0001804 WETH)
   and adding 1h lock/collateral risk for $0.219 gross is uneconomic. Not feasible / no advantage.
5. **Cross-chain / non-atomic substitute:** atomic impossible for the timing reasons above; the best non-atomic
   funding is own-capital spot acquisition of 3,631,108 WTF with 0.0037 WETH via the official pool plus bridging
   ETH via Across/canonical inbox. Cross-chain flashloan (e.g., mainnet Aave ETH→bridge) would require bridging
   and a 1h+ position, plus repayment same tx—impossible.
6. **Final determination:** **impossible atomically** (multi-block lock/time gates); non-atomic **unnecessary**
   because capital is dust ($5.90 all-in << $500). `verdict.json`: `flashloan_feasible=false`,
   `flashloan_provider` descriptive, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum capital:** working WETH to buy enough WTF for A=2,000,000 + 20 bets B=1,603,737 (3,603,737
  WTF) is ~0.0037 WETH = **$5.66** (fork bought 3,631,108 WTF with 0.0037 WETH); target gas 6,690,021 ×
  20,046,000 wei = 0.0001341 ETH = **$0.2052**; Across funding fee 0.000005028 ETH = **$0.0077**; source L1
  gas ~$0.02; L1 data ~$0.0002; total **≈ $5.90**. Fits the $500 budget with ~84× headroom; no capital shortfall.
- **Loopability:** **not loopable profitably; loops=0.** Binding constraint is the pool WETH side (0.000180423
  WETH); after one optimum round trip, most/all swappable WETH is gone (measured pool WETH left after 0.005
  round trip = 50,000,000,000,010 wei, equal to 1% fee retained; optimum leaves only fee dust) and no second exit
  exists. Re-running the exploit on the same room produces more WTF that cannot be sold for WETH beyond the
  remaining pool balance. The sibling TEST room adds at most $0.3705 WETH ceiling; exploiting both cannot exceed
  $0.6465 pre-gas. Stop condition: one pass per room; stop when WTF/WETH pool WETH liquidity ≤ gas cost.

## 6. Maximum profit and siblings

- **Optimization:** the room value at live token price is `1,999,102.891 WTF × $1.5373e-6 = $3.073` nominal,
  already <$5 even if 100% drained at spot with zero costs, while only $0.2761 WETH is actually withdrawable.
  Dossier's N=50 scaling gives 1,745,259 WTF ≈ $2.68 nominal at live price (not $4.07) — still <$5. Exact fork
  round trip at optimal acquisition (`BUY_WETH=0.0037`) realized +0.000143423 WETH = $0.2195 pre-gas; execution
  gas $0.2052 + bridge round trip $0.0403 makes all-in **−$0.0262**, so `max_profit_usd = 0`.
- **Fork exit test:** selling the 689,783 WTF profit via Uni V3 pool `0x8c0C...` returned
  `180,423,336,844,850` wei WETH (pool held `180,423,336,844,860`; 10 wei left) in `ExitLiquidity.t.sol` — cannot
  output more WETH than the pool holds.
- **Sibling table** (`evidence/siblings_and_overlap.json`):

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| V6 HiLo WTF room (target) | Robinhood | `0x7Fa82e87...6d61` | 1,999,102.89 WTF pool; 0.000180423 WETH ($0.2761) exit | $0.2195 pre-gas / $0 all-in | NO-GO; fork PASS; -$0.026 all-in | raw_rpc_pinned_145888100; fork/exit/roundtrip logs |
| V6 HiLo TEST room (sibling) | Robinhood | `0x666C9c3C...95F3` | 2,005,816.48 TEST pool; 0.000242111 WETH ($0.3705) exit | $0.314 pre-fee ceiling; all-in negative after own gas | Same bug fork PASS (689,621.497 TEST); NO-GO | fork_fresh_pin.log; raw JSON |
| Other V6 `CasinoGameBaseV6` rooms (42 rooms / 20 factories: 19 WTF, 19 TEST, 2 GJ, 1 ELCAS, 1 AAPL) | Robinhood | sample WTF `0x8C4313...EFa3`, TEST `0x7D8501...23F7`; full list in dossier games.json | ~38.05M WTF + 37.95M TEST pooled across rooms, all same two tiny WETH pools; GJ/ELCAS/AAPL no WETH exit | $0 (exit WETH capped $0.6465 total) | UNVERIFIED game-specific exploit; not counted; even if all exploitable, WETH exit cap $0.6465 < $5 | dossier games.json/inventory.json (pin snapshot) |
| V7 HiLo room | Robinhood | `0xDb9f8a8A...0F1f` (HiLoFactoryV7 `0x2794...C44`) | 5,000,101.6 RABBIT tokens; different token | $0 | Fixed in V7: `_exitValue` uses `availableLiquidity()`; claimUnstake uses it | dossier V7 source diff |
| Legacy empty factories / other chains | none | 10 empty factories | 0 | $0 | getTotalGames()=0; no cross-chain deployment | inventory.json |

- Caps: WETH exit liquidity $0.6465 combined; gas $0.205/room; WTF unsupported by Across; WETH withdrawal min
  0.000324 ETH ($0.50) > single-room profit. Overlap check: pocs/INDEX.csv only EX-180; no prior EX-01..EX-83
  report contains EL-Casino/HiLoGameV6/0x7Fa82e87; no duplicate dossier.

## 7. Timing, locks and maturity

- **Gate:** no oracle/keeper/victim; exploit gate is purely the game's L2 block clock:
  `REVEAL_DELAY=2`, `REVEAL_WINDOW=240`, `EXIT_DELAY=244` L2 blocks; `IDLE_BLOCKS=36,000` L2 blocks after
  reveal's `lastBlock` (≈1h at ~10 L2 blocks/s). `settleExpired` is permissionless, payout to the player account.
- **Dated calendar (assuming start at 2026-12-24 20:05 UTC):**
  - T0 20:05Z: approve WTF, `stake(2M WTF)`, loop 20 `start(b)` (or helper batch); committed block captured.
  - T0 + ≥2 L2 blocks (~20:05Z): reveal all 20 (must be within 240 blocks / ~24s of each commitBlock, or
    bets are LOST and stake stays in pool).
  - T0 + ~1 min: `requestUnstake(shares)` after all streaks SAFE; readyBlock = current L2 + 244.
  - T+~25-60s: `claimUnstake()` (reverts TooEarly before readyBlock).
  - T+~60 min (≥36,000 L2 blocks): `settleExpired(100)` pays 0.94×B to player; then sell WTF and bridge.
- **Locks >24h:** none; maturity_days=0, maturity_date="". No way to shorten the 36,000-block idle wait
  (only cashOut after a won guess could pay earlier, but that requires risking the bet; SAFE idle is deterministic
  and `cashOut` requires `steps>0` after a won guess). Not maturity_gated. Waiting is also economically irrelevant
  because exit cap makes profit negative.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: V6 code/exit bug fixed or paused/upgraded; mock clock mismatch | L | M | Live bytecode hash + version/paused/config/owner preflight; fork uses deployed bytecode with only ArbSys 0x64 block number/hash mocked; actual chain has same ArbSys interface; abort if codehash/state changes | Low; V6 unpaused at pin |
| Market: WTF/WETH exit liquidity only $0.276 WETH; WTF illiquid/mispriced | H | H | Re-priced from live slot0 and pool WETH balance; fork exit/round-trip tests; NO-GO; do not trade | None — decisive blocker |
| Execution: gas spike, RPC failure, nonce/ordering, staged waits, partial reveal | M | M | Dry-run default; chain-id/preflight; exact waits; stage script; private RPC; abort if lockedLiability!=0 before open | Time/gas loss ~$0.21; capital recoverable via WTF? partially |
| MEV/front-run copycat: strategy visible once sequenced; copying during 1h window | L | L | Robinhood centralized sequencer FIFO, no public pending mempool; private RPC; copy has negative EV (must buy WTF + pay gas > exit cap) | Low; potential gas waste |
| Bridge: Across rejects WTF; single-room profit below minDeposit; canonical 7-day Outbox gas | H | H | Quantified Across 400 errors and minDeposit 0.000324 ETH; WETH exit cap $0.276; no path | None; stuck on Robinhood |
| Regulatory/legal: unknown launchpad token / gambling game, no KYC; exploit of deployed game | L | M | Do not execute; no positive economics; audit-only; no funds moved | Low if not broadcast |
| Counterparty/admin: room owner can pause/updateConfig/emergencyWithdraw? Hub treasury fee; initial LP owner controls pool | M | M | Preflight owner/paused/config/hub; small size; but owner can pause before stages or change rtp (open bets keep rtp snapshot); accept or no-go | Admin can block/alter; negligible upside anyway |
| Token behavior: WTF plain ERC20 no tax/blacklist, but launchpad-protected pool concentrated at tick 207196 near range edge; WETH side dust | H | H | Live token source/codehash, pool balances, tick/liquidity checked; fork swaps; exit cap math | Decisive NO-GO |

**Worst-case loss:** ~**$5.90** (0.0037 WETH working capital $5.66 + gas $0.205 + bridge $0.04) if all
stages are paid and WTF cannot be sold/liquidated; plus ~$8 if one naively funds larger 10M WTF as dossier test
did. Not a capital-budget risk (<$500) but real loss.

## 9. Execution package

- `broadcast/README.md` — addresses, exact commands/env, expected output, abort gates, explorer link, private
  mempool route, bridge routes, rollback plan.
- `broadcast/test/FreshPinProof.t.sol` — target, sibling TEST, no-bets negative control at pin 145888100.
- `broadcast/test/ExitLiquidity.t.sol` — direct pool swap proving WETH exit cap; `RoundTrip.t.sol` — full
  round-trip WETH/gas proof (`BUY_WETH` env; default 0.005, optimal 0.0037).
- `broadcast/script/StagedAttack.s.sol` — Foundry script, `vm.startBroadcast(pk)`, actions
  `open|reveal|request|claim|settle`; chain-id/codehash/version/token/paused/locked preflight; reads
  `PRIVATE_KEY`/`ACTION`/`STAKE_A`/`N_BETS`/`START_ID`/`STEPS` from env only.
- `broadcast/run.sh` and `submit.sh` — default dry-run (`forge test -vv`, no key); broadcast requires
  `--broadcast` + `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX180` + `PRIVATE_KEY` + ACTION; chain 4663 check; state
  preflight; expected output/dry-run logs in `evidence/fork_fresh_pin.log`, `exit_liquidity_fork.log`,
  `roundtrip_fork.log`; `unsigned_txs.json` unsigned calldata templates.
- Commands:
  ```bash
  cd execution-campaign/reports/EX-180-el-casino-rooms-v6-hilo-lp-exit/broadcast
  export RPC_URL="https://robinhood.drpc.org"   # archive chain-4663 RPC supporting pin 145888100
  ./run.sh                                      # DRY-RUN (no key, no broadcast)
  # never broadcast for profit; guarded broadcast (deliberate loss):
  # export PRIVATE_KEY="0x..."  (env only)
  # CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX180 ACTION=open ./run.sh --broadcast
  ```
- Preflight/abort: wrong chain id, game/token codehash mismatch, version!=6, paused, token!=WTF,
  lockedLiability!=0 before open, sender WTF < STAKE_A, pool WETH 0, missing confirmation, missing/invalid
  ACTION; claim checks `arbBlockNumber >= exits(sender).readyBlock`. Rollback/partial failure: if open partial,
  read `totalStreaks`/`stakerShares`, continue reveal/request/claim/settle or let bets expire; if reveal misses
  240-block window bets LOST releasing reserve to pool (loss of bet amount); if claim reverts
  `LockedByOpenBets`, run settleExpired after expiry then retry; never reuse nonce blindly.

## 10. Verdict and reasoning

- **NO-GO (`no_go`) — HIGH confidence.** The vulnerability is real, live, unchanged and fork-proven, but
  **profit is negative/zero and far below $5**: dossier overstated token value 1.52× and misidentified the pool
  reserve; only 0.000180423 WETH ($0.2761) exists on the exit side of the official WTF/WETH pool. Fork-measured
  full round trip realizes **+$0.2195 before gas**, gas at pin is **$0.2052**, Across funding/repatriation fees
  are **$0.0403** → **all-in −$0.0262**. Hard ceiling across WTF+TEST pools is **$0.6465 < $5** even ignoring
  gas/buy fees. WTF is unsupported by Across and single-room profit is below minDeposit; no profitable
  repatriation to ETH treasury exists.
- **Single blocking fact:** realizable WETH exit liquidity $0.2761 in target pool ($0.6465 combined with
  sibling) and gas $0.205/room make max net $0; dossier's $1.41 net is false.
- **What would change the verdict:** WTF/WETH pool accumulating ≥ ~$5.4 WETH-side liquidity (or WTF getting a
  real liquid exit market of that depth) so the bug can extract ≥$5 after gas/buy fees; or a much larger pool
  with >$5 nominal WTF value at liquid price and exit depth. The V6 bug being live is not enough.
- **Residual caveats for parent:** dossier price/reserve error and gas slight understatement; sibling TEST
  room and 42 V6 rooms share base but game-specific paths UNVERIFIED and capped by same $0.6465 exit; V7 fixed;
  no cross-chain sibling. No broadcast/sign/transfer/approve was performed; package is dry-run/read-only.

## 11. Evidence index

- `evidence/raw_rpc_pinned_145888100.json` — raw RPC batch requests/results at pin 145888100 and dossier pin
  145270000, block headers/hashes/timestamps, code lengths/keccak, game/sibling/factory/hub/token/pool state,
  pool getPool fee tiers, gas price.
- `evidence/source/{CasinoGameBaseV6.sol,HiLoGameV6.sol,ElcasLaunchToken.sol}` and
  `evidence/sourcify_*.json` — verified source artifacts (game, token, factory).
- `evidence/fork_fresh_pin.log` — FreshPinProof 3 tests PASS (target, sibling, no-bets control) with gas/logs.
- `evidence/exit_liquidity_fork.log` — direct WTF/WETH and TEST/WETH pool exit cap swaps (WETH out 180,423,336,844,850
  wei on WTF, 241,735,943,816,195 wei on TEST).
- `evidence/roundtrip_fork.log` — full WETH round trip (default 0.005 WETH: net +130,423,336,844,850 wei).
- `evidence/bridge_quotes.json` — DefiLlama ETH historical prices and Across live quotes/errors (ETH→RH, RH→ETH,
  WTF unsupported, minDeposit failures).
- `evidence/calculations.json` — exact arithmetic, price, gas, exit, net, capital, sibling caps.
- `evidence/siblings_and_overlap.json` — sibling table, V6 inventory counts, duplicate/overlap check.
- `evidence/unverified.json` — UNVERIFIED items: non-HiLo V6 rooms, unknown third-party WTF pools, V7 fork,
  old-pin fields (verified equal via saved old pin state; all documented).
- **UNVERIFIED blockers:** (1) exploitation of the other 42 V6 rooms' game-specific payout paths; does not affect
  NO-GO because combined WTF/TEST WETH exit cap is $0.6465. (2) Any unindexed third-party DEX pool for WTF on
  Robinhood Chain; Uniswap V3 factory all fee tiers checked, only official 1% pool exists; blockscout API
  Cloudflare-blocked. (3) V7 fixed source verified from dossier Sourcify diff, not fork-run (different token).
