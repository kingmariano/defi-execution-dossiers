# EX-282 — Hand of God — Sonic

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T01:35:25Z / Sonic block **84,793,680** (`0xaef2bed255eff167fdd6a6fbf0b28605b3c8aa177998a1432bf457858c1f844a`)
**Dossier:** `extractables/executable_now/EX-282-hand-of-god-hogvault-harvest-frontrun.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The bug is **real and still live** at fresh Sonic block 84,793,680: HogVault `0x95857D…651D` prices shares on `balance() = 7,311.564497691976380982 HOGLP`, omitting the strategy's **29.957095246151913708 GHOG + 4.799564493232755029 OS + 6.915244184424522670 pending GHOG**; a fresh fork harvest converts that into **127.839494885348927424 HOGLP** credited to all pre-harvest shares. A just-in-time depositor captures a pro-rata slice.
- **Profit is dust, below the $5 bar by >$4.98:** the fork's 3,097.77 HOGLP deposit nets **19.245247532215445550 HOGLP + 0.064074 OS = $0.01891 gross**; the mathematically optimized deposit D*=**5,169.80 HOGLP** (capital ≈$4.64) gives **21.939 HOGLP + callFee = $0.02132 gross**, and after ~3.2M gas (55 gwei) + 1 bp SwapX fees **net max = $0.0159**.
- **Time-accruing stream does not rescue it:** future GHOG emission to this strategy is only **0.36385 GHOG/day** (≈$0.001133/day yielded to the vault); the entire 33,858 GHOG reward pool at current 11%×16.22% allocation caps future windfall at 604.18 GHOG → **max JIT $1.376** (1,660 days). Even at 100% capture ignoring fees, $5 takes **4,413 days (~12.1 years)**. The sibling GHogVault's 1,332.56 GHOG (~$8.77) is blocked by a fresh harvest revert and even with free GHOG could yield at most **$2.30 < $5**.
- **Capital/exit:** all-in capital ≈**$4.81** (<< $500), token acquirable (STON.fi-style SwapX OS/HOG stable pool 1,546.8 OS / 424,576.9 HOG, 1 bp fee; OS/wS pool 166,559 OS / 246,142 wS). But LiFi/Relay fixed round-trip bridge cost **~$0.16** alone exceeds gross profit.
- **NO-GO blocker:** gross ceiling $0.0213 < $5; atomic flashloan impossible because `harvest()` requires `!Address.isContract(msg.sender)` and Aave V3 Sonic/Balancer lack OS/HOG/HOGLP liquidity; EOA-only non-atomic own capital is sufficient but uneconomic. What would flip: a much larger unharvested windfall (>~$100 in the vault) or much deeper GHOG/OS/HOGLP exit/market plus larger TVL.

## 1. Dossier re-derivation against live state

- **Protocol / chain / addresses (Sonic chain id 146):**
  - HogVault (`HOGOS_ac`): `0x95857D206f12384913B90dD88257A35901F3651D`, 8,021 B, codehash `0x0faed083f2d17702c7b23be09cac86a6d4a1ede44afa5bef8aa723a91f497347` (identical at dossier block 84,713,800 and fresh 84,793,680).
  - Strategy `HogAutoCompound`: `0xA5dFe9fB3E56845c31cd9C086a604aD86cb57e52`, 8,670 B, codehash `0xdb749295f8cc30aebbe27d6c24e453a001f09d3f31674e8fe59b1481f9a8ef67` (unchanged).
  - HOGLP pair `0x784DD93F3c42DCbF88D45E6ad6D3CC20dA169a60` (OS/HOG stable, 15,564 B), GHOG `0x0e899dA2aD0817ed850ce68f7f489688E4D42D9D` (4,973 B), OS `0xb1e25689D55734FD3ffFc939c4C3Eb52DFf8A794` (2,404 B), HOG `0xB3804bF38bD170ef65b4De8536d19a8e3600C0A9` (5,033 B), GHogRewardPool `0xa7141905e2972c295577882552bede5406daf5ec` (8,829 B), SwapX router `0xF5F7231073b3B41c04BA655e1a7438b1a7b29c27`, factory `0x05c1be79d3aC21Cc4B727eeD58C9B2fF757F5663`.
- **Fresh pin:** block **84,793,680**, hash `0xaef2bed255eff167fdd6a6fbf0b28605b3c8aa177998a1432bf457858c1f844a`, timestamp **1,798,594,525 = 2026-12-30T01:35:25Z**, gasPrice **55 gwei** (base 50 gwei). Raw reads: `evidence/raw_live_state_ex282.json`.
- **Exact bug path in deployed verified source:**
  1. `HogVault.balance()` = `token.balanceOf(vault) + IStrategy(strategy).balanceOf()`; `HogAutoCompound.balanceOf()` = `balanceOfLpPair() + balanceOfPool()` and omits GHOG/OS/pending GHOG.
  2. `HogAutoCompound.harvest()` is `whenNotPaused`, requires `!Address.isContract(msg.sender)` and `block.timestamp >= lastHarvestTime + harvestInterval` (10,800 s). It calls `MasterChef.deposit(poolId,0)` (claims pending GHOG), `chargeFees()` (swaps **all** strategy GHOG to OS with `amountOutMin=0`, takes `totalFee=450/10000 = 4.5%` of the **entire** OS balance, of which `callFee=1000/10000` of fee = **0.45% of OS** to caller and 4.05% to treasury), `addLiquidity()` (swaps half OS→HOG with `amountOutMin=0`, adds OS/HOG stable liquidity with min=0, burns leftover HOG), `deposit()`.
  3. `HogVault.deposit(amount)` mints shares = `amount * totalSupply / _pool` using **pre-harvest** `_pool`, then `earn()` sends LP to strategy. `withdraw(shares)` burns shares and pays pro-rata `balance() * shares / totalSupply`; strategy `withdraw()` charges MasterChef `withFee=50` (0.5%) + `securityFee=10` (0.1%).
  4. Therefore depositor before harvest captures pro-rata share of the newly minted LP; first permissionless EOA harvester wins. No role/oracle/upgrade/victim gate.
- **Live state read at fresh pin (`evidence/raw_live_state_ex282.json`):**
  - Vault `totalSupply=3,339.375921397854251833`, `balance()=7,311.564497691976380982`, PPS `2.189500274839190345`, vault HOGLP balance 0.
  - Strategy: `balanceOf()=7,311.564497691976380982` (idle 0.465986 HOGLP + staked 7,311.098512 HOGLP), GHOG **29.957095246151913708**, OS **4.799564493232755029**, `pendingShare(0,strategy)=6.915244184424522670` GHOG at `lastRewardTime=1,796,952,434`; `lastHarvestTime=1,790,197,609`, `harvestInterval=10,800`, `paused=false`, owner `0xe71AA3699DB23fa2c3c8D0ad329F39573619a6b7`, treasury `0x5436D7…F55E`.
  - Pair: reserves **1,546.807637991129413538 OS / 424,576.944856675227265791 HOG**, totalSupply 87,385.839825733391772970; LP value 0.035400 OS = **$0.000898**.
  - Reward pool: `poolLength=2`, `totalAllocPoint=10,000`, `sharePerSecond=236,000,000,000,000` wei GHOG/s, pool0 `allocPoint=1,100`, `withFee=50`, gauge 0x4331… holds 45,068.906873837338455197 HOGLP, strategy userInfo amount 7,311.098511694045903474, reward pool GHOG balance **33,858.337713552075558246**; `poolStartTime=1,741,215,600`, `poolEndTime=1,773,183,600` (past — `updatePool` ignores end time, emissions continue).
- **Fresh fork proofs:** `evidence/fork_Fresh.t.sol` + `evidence/fork_fresh.log` at block 84,793,680 PASS (gas 2,103,649): harvest LP gain **127.839494885348927424 HOGLP**, attacker LP profit **19.245247532215445550 HOGLP**, callFee **0.064074290613178765 OS**, attacker deposit 3,097.773990254628021883 HOGLP. `evidence/fork_Negatives.t.sol` + `fork_negatives.log` 3/3 PASS: contract-caller `harvest()` reverts `!contract`; EOA `harvest()` with no deposit pays only 0.064074 OS callFee (below gas); GHogVault strategy `harvest()` reverts `BaseV1Router: INSUFFICIENT_A_AMOUNT`.
- **Dossier reconciliation table:**

| Item | Dossier said (block 84,713,800) | Live fresh (block 84,793,680) | Difference / finding |
|---|---|---|---|
| Pin | 84,713,800, ts 1,798,429,555 (2026-12-28) | 84,793,680, ts 1,798,594,525 = 2026-12-30T01:35:25Z | +79,880 blocks / +1.909 days; all vault/strategy state numerically unchanged |
| Vault supply / balance / PPS | 3,339.375921397854251833 / 7,311.564497691976380982 / 2.189500274839190345 | identical | unchanged |
| Strategy GHOG / OS / pending | 29.957095246151913708 / 4.799564493232755029 / pending not separately stated | 29.957095246151913708 / 4.799564493232755029 / pending 6.915244184424522670 | unchanged; pending is 6.915 GHOG extra (dossier PoC harvest captured it) |
| Harvest LP gain | 126.563221568779897696 HOGLP | **127.839494885348927424 HOGLP** at fresh block | +1.276273 HOGLP (1.0%) due slightly more pending/time; fork PASS |
| Attacker profit | 18.867711109569719459 HOGLP; gross $0.018635; net ~$0.0154 | 19.245247532215445550 HOGLP + 0.064074 OS callFee = $0.01891 gross; optimized D* gives **$0.02132 gross / $0.0159 net** | Correct order; dossier used a specific holder deposit not the max; callFee correction below |
| Caller callFee | “~0.055 OS = ~$0.00143” and described 0.045% of OS | Fork: 0.064074 OS = $0.001625; code: totalFee 4.5% × callFee 10% = **0.45% of entire OS balance** (incl. pre-existing 4.799 OS) | Dossier understated caller share 10× (0.045% vs 0.45%); still tiny |
| Pair reserves | 1,542.967107 OS / 424,928.930628 HOG | 1,546.807638 OS / 424,576.944857 HOG | +3.84 OS, -352 HOG from intervening swaps; LP price ~unchanged |
| Reward pool emissions | sharePerSecond=236e12; emissions continue after poolEndTime | sharePerSecond=236e12; poolEndTime 1,773,183,600 past; `updatePool`/`pendingShare` ignore end time | confirmed |
| GHogVault sibling | 1,295.386638 GHOG unaccounted; harvest reverts INSUFFICIENT_A_AMOUNT | 1,295.386638 + pending 37.173717 = 1,332.560355 GHOG; fresh eth_call + fork revert same | confirmed; still blocked |
| Profit viability | positive after gas $0.015, “dust” | confirmed net max $0.0159 << $5 | Dossier correct qualitatively; stronger quantitative NO-GO |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Sonic:** LiFi live quote (2026-12-30, `evidence/bridge_quotes_sonic.json`): **0.01 ETH → 616.550111281944476658 S**, execution ~1 s, route feeCollection (0.000025 ETH = $0.0385) → Nordstern DAI swap → Relay depository `0x4cd00e387622c35bddb9b4c962c136462338bc31` on L1; relayer gas/service ~$0.058 + L1 gas $0.031; total fixed ~**$0.128**. Receives native S gas token and target funds in one step. Fallback: Sonic Gateway canonical bridge (Sonic Labs) or CEX S withdrawal (KYC).
- **Sonic → ETH:** LiFi live quote **100 S → 1,585,473,115,524,212 wei ETH (~$2.44)**, ~6 s, fixed fees ~**$0.035** (0.25 S LiFi fixed + relayer $0.028 + L1 gas $0.0011) via 1inch S→DAI + Relay. For the ~$0.02 exploit profit the fixed round-trip cost (~$0.163) is >8× gross; fallback CEX S/USDT withdrawal or Sonic Gateway (7-day canonical challenge if used).
- **Gas token:** S is native on Sonic and arrived in the same LiFi/Relay leg; no separate swap needed.
- **Net repatriated value:** no positive profit to repatriate; gross max $0.0213 vs gas $0.0044 + bridge ~$0.163 + DEX fees ~$0.001 → net **negative** on a full cross-chain cycle; at $0.0159 on-chain net is still far below $5. This fixed-cost mismatch is an independent NO-GO.

## 3. Private mempool / front-running

- **No documented private relay/builder or sequencer private endpoint for Sonic:** Sonic is an EVM L1 with public RPC (`rpc.soniclabs.com`); Flashbots Protect is Ethereum-only and no Sonic-specific Flashbots/MEV Blocker/bloXroute/Merkle/Titan service was verified. Mitigation: submit through a trusted/dedicated Sonic RPC or own node (`RPC_URL` env), simulate with `cast`/`forge` first, random timing, and do not expose approvals.
- **Copycat/front-run analysis:** Harvest is EOA-only, so the sequence cannot be atomic; a searcher seeing the deposit could deposit their own HOGLP before harvest and dilute the attacker pro-rata. Worst-case loss is bounded by dust capital (~$4.8) and gas (~$0.004); harvest callers earn only 0.064 OS callFee ($0.0016), which is below harvest gas (~1M × 55 gwei ≈ $0.0014 plus tx risk), so rational MEV is negligible. No private-mempool requirement for an economic path because there is no economic path.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (HOGLP / OS / HOG):** **Impossible.**
   - Aave V3 Sonic Pool `0x5362dBb1e601abF3a4c14c22ffEdA64042E5eAA3` exists (1,853 B) but `getReservesList()` = [WETH `0x50c42dEAcD8Fc9773493ED674b675bE577f2634b`, USDC `0x29219dd400f2Bf60E5a23d13Be72B486D4038894`, wS `0x039e2fB66102314Ce7b64Ce5Ce3E5183bc94aD38`, stS `0xE5DA20F15420aD15DE0fa650600aFc998bbE3955`]; `getReserveTokensAddresses(OS/HOG/HOGLP)` all return `0x0` — none of the three required assets is listed, so Aave cannot flashloan them (no 5 bps fee applicable).
   - Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` exists (24,512 B) but holds only **0.679803511655408157 OS**, **0 HOG**, **0 HOGLP** (need ~183 OS value for optimal D*=5,169.8 HOGLP; shortfall ~182.3 OS).
   - SwapX HOG-OS pair `0x784D…9a60` holds 1,546.807638 OS + 424,576.944857 HOG and supports Pair flash swaps (`swap(amount0Out,amount1Out,to,data)` invokes `IPairCallee(to).hook`), with **1 bp stable fee**; OS/wS pair `0xcfE67b…f2b0` holds 166,559.34 OS / 246,142.50 wS (1 bp stable) for deep exit. A callback contract can borrow OS/HOG and mint HOGLP, but **`harvest()` reverts for contract callers (`require(!Address.isContract(msg.sender), "!contract")`, fork-confirmed)** so it cannot complete deposit→harvest→withdraw atomically, and a flash swap cannot be repaid from a later block. Exact repayment math if it could: 183 OS borrowed at 1 bp → repay 183.0183 OS; callback blocked before profit.
