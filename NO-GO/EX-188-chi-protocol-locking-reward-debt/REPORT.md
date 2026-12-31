# EX-188 — Chi Protocol — Ethereum

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T19:53:23Z / Ethereum block **26702442** (hash `0xeaf432a53dcd049a2167da0e4a3ea101a01dfe987941a2fe5905c61351e25ebb`)
**Dossier:** `extractables/conditional/EX-188-chi-protocol-locking-reward-debt.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The Chi Protocol bug is real and fork-reproduced at fresh block 26702442: locking stLP_USC in LockingManager `0x06Ad…` transfers stLP before recording the lock, so StakingManager's transfer hook computes future effective balance 0 and sets `rewardDebt[user][CHI]=0`; `claimRewards` then pays `V × rewardPerStakedToken / 1e18` CHI. Draining the full StakingManager CHI balance (658,488.986109544001658960 CHI via `Vmax = 2,449,558,320,599,226,540` wei stLP) sells into the only live exit (Uniswap V2 CHI/WETH) for **0.002348729 WETH = $3.6082 gross** at live Chainlink ETH $1536.23515743. Net before gas is **+$3.5266**, gas (atomic broadcast path 8,105,665 gas at pinned base fee 0.100610014 gwei) costs **$1.2528**, leaving **+$2.2737 (~$2.27) net now**. That is below the $5 GO threshold **even at zero gas** (gross $3.61), so the verdict is **NO-GO**. Minimum all-in capital is 0.026657362 ETH (~$40.95), within the $500 budget; funds lock across the next LockingManager epoch boundary (2026-12-24T22:20:02Z at pin, 2h26m39s) and an atomic flashloan cannot repay principal. A second high-R pool (LP_CHI_ETH) is **not** wired to StakingManager and is not exploitable via this bug.

## 1. Dossier re-derivation against live state

- **Protocol / chain:** Chi Protocol, Ethereum mainnet chain id 1; fresh pin 26702442 (timestamp 1798142003) vs dossier pin 26697005 (timestamp 1798076327). Latest query block 26702741.
- **Deployed code (live `eth_getCode` + keccak in `evidence/live_state_raw.json`):**
  - StakingManager proxy `0x1402452D1FF1066AcB48Aa2d5E4c0Ca81a8a6B16` = 2115 B, keccak `0x1c2186c1…1ed9`; EIP-1967 impl `0x3881d1aAfbc7C519aE7D65177365db9bc283b75D` (9830 B, keccak `0x848b481f…3488d`), admin `0x347451E2BC19CB63E6A370d5Ab8d09591B8704Ea`, slot0=1. `getIsPaused()=false`, owner Safe `0xcdB8d92FA641106fdAEe3CCC6B53a029eDb9c458`.
  - LockingManager LP_USC proxy `0x06Ad9F7DCF8DB10B1a39168e32ace2425a1F88aE` = 2115 B, impl `0xb8aff422aE47A9074271cfc14689EFfF2d4Ac10c` (7786 B, keccak `0x17cd20ac…49c`), slot0=1; lockToken `0x044bCdf7deA1a825B7be24573b738462a4FE9D3f`, rewardToken CHI, epochStartTime 1733696402, epochDuration 86400, stored currentEpoch 543 (stale until `_updateEpoch`), rewardsPerEpoch 10,000e18, totalLockedAmount 593,770,178,709,604,864 wei, CHI balance 20,000e18.
  - LP_USC_ETH pair `0x88d1fFB9F94Fc881ea0D83Dddcdb196EE9DA8739` token0 USC / token1 WETH; reserves 2,316.582188263441756286 USC / 0.040380358416862917 WETH (unchanged from dossier); totalSupply 8.742549313531445818; StakingManager holds 8.742549313531444818 LP (all but 1000 wei).
- **Bug path (verified source; codehash unchanged):** `StakingManager.updateHook` computes sender effective balance as `stakedToken.balanceOf(sender) + lockingManager.getUserBalance(sender)`. `LockingManager.lock` calls `safeTransferFrom(stLP, user, LM, amount)` **before** pushing the `userLocks[msg.sender]` entry. During the hook: `senderCurrentBalance = V + 0 = V`, `senderFuture = V - V = 0` ⇒ `_updateUserRewards` sets `rewardDebt[user][CHI]=0`. After lock, `getUserStakedBalance(user) = stLP.balanceOf(user)(0) + getUserBalance(user)(V) = V`. `claimRewards(LP_USC,user)` computes `(0 + V×R − 0)/1e18` and transfers CHI. `withdrawAllUnlockedPositions` zeroes lock amount before transfer, so the hook resets debt cleanly; `unstake` burns stLP and returns LP.
- **Live reward state:** `getRewardTokenData(LP_USC, CHI)` = `(268819476789783162499927, 1759489619)`; config `(1741795020,1743346620,80000000000000000)` ended 2025-03-30 so `_getTotalPendingRewards()=0` (frozen R). SM CHI balance 658,488.986109544001879107. Vmax = floor(CHI_SM×1e18/R) = 2,449,558,320,599,226,540 wei LP.
- **Fresh fork proof (`evidence/fresh_fork_test.log` & `broadcast_atomic_contract_test.log`):** full exploit+unwind at block 26702442 passes: claim 658,488.986109544001658960 CHI (leaves 220,147 wei CHI dust); CHI V2 sale 0.002348728954622431 WETH (`2348728954622431` wei); final ETH delta +2,295,587,249,366,413 wei before gas; atomic ChiAttacker deployment+unwind test net same. Negative control: fresh stake without lock claims **0 CHI**. Second negative control: locking stLP_CHI in LM `0x371a` yields SM effective balance 0 and claim **0** (no lockingManager configured for LP_CHI).
- **Guards/upgrade:** proxy impls unchanged; owner/admin Safe 3/8; no pause at pin. Owner could pause/upgrade at any time (counterparty risk), not triggered at pin.

### Difference table (dossier vs live)

| Item | Dossier claim (pin 26697005) | Live observation (fresh pin 26702442) | Difference |
|---|---|---|---|
| Pin/gas | ts 1798076327, baseFee 0.063146577 gwei | ts 1798142003, baseFee 0.100610014 gwei (hash 0xeaf432…) | +5437 blocks; base fee 1.59× |
| SM CHI / R | 658488986109544001879107 / 268819476789783162499927 | exact same | unchanged |
| LP reserves/supply | 2316.582188… / 0.040380358…; TS 8.742549313531445818 | exact same | unchanged |
| Claim/net before gas | 655,236.807… CHI (99.5% Vmax); +0.002284485586776225 ETH | 658,488.986… CHI (full Vmax); +0.002295587249366413 ETH; CHI sale 0.002348729 WETH | full Vmax captures extra $0.018 gross |
| Gas / net after gas | 7,959,134 gas @0.0631 gwei = $0.77; net $2.72 | direct 7,903,795 / atomic path 8,105,665 gas @0.10061 gwei = 0.000815511 ETH $1.2528; net **$2.2737** | dossier understated fresh gas; both <$5 |
| Lock wait | ~20h41m (warp to 1798150802) | 2h26m39s at pin (8799 s); next boundary 2026-12-24T22:20:02Z; any lock ≤24h | shorter at fresh pin; still non-atomic |
| LP_CHI_ETH high-R pool | noted R large; only says other surfaces not same finding | `R_CHI=2.3045e28`; SetLockingManager history has only LP_USC→0x06Ad at block 21365180; LM 0x371a not wired; fork lock test claim=0 | **must be ruled out; not exploitable** |
| Other exits | sold CHI in V2 pair | V2 only live exit; V3 1% pool `0xdCb…` liquidity=0, 13 wei WETH + 2.6e-5 CHI dust; CoinGecko tickers empty | realizable gross capped $3.61 |
| Capital | 0.0257 ETH | 0.025841850639620465 ETH + gas 0.000815511 = 0.026657362 ETH ($40.95) | fits $500 |

## 2. Cross-chain funding and repatriation (ETH treasury)

Ethereum mainnet **is** the treasury chain. No bridge is required in either direction. Funding: send native ETH from treasury wallet to attacker EOA on chain 1: 0.02584185 ETH principal + ~0.00082 ETH gas (all-in minimum 0.02665736 ETH ≈ $40.95 at Chainlink ETH $1536.23515743; dynamic Phase1Script requires xIn + maxWeth + 0.003 ETH ≈ 0.029 ETH). Gas token = ETH, no L1 data fee beyond mainnet gas. Repatriation: all proceeds are native ETH on mainnet (router `swapExactTokensForETH` and `removeLiquidityETH`); if WETH dust remains, `IWETH.withdraw`. Fee = 0 bridge; DEX 0.3% + price impact is already inside the 0.002348729 WETH sale computation. Failure modes: epoch boundary missed (max wait resets to next daily 22:20:02 UTC boundary, ≤24h), gas spike (breakeven base fee 0.2904 gwei at pin), pool liquidity removal, owner pause/upgrade. Fallback: none needed; do not execute if state changes (profit already <$5). Full detail in `evidence/bridge_routes.json`.

## 3. Private mempool / front-running

Ethereum mainnet private routes: **Flashbots Protect** `RPC_URL=REDACTED` or **MEV Blocker** `RPC_URL=https://rpc.mevblocker.io` (standard `eth_sendRawTransaction`, keyless public endpoints; alternatives bloXroute/Merkle/Titan require auth). Command: `RPC_URL=REDACTED PRIVATE_KEY=<env> CONFIRM_BROADCAST=YES_EX188 CONFIRM_NO_GO_OVERRIDE=YES ./run.sh --broadcast-phase1` (and similarly phase 2). Phase 1 is a **single atomic contract-creation tx** (`ChiAttacker` constructor performs swap→Mint LP→stake→lock→claim→sell→refund); a searcher cannot insert transactions inside it. If a copycat drains StakingManager CHI before inclusion, the constructor's `require(chiClaimed >= chiSm*99/100)` reverts the entire tx — only gas is lost, no principal locked. A copycat cannot claim for our position (StakingManager uses `msg.sender`) and cannot take over `ChiAttacker` (`unwind` onlyOwner). Phase 2 swaps our own USC only; use private RPC to avoid sandwich. Residual: builder censorship/delay; private RPC trust; public pool price moves. Copycat can only race to drain the same 658,488 CHI, after which nothing is left (220,147 wei dust).

## 4. Flashloan feasibility

Required principal = 0.025841850639620464 ETH (USC/LP acquisition). Tested hypotheses (raw provider balances at pin in `evidence/live_state_raw.json`, summary in `evidence/flashloan_evidence.json`):

1. **Atomic flashloan of required asset — IMPOSSIBLE to repay.** Live WETH liquidity: Aave V3 Pool `0x87870Bca…4fA4E2`, aWETH WETH balance **372,886.555778991122211813 WETH**, `FLASHLOAN_PREMIUM_TOTAL=5 bps`; fork proof `test_aave_flashloan_live_003_weth` flash-borrows 0.03 WETH and repays 0.030015 WETH (premium 0.000015 WETH) in same tx. Balancer V2 Vault `0xBA12…F2C8` holds **1,231.023284400290303291 WETH** (0 CHI, 0 LP_USC, 0 stLP_USC; 0 fee). Morpho Blue `0xBBBB…FFCb` holds **23,854.491526883043882014 WETH** (0 CHI/LP/stLP; `FLASH_FEE=0`). Uniswap V3 USDC/WETH 0.05% `0x88e6…5640` holds **31,488.291753568041247658 WETH** (5 bps tier). A hypothetical 0.02584185 WETH Aave loan fee = `12920925319810` wei (0.0000129209 WETH = $0.0199), repayment 0.02585477 WETH. **But** `LockingManager.lock(amount, 1)` records `endEpoch = currentEpoch+1` and `withdrawAllUnlockedPositions` requires `currentEpoch >= endEpoch`; `_updateEpoch` derives epoch solely from `block.timestamp`/`epochStartTime`. `block.timestamp` is fixed within a tx, so locked principal cannot be withdrawn in the same tx. Immediate cash after claim is only the CHI sale **0.002348729 WETH = 9.09% of principal**; shortfall to repay 0.02585477 WETH is **0.023506 WETH (91%)** before gas. Even zero-fee Balancer/Morpho loans cannot repay. **Impossible atomically.**
2. **Acquisition-only flashloan — IMPOSSIBLE/pointless.** Acquiring USC/LP without lock gives claim=0 (fork control); acquiring + lock leaves principal locked across epoch (cannot repay).
3. **LP/receipt/PT token flashloan — NOT AVAILABLE.** `Aave.getConfiguration(LP_USC)=0`, `getConfiguration(stLP_USC)=0`, `getConfiguration(CHI)=0`, `getConfiguration(USC)=0` (all unlisted); Balancer Vault and Morpho Blue hold 0 LP_USC and 0 stLP_USC; Uniswap V2 pair cannot flash-lend its own LP token; no PT/receipt market found.
4. **Flashloan + collateralized loop — NOT FEASIBLE/ECONOMIC.** No verified lending market accepts LP_USC/stLP_USC/CHI (Aave unlisted; Balancer/Morpho balances 0). Any obscure/OTC collateral venue is UNVERIFIED; even if it existed, gross extraction is $3.61 < $5 and loan fees/interest exceed it. No loop.
5. **Cross-chain / non-atomic variant — best funding is own ETH.** Target chain is Ethereum mainnet (no bridge). Best non-atomic funding: own 0.02584185 ETH + 0.00081551 gas = 0.02665736 ETH ($40.95), fits $500; principal locked 2h26m39s at pin until epoch 747 boundary 1798150802/2026-12-24T22:20:02Z then recovered via `unwind()`.