2. **Acquisition-only flashloan:** Same atomic callback blocker; also capital is only **$4.81** all-in, so unnecessary; a flashloan fee (~0.01%–5 bps) would exceed the $0.021 gross profit instantly.
3. **LP/receipt/PT token flashloan:** HOGLP is the LP token itself (pair `0x784D…`); the pair holds 0 HOGLP (LP tokens are held by users/strategy), no lending market lists HOGLP, no PT/receipt token exists for vault shares. Not applicable.
4. **Flashloan + collateralized loop:** No lending market on Sonic accepts HOGLP/HogVault shares as collateral (Aave reserve list above; Balancer no HOGLP). No loop possible; even if collateral accepted, dust profit cannot cover borrow cost.
5. **Cross-chain / non-atomic variant:** Non-atomic own capital ($4.81) is possible (bridge in ~$0.128, acquire HOGLP, deposit, EOA harvest, withdraw, exit) but nets ~$0.016 on-chain and **negative after bridge fees**. Cross-chain cannot make harvest atomic.
6. **Final determination: impossible atomically** (EOA-only harvest + no OS/HOG/HOGLP lender), **unnecessary** non-atomically (capital dust $4.81 << $500). `flashloan_feasible=false`, `flashloan_provider` documents exact lender checks, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum capital for optimal path:** D* = 5,169.799691948194 HOGLP × $0.000898 = **$4.64** principal + gas ~$0.0044 + acquisition/exit DEX fees ~$0.001 + bridge fixed ~$0.128 ≈ **$4.81** (fits $500 with ~$495 headroom). Fork holder path used 3,097.77 HOGLP (~$2.78). Even zero-cost capital cannot produce $5 profit because gross ceiling is $0.0213.
- **Loopability:** **false / 0 loops**. One-time stock of 29.957 GHOG + 6.915 pending yields 127.839 HOGLP; after harvest GHOG=0 until more emissions accrue. Repeat harvests are permitted every 3 h but only harvest pending GHOG; observe: `harvestInterval=10,800s`; calling earlier reverts "harvest: too early".
- **Future loop curve (live parameters):** emission to strategy = `sharePerSecond 2.36e14 wei/s × 1100/10000 × 7311.098512/45068.906874` = **0.000004211 GHOG/s = 0.363851 GHOG/day**. Observed conversion **3.46708 HOGLP/GHOG** → **1.26150 HOGLP/day = $0.0011329/day** to the vault. Optimal JIT profit per harvest requires G > f*S = 0.006 × 7,311.564 = 43.87 HOGLP (≈34.8 days accrual) just to break even on withdraw fee; max profit per cycle = (sqrt(G)-sqrt(43.87))^2. Over the remaining **33,858.3377 GHOG** in the reward pool at current allocation, strategy's maximum future GHOG is **604.1766 GHOG** → 2,094.731 HOGLP → max JIT attacker profit **1,532.318 HOGLP = $1.376** over 1,660.5 days. Even if attacker captured 100% of stream with zero deposit fee, $5/$0.001133 per day = **4,413.4 days (~12.1 years)**. No repeatable path reaches $5; stop condition never starts.