**Final determination:** **IMPOSSIBLE atomically** (epoch lock prevents same-tx principal repayment; immediate proceeds only 9.09% of principal); non-atomic own capital is required and fits budget, but net $2.27 < $5 ⇒ NO-GO.

## 5. Minimum capital and loopability

- Principal: 0.025841850639620465 ETH ($39.6992) — dynamic test path (swap 0.011348140533757139 ETH to 507,018.282106214781025 USC, LP mint 2,449,709,393,806,294,951 wei, stake Vmax 2,449,558,320,599,226,540 wei).
- Gas: atomic broadcast path measured 8,105,665 gas × (base fee 100,610,014 + priority 10 wei) = 815,511,150,185,960 wei = 0.000815511150185960 ETH ($1.2528); direct-sequence test 7,903,795 gas (0.000795201 ETH/$1.2216). All-in minimum **0.026657362 ETH = $40.95** ≤ $500 (no shortfall; ~$459 headroom). Even at latest observed base fee 0.255 gwei, all-in gas ~$3.10, still <$500.
- **Loopability: not loopable (loops=0).** Binding constraint is the finite StakingManager CHI balance: first claim leaves 220,147 wei CHI (0.000000000000220147 CHI); no repeat profit. Each additional loop needs a new epoch wait (>0 to <24h) and yields dust far below gas. Lock-reward side channel in LM_USC holds 20,000 CHI (rewardsPerEpoch 10,000 CHI) but with period=1 our time-weighted share of epoch 747 rewards is at most ~10,000 CHI (~$0.02–$0.05) and requires holding beyond endEpoch to epoch 748; even maximum possible 20,000 CHI ≈ $0.11 cannot bridge the $5 gap. Stop condition: execute once (or not at all) — after claim SM CHI < 0.001 CHI.