## 6. Maximum profit and siblings

- **Optimized max extractable now:** G = 127.839494885348927424 HOGLP, S = 7,311.564497691976380982 HOGLP, f = 0.006. D* = sqrt(G·S/f) − S = **5,169.799692 HOGLP**; max LP profit = (sqrt(G) − sqrt(f·S))² = **21.939 HOGLP**; + callFee 0.064074 OS = $0.001625 → **gross max $0.02132**; gas 3.2M × 55 gwei = 0.176 S ($0.00437) + DEX fees ~$0.001 → **net max $0.0159**. Real exit liquidity: HOGLP burns pro-rata into OS+HOG; OS/wS stable pool 166,559 OS + 246,142 wS (1 bp) deep enough for <$10 exit (<0.01% impact); no issue. Even if LP were free, max gross <$0.03.
- **Future max:** $1.376 (604.18 GHOG at current alloc, 1,660 days) — still <$5. If owner reallocates all 33,858 GHOG to this strategy (owner-only, not permissionless), theoretical JIT profit would be larger (~$100), but that is a privileged action and not a live unprivileged path.
- **Sibling table:**

| Target | Chain | Address | TVL/liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| HogVault primary (this EX) | Sonic | `0x95857D…651D` + strat `0xA5dF…7e52` | 7,311.56 HOGLP (~$6.57) + 29.96 GHOG + 4.80 OS | $0.0213 gross / **$0.0159 net** | live, fork PASS, unchanged | raw_live_state_ex282.json, fork_fresh.log |
| GHogVault sibling | Sonic | `0xbb501d…3b04` + strat `0x0597…FCCc8` | 582.93 HOGLP (~$15) + 1,295.39 GHOG + 37.17 pending (~$8.77) | $0 if blocked; max $2.30 even if harvest forced with free GHOG | fresh harvest reverts `INSUFFICIENT_A_AMOUNT`; needs GHOG reserve ≥1.5963× (sell ≥7,653 GHOG, no external market) | fork_negatives.log, calculations.md |
| Other 20+ HogVault 8021B clones | Sonic | see sibling_scan_summary.json | vault supply 0; strategy HOGLP 0.03–0.05 LP dust | $0 | live, no depositors/value | sibling_scan_summary.json |
| Other GHogVault 8281B clones | Sonic | `0x6ee9…`, `0x0907…` | vault supply 0; dust | $0 | live, no value | sibling_scan_summary.json |
| GHogRewardPool | Sonic | `0xa714…f5ec` | 33,858.34 GHOG (~$222.7) | future to this strategy $1.376 max JIT | live; rewards only via staking; owner-controlled alloc/rate | raw_live_state_ex282.json |
| MasonryV3 / Aiden's Garden | Sonic | `0x00083c…`, `0x82acc…`, `0x6875…` | 6,342.93 / 718.59 / 113.21 GHOG | 0 via this bug | no permissionless sweep/harvest matching bug | sibling_scan_summary.json |
| Other chains | — | DefiLlama/deployer lineage | Sonic-only (160 addresses, 86 clusters) | 0 | no cross-chain deployment | dossier discovery + addresses/hand-of-god.json |