## 6. Maximum profit and siblings

- **Optimized size:** `V` is linear in claim; claim capped by StakingManager CHI balance 658,488.986109544001879107 CHI; exact max claim at Vmax is 658,488.986109544001658960 CHI. Exit is nonlinear: selling into V2 pair 25,437,950.024317871761155827 CHI / 0.093355003807269029 WETH yields exact `floor(658488986109544001658960*997*93355003807269029 / (25437950024317871761155827*1000 + 658488986109544001658960*997)) = 2,348,728,954,622,431` wei WETH. Sensitivity: 10% claim → 0.000240314 WETH ($0.3692); 25% → $0.9194; 50% → $1.8271; 75% → $2.7233; 100% → **$3.6082 gross**. After LP/swap roundtrip net before gas $3.5266; net after gas **$2.2737**. Max theoretical including zero-cost gas remains $3.61 < $5.
- **Sibling table:**

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| StakingManager LP_USC_ETH pool | Ethereum | SM `0x1402…6B16` / stLP `0x044b…9D3f` / LM `0x06Ad…88aE` | SM CHI 658,488.99; exit pool $416.70 (0.09336 WETH) | gross $3.6082; net $2.2737 | **live bug; primary** | fork test PASS; SetLockingManager event block 21365180 |
| StakingManager LP_CHI_ETH pool | Ethereum | stLP `0x8f38…e581` / LM `0x371a…8ff5` | R=2.3045e28 but no lockingManager wired | **$0** via this bug | **not exploitable** | only one SetLockingManager event ever (LP_USC); fork control claim=0 with unrelated LM lock |
| LockingManager LM_USC lock-reward | Ethereum | `0x06Ad…88aE`, CHI 20,000e18 | 20,000 CHI; 10,000/epoch | ≤$0.11 (period=1 share far less) | not counted; needs epoch 748 | R balance read at pin |
| Other LockingManagers 0x371a/0x96f3/0x8a91/0x6ac1 | Ethereum | proxies/impls | 0x371a CHI=0 R=0; 0x96f3 CHI=0 | $0 | no funding/no same bug | live reads in `evidence/live_state_raw.json` |
| Other Chi surfaces (ArbitrageV5, legacy Arbs, ReserveHolder, stUSC/wstUSC, ChiStaking/LPStaking) | Ethereum | dossier addresses | various dust | $0 via this bug | no reward-debt payout path | dossier reconciliation; not re-audited in full |