- **Duplicate/overlap check:** `pocs/INDEX.csv` has only EX-282 for Hand of God; grep of prior EX reports finds no Hand of God/HogVault/GHOG overlap. Same "stale vault NAV / JIT harvest" class as EX-114 Astro, EX-25 Atrium etc but distinct contracts/addresses/protocol. No duplicate GO exists.

## 7. Timing, locks and maturity

- **Gate:** harvest is permissionless for any EOA once `block.timestamp >= lastHarvestTime + harvestInterval` (lastHarvest 1,790,197,609 + 10,800 = 1,790,208,409; already elapsed by ~82.5M s). Deposit and withdraw are permissionless; no role, oracle, keeper or victim needed. The only gate is being first to harvest after depositing; no lock/maturity (deposit→harvest→withdraw can complete in three consecutive blocks/seconds).
- **Best execution window:** immediately, using three sequential EOA transactions; but profitable only by $0.02 gross. No way to shorten/bypass anything—already atomic except EOA restriction; no funds locked >24h.
- **Dated calendar:** T0 2026-12-30T01:35:25Z (pin) preflight; T0+~2s approve HOGLP; +2s deposit; +2s harvest (EOA); +2s withdraw; +~2-10s swap/remove liquidity; total <1 min; no maturity. **Verdict NO-GO regardless.**

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: strategy paused/upgraded, vault strategy changed, harvest reverts | L | L | Preflight code sizes/hashes/address/paused/interval/GHOG balance; verified non-upgradeable | Owner can pause/change fees; loss bounded to dust capital |
| Market: OS/HOG price or HOGLP liquidity changes | M | L | Live OS/wS pool 166,559 OS + 246,142 wS; HOG-OS stable pair 1,546.8 OS / 424,576.9 HOG; profit dust | Any price move can erase $0.02; irrelevant to $5 bar |
| Execution: EOA-only harvest, RPC/nonce/gas error, minOut=0 swaps | M | L | Dry-run default; preflight; sequential EOA txs; private/own RPC; abort on mismatch | Sandwich on harvest swaps (~36 GHOG) can reduce dust profit; gas sunk <$0.005 |
| MEV/front-run/copycat: competing depositor dilutes or harvester calls first | L | L | No private relay on Sonic; use dedicated RPC; pro-rata shares means harvester cannot steal share; dust value | Worst loss ≈ all-in $4.81 if illiquid HOGLP cannot be unwound, but on-chain exit exists |
| Bridge: LiFi/Relay delay/quote drift, fixed fees > profit | H | L | Live quotes frozen; fallback Sonic Gateway/CEX; fixed cost ~$0.163 roundtrip exceeds $0.021 gross | Cross-chain execution is net negative; do not execute |
| Regulatory/legal: stale-NAV dilution extraction | L | L | Read-only/fork-only work; user broadcasts own key; dust size; no mixer | Minimal |
| Counterparty/admin: owner controls fees/interval/pause/treasury; no proxy | L | L | Owner cannot withdraw vault LP directly; preflight constants; abort on pause/fee changes | Owner could pause harvest or raise totalFee (max 500 = 5%) |
| Token behavior: GHOG/OS/HOG transfer quirks or blacklist | L | L | Verified ERC-20 18dp; fork swaps/transfers succeed; no FoT seen | Standard-token risk only |

- **Worst-case loss:** all-in capital **~$4.81** (principal $4.64 + gas $0.004 + bridge $0.128); if HOGLP cannot be unwound or pool drained, max loss ≈$4.81 plus ~$0.035 return bridge = ~$4.85. Gas-only reproduction loss ~$0.004. Not only upside.

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/foundry.toml`, `broadcast/script/EX282NoGoDemo.s.sol` (minimal Vm interface; dry-run default; `startBroadcast` only when `CONFIRM_BROADCAST` + `PRIVATE_KEY`), `broadcast/run.sh` (preflight + dry-run), `broadcast/submit.sh` (refuses without explicit confirmation + env key/RPC), `broadcast/tx_unsigned.json` (illustrative unsigned steps).
- **Exact commands:** `cd broadcast; export RPC_URL=https://sonic-rpc.publicnode.com; bash run.sh` (dry-run, no tx); reproduction only: `export PRIVATE_KEY` and `DEMO_HOGLP_WEI` then `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX282_NO_GO bash submit.sh`. Env names only; no keys in files.
- **Preflight checks:** chain 146; code sizes 8021/8670/15564/4973/2404/5033; vault.strategy==strategy; paused==false; harvest interval elapsed; strategy GHOG>0; HOGLP totalSupply>0; sender HOGLP balance >= DEMO amount if armed.
- **Expected dry-run output:** `Preflight OK: chain=146 vault_size=8021 strategy_size=8670 supply=3339375921397854251833 balance=7311564497691976380982 strategyGHOG=29957095246151913708` then `DRY_RUN: preflight OK ... DUST ... VERDICT NO-GO.` (`evidence/broadcast_dryrun.log`).
- **Simulation/fork evidence:** `evidence/fork_Fresh.t.sol`, `fork_fresh.log`, `fork_Negatives.t.sol`, `fork_negatives.log`.
- **Private-mempool route:** none documented on Sonic; use dedicated/private RPC (`RPC_URL`) or own node, no public bundler. **Rollback/exit plan:** revert leaves state unchanged; if deposit lands without harvest, call vault.withdraw(shares) directly; if approval only, revoke; never leave approvals.