Caps: 658,488.986 CHI contract balance + V2 exit depth ($3.61 gross) + token value; no larger size possible. Duplicate/overlap: grep `pocs/INDEX.csv`, `extractables/`, prior `EX-01..EX-83` found only EX-188 for Chi Protocol; EX-77 mentions an unrelated StakingManager. No sibling/dossier overlap.

## 7. Timing, locks and maturity

- Best execution window: any block before next epoch boundary, so phase 2 can unlock at the immediately following boundary. At fresh pin (ts 1798142003), effective epoch = `floor((ts-1733696402)/86400)+1 = 746`; stored `currentEpoch=543` is stale until next `_updateEpoch`. Lock period=1 ⇒ startEpoch 747, endEpoch 747; withdraw allowed when computed epoch ≥747, i.e. timestamp ≥ `1733696402 + 747*86400 = 1798150802` = **2026-12-24T22:20:02Z** (wait 8,799 s = 2.4442 h = 0.10184 days). Because epoch length is exactly 86,400 s, any fresh lock waits ≤24h to the next boundary (never >24h), but the lock is non-atomic across blocks.
- Can it be shortened/bypassed? No permissionless epoch warp; `updateEpoch` uses `block.timestamp`; lockPeriod min 1; no early-exit/secondary market for stLP/LP lock; `withdraw(uint256)` ordering produces over-debt not extra value and cannot unlock early. Attacker's principal is recoverable only after boundary.
- Dated calendar: **T0** 2026-12-24T19:53Z pin → phase1 atomic tx (immediate, buys LP, stakes/locks, claims/pays CHI sale) → wait 2h26m39s → **2026-12-24T22:20:02Z epoch 747 boundary** → phase2 `unwind()` withdraws stLP, unstakes LP, removes liquidity, sells USC → proceeds native ETH same tx → repatriation already mainnet. If phase1 lands after 22:20:02Z, shift to next daily boundary 2026-12-25T22:20:02Z (≤24h).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: StakingManager/LockingManager upgraded, paused, or reward state changed | M | H | Broadcast preflight checks EIP-1967 impls, `getIsPaused`, R exact, SM CHI ≥600k, SM LP coverage, token order/reserves; contract constructor repeats checks and reverts | Safe 3/8 owner/admin can pause/upgrade anytime |
| Smart contract: copycat drains SM CHI first or hidden guard changes | M | M | Atomic constructor requires claim ≥99% of chiSm else whole tx reverts; only gas lost; lock/stake state never persists on revert | Race lost => gas loss only |
| Market/exit: CHI/WETH price or liquidity falls/changes | H | H | Live V2 formula + dynamic reserves; max gross already $3.61; no V3/CEX exit; abort if pool changed | Decisive sub-$5 cap; could fall further |
| Execution: gas spike / base fee >0.2904 gwei makes net negative | M | L | Preflight reads base fee; atomic path ~8.1M gas; breakeven 0.2904 gwei at pin; abort/skip; latest observed 0.255 gwei already cuts net to ~$0.43 | Gas cost volatility; still never reaches $5 |
| MEV/front-run: sandwich on USC/CHI swaps; public mempool | M | M | Phase1 atomic contract; private Flashbots Protect/MEV Blocker RPC; phase2 private RPC; 0-slippage guards are zero in contract but atomic? swaps have min=0 (could be sandwiched within tx? constructor same tx can be sandwiched by block ordering but cannot insert between contract calls; could front-run pool state before tx, affecting amounts; requires dynamic checks) | Builder ordering can move pool price before tx; sandwich on phase2 final swap |
| Bridge/cross-chain: none (Ethereum treasury chain) | L | L | No bridge, all ETH mainnet; unwrap WETH locally | None beyond mainnet liveness |
| Regulatory/legal: token classification/sanctions; exploit is unauthorised value extraction | M | M | Do not execute (NO-GO); self-custody; lawful jurisdiction; not legal advice | Legal/ToS risk if executed; protocol could pursue |
| Counterparty/admin: Safe 3/8 ProxyAdmin can upgrade/pause; proxy admin owner | L | H | Preflight codehash/impl checks each phase; abort on any change; no admin role needed for exploit | Admin can patch mid-lock (phase2 revert; principal stuck until fix) |
| Token behaviour: CHI/USC standard ERC20? transfer semantics/fee-on-transfer | L | M | Read codehash/source; fork test transfer/approve/swap succeeded exact amounts; no rebase hooks observed | Unknown blacklist unlikely; verified fork behavior |
| Liquidity/lock: principal locked 2.44h; epoch boundary missed | M | L | Phase1 emits nextEpochStart; Phase2 requires epochNow>=max endEpoch; retry after boundary; capital $40.95 << $500 | Delay up to 24h; owner pause could extend |
| Worst-case loss: gas + failed tx + price move on locked LP | M | M | Atomic phase1 revert caps loss to gas (~$1.25 at pin); after successful lock worst-case principal $40.95 exposed to admin pause/CHI illiquidity for 2.44h (≤24h); phase2 recoverable | Max realistic loss ~$40.95 if protocol paused/broken or LP value collapses (LP is mostly USC/USC pool; LP price could drop), plus gas |

## 9. Execution package

- Files: `broadcast/README.md`, `broadcast/foundry.toml`, `broadcast/script/ChiExploit.s.sol` (`ChiAttacker`, `Phase1Script`, `Phase2Script`), `broadcast/submit.sh`, `broadcast/run.sh`, `broadcast/unsigned_tx.json`.
- Exact commands:
  - `RPC_URL=<mainnet-rpc> ./broadcast/run.sh --preflight` (read-only; no key).
  - `RPC_URL=<rpc> PRIVATE_KEY=<env-only> ./broadcast/run.sh --dry-run-phase1` (forge simulation without `--broadcast`).
  - `RPC_URL=REDACTED PRIVATE_KEY=<env-only> CONFIRM_BROADCAST=YES_EX188 CONFIRM_NO_GO_OVERRIDE=YES ./broadcast/run.sh --broadcast-phase1` → emits `Phase1Done(owner,vLocked,chiClaimed,ethFromSale,ethRefunded,nextEpochStart)` + contract address.
  - Wait until `timestamp >= nextEpochStart` (1798150802 / 2026-12-24T22:20:02Z at pin).
  - `ATTACKER_CONTRACT=<deployed> RPC_URL=<rpc> PRIVATE_KEY=<env-only> ./broadcast/run.sh --dry-run-phase2` then `--broadcast-phase2` with same confirm gates.