## 10. Verdict and reasoning

- **NO-GO — `no_go`.** Decisive numbers: fresh fork harvest gain 127.839495 HOGLP → optimized **gross max $0.02132**, **net max $0.0159** after gas/DEX fees; fork result $0.01891 gross; **shortfall to $5 = $4.984**. Future emission stream to strategy is 0.363851 GHOG/day / $0.001133/day; remaining reward pool caps future JIT at **$1.376** (1,660 days), and even 100% capture ignoring fees takes **12.1 years** to reach $5. Atomic flashloan is impossible (EOA-only harvest + no OS/HOG/HOGLP Aave/Balancer liquidity) and unnecessary (capital $4.81 << $500); bridge fixed costs ~$0.16 exceed gross.
- **What would flip to GO:** vault/strategy accumulating a much larger unharvested windfall (roughly >$100 gross at ~3.47 HOGLP/GHOG and current LP price; i.e., >~700 GHOG in strategy), or a permanent change in exit/market depth that makes the harvest windfall >$5 after all costs, or owner reallocating remaining 33,858 GHOG to this strategy with actual executable harvest (not permissionless).
- **Residual caveats for parent:** dossier was directionally correct (bug real, profit dust); we corrected the caller fee (0.45% not 0.045% of OS) and added live optimum/max and stream ceiling; the sibling GHogVault remains blocked by min-amount revert at fresh pin; all live state unchanged numerically over ~1.9 days.

## 11. Evidence index

- `evidence/raw_live_state_ex282.json` — raw block header (`0xaef2…f844a`, ts 1,798,594,525), code sizes/keccaks, all vault/strategy/pair/reward-pool eth_call values, prices (OS $0.02536784475, GHOG $0.00657830948, S $0.02484262718 at 2026-12-30).
- `evidence/calculations.json` / `evidence/calculations.md` — exact arithmetic incl. optimum D*, max profit, stream rate/cap, GHogVault manipulation math.
- `evidence/fork_Fresh.t.sol` + `evidence/fork_fresh.log` — fresh block 84,793,680 PoC PASS (2,103,649 gas; LP gain 127.839494885348927424, profit 19.245247532215445550, callFee 0.064074 OS).
- `evidence/fork_Negatives.t.sol` + `evidence/fork_negatives.log` — 3/3 PASS: contract caller `!contract`, no-deposit harvest only callFee, GHogVault harvest reverts.
- `evidence/flashloan_lenders.json` — Aave V3 Sonic reserve list/absence, Balancer Vault balances, SwapX pair liquidity/1 bp fee and atomicity analysis.
- `evidence/bridge_quotes_sonic.json` — LiFi/Relay live ETH→Sonic and Sonic→ETH quotes with fees/time.
- `evidence/sibling_scan_summary.json` — fresh scan of all 162 lineage addresses; only two live vaults.
- `evidence/broadcast_dryrun.log` — executed `bash run.sh` dry-run output.
- **UNVERIFIED / caveats:** LiFi public quote later rate-limited (429) but values captured from live API at ~01:37Z and frozen in JSON; no private Sonic relay documented (no way to verify nonexistent service beyond docs); GHogVault "free GHOG + manipulation" scenario is a mathematical counterfactual, not executable (no GHOG market).