- Expected output: phase1 claims 658,488.986109544001658960 CHI, sells for 0.002348728954622431 WETH; atomic contract test final attacker ETH 0.052295587249366413 from 0.05 initial (net +0.002295587249366413 before gas); phase2 returns ~0.0259 ETH principal. Net after gas ~+0.00148 ETH (~$2.27) — below $5.
- Abort conditions: chain id !=1; impl slots changed; paused; R changed; SM CHI <600k; LP supply coverage broken; pair token order/reserves changed; signer balance < dynamic sendValue; minted LP < Vmax; claim <99% chiSm; phase2 too early (epoch < max endEpoch) or no stLP/LP; missing env gates. Script reverts atomically on any failure.
- Simulation/fork evidence: `evidence/fresh_fork_test.sol`, `fresh_fork_test.log`, `broadcast_atomic_contract_test.log`, `broadcast_preflight.log`.
- Private-mempool submission: Flashbots Protect `REDACTED` or MEV Blocker `https://rpc.mevblocker.io` as `RPC_URL` for `--broadcast-phase1/2`; standard raw tx.
- Rollback/exit plan: phase1 failure reverts all state (gas only). If phase1 succeeds, `ChiAttacker` owns the locked stLP; `unwind()` is onlyOwner and retryable after boundary; `sweepToken(token)` recovers ERC20 dust; no third party can withdraw. If protocol paused/upgraded, wait/abort; principal remains in contract/lock.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive numbers at fresh block 26702442: maximum realizable gross $3.6082 (658,488.986 CHI sold into sole V2 exit 0.002348729 WETH × $1536.23515743) — below $5 even with zero gas; net after atomic gas (8,105,665 × 0.100610024 gwei = 0.000815511 ETH = $1.2528) is **$2.2737**. Minimum all-in capital $40.95 (≤ $500). Principal is non-atomically locked for 2h26m39s at pin (epoch boundary 2026-12-24T22:20:02Z; ≤24h); atomic flashloan impossible (immediate proceeds 9.09% of 0.02584 ETH principal; Aave 5 bps fee and Balancer/Morpho liquidity exist but principal cannot unwind same tx). No loop (SM CHI dust 220,147 wei after one shot). What would flip verdict: CHI exit liquidity/value ≥ ~2× (gross >$5) AND acceptance of the sub-24h epoch lock/own capital (or a permissionless atomic unlock), with state still live; currently neither holds. Residual caveat: dossier's LP_CHI pool high-R path is not wired to StakingManager (not exploitable); dossier understated fresh gas cost.

## 11. Evidence index

- `evidence/block_pin_raw.json`, `evidence/block_headers.json` — raw block headers pin 26702442 (hash 0xeaf432…, ts 1798142003, baseFee 100610014) and dossier pin 26697005.
- `evidence/live_state_raw.json` — 74 raw `eth_call`/`eth_getCode`/`eth_getStorageAt` reads at pin: code hashes/sizes, proxy slots, paused/owner, staking tokens, reward data/config, balances, pair reserves, LM epochs/balances, Chainlink ETH/USD, V3 pool state, Aave/Balancer/Morpho liquidity, dossier-pin comparisons.
- `evidence/fresh_fork_test.sol` + `evidence/fresh_fork_test.log` — full foundry fork at 26702442: 5/5 PASS (state, exploit, no-lock control, LP_CHI non-wired control, Aave flashloan 5 bps proof).
- `evidence/broadcast_atomic_contract_test.log` — ChiAttacker constructor+unwind fork test: vLocked 2449558320599226540, chiClaimed 658488986109544001658960, ethFromSale 2348728954622431, final net +2295587249366413 wei.
- `evidence/calculations.json` — exact arithmetic (capital, gas, sale, net, all-in, breakeven).
- `evidence/exit_liquidity.json` — V2 reserves/quote, V3 dead-pool state, GeckoTerminal pools/no CEX.
- `evidence/flashloan_evidence.json` — providers, balances, fees, hypotheses 1–5, final determination.
- `evidence/siblings.json` — both staking pools, SetLockingManager history, other LMs, LP_CHI negative control, overlap check.
- `evidence/bridge_routes.json` — mainnet treasury funding/repatriation/failure modes.
- `evidence/source_excerpts.md` — deployed StakingManager/LockingManager source excerpts.
- `evidence/dossier_reconciliation.json` — claim-vs-live table.
- `evidence/broadcast_preflight.log` — live preflight output (no URL/key).
- Anything UNVERIFIED: obscure private/OTC lending venues for LP_USC/stLP collateral were not exhaustively enumerated (no on-chain market found; Aave/Balancer/Morpho proven absent; irrelevant since gross <$5 and atomic repayment impossible). No other blockers unverified — decisive state/code/exit/flashloan all verified live.
