# EX-90 — Silent Protocol — Ethereum mainnet

**Verdict:** GO · **Category:** `executable_within_budget`
**Confidence:** HIGH · **State checked at:** `2026-12-24T20:48:59Z` / Ethereum block **26702718** (`0x89d9d8ee3cd28aaf303414d38e35a7fdc961099bfa3c0cb855987ce8c36e9679`)
**Dossier:** `extractables/executable_now/EX-90-silent-protocol-fake-ghost-stake.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR
`RewardDistributor.stakeGhost` (`0xEc9d...7398`) still ignores the boolean return of `GHOST.transferFrom`; GHOST returns `false` instead of reverting when balance/allowance is short. A zero-GHOST, zero-allowance EOA records a full 272e18-fragment phantom stake per call (verified live at block 26702718, codehash unchanged `0x514d272e...`), repeats it 20 times (~95.24% of SHHH emissions), waits for accrual, calls `claimAllGhostRewards()` to mint SHHH, and swaps SHHH→WETH→ETH on the live Uniswap V2 pair (`0x54b8...c837`, 198,176.517 SHHH / 0.4168077 WETH, unchanged).
- **Zero principal / zero flashloan**; only gas. First 7-day cycle (20 stakes): 6,467.21 SHHH → 0.0131338 WETH → **$20.24 gross**, gas 6,078,927 @ 0.1146 gwei = **$1.07**, **net now $19.17**. 1-day single stake nets $1.47 (<$5, hence the 7-day cycle is the primary plan).
- **Min capital $1.07** (gas only; setup gas $0.883 + claim/approve/swap $0.190) — far below the $500 budget.
- Loopable: stake once, claim/sell weekly/monthly until the pool's **0.4168077 WETH ($642.45)** cap is exhausted; 1-year weekly net ≈ **$392.79**; optimized 10-year (20 stakes, 8-week claims, 65 cycles) theoretical net **$593.18**.
- **GO `executable_within_budget`**: bug live and fork-proven; profit requires emission accrual time (no principal lock/gate), first planned claim 7 days after setup (2026-12-31T20:48:59Z). Main risks are owner pause/keeper change and pool/competitor selling.

## 1. Dossier re-derivation against live state
- **Chain / pin:** Ethereum mainnet chain id 1, block **26702718**, timestamp `1798145339` = 2026-12-24T20:48:59Z, baseFee `114,554,976` wei, gasPrice `114,554,986` wei. Header in `evidence/block_header.json`.
- **Code hashes (live `eth_getCode` + keccak256, `evidence/code_hashes.json`):**
  - RewardDistributor `0xEc9d072e09641FB70Ac8B7B5Cda6217D0c517398`: 11,284 B, `0x514d272e7f7547e049274b9f55c98959f264cb0dc5e03af55f0320aa166106c4` (unchanged).
  - GHOST `0x15Acb6Cfff11FB49ac81c686A60fE2db3b6596AE`: 9,002 B, `0x08795872431b6715e53aede79b1ea33341d7376b94aea529eb3a41e2f2202332` (unchanged).
  - SHHH `0x3F9EBc26a5B327C2982Ec0A80C5BdAd589D59EF0`: 9,282 B, `0xfb160dd28c37dafd21f88736ae4cc9aba8dedb6d2cba19139b6eb188c869e3b8` (unchanged).
  - SHHH/WETH V2 pair `0x54b866bA55deB44eF7549B245234d01Df632c837`: 11,293 B, `0x5b83bdbcc56b2e630f2807bbadd2b0c21619108066b92a58de081261089e9ce5`; V2 factory `0x5c69...a6f`.
- **Exact bug path (verified source / fork):** `stakeGhost(amount)` calls `_updateGhostRewards(msg.sender)`, then `ghostToken.transferFrom(msg.sender,address(this),amount)` (return ignored), converts amount to gons (`_toGons`), stores `GhostStake.gonsAmount` in `ghostStakes[msg.sender][stakeId]`, increments `ghostStakeCount` and `ghostRewardState.totalGonsStaked`. GHOST `transferFrom` returns `false` when `allowedFragments[from][spender] < amount` (no revert); with zero balance/allowance no GHOST moves. `_earnedGhost` accrues `amount * effectiveTimeDelta * rewardRate / totalCurrentStaked`; `claimAllGhostRewards()` loops stakes, resets rewards and calls `shhhhhhhToken.mint(msg.sender,total)`, authorized because `msg.sender == rewardDistributor`.
- **Live state read (`evidence/live_state.json`, `evidence/raw_rpc.json`):**
  - `paused()=false`, `isInitialized()=true`, owner `0xf5b1dabc99c10d4160a60d74382bf046f9f80717`, keeper `0x483b9531833e4fc1e461fbfb6140669ac2b154af`, recovery `0x0d98b506b29090f6547df1a75eb1c4c3c0511b25`.
  - `ghostRewardState`: rewardRate `11,227,792,859,814,951` wei/s (970.0813 SHHH/day), lastUpdateTime `1748429651`, totalGonsStaked `340,000,000,047,383,365,000,000,000,000,000,000,000`.
  - `getTotalCurrentStaked() = 272,000,000,037,906,692,000` fragments; GHOST balance of RD `36,537,420,000` fragments (36,537.42 GHOST), GHOST totalSupply `38,023,940,000` fragments (38,023.94 GHOST, 6 decimals).
  - Existing live exploiter `0x89b7554A...1330`: `ghostStakeCount=1`, stake0 gonsAmount `340,000,000,000,000,000,000,000,000,000,000,000,000`, startTime `1783588595`, initialized true; GHOST balance `0`, allowance to RD `0`; pending SHHH **163,440.106322576651980736** (theirs; not attacker's).
  - SHHH `totalSupply=833,299.839352602109317052`, inflationPaused false, rewardDistributor=RD, ghostRewardShare 8500, veRewardShare 0, custom rate 5000, lastRewardMintTime `1788368411`; SHHH/RD balance 0.
  - SHHH/WETH pair reserves `198,176.517157692586745258` SHHH / `0.416807743804193933` WETH, pair totalSupply `326.458266858108526594` LP, token0=SHHH, token1=WETH.
- **Path reachable?** Yes. Fresh fork at block 26702718 (`evidence/fork_verify.log`): `test_negative_no_stake_and_old_rd` passes (no stake → 0 rewards + claim reverts; old RD stakeGhost reverts); `test_single_stake_1day` stakes with 0 balance/0 allowance, 1 day later claims 485.040651510207562112 SHHH and swaps to 0.001014608322375522 ETH; 20 stakes 7 days claim 6,467.208687210493271680 SHHH → 0.013133804712131811 ETH; forge tests 6/6 pass at pin.
- **Difference table (dossier vs live):**

| Item | Dossier (block 26691646, 2026-12-23) | Live at block 26702718 | Difference / finding |
|---|---:|---:|---|
| RewardDistributor/SHHH/GHOST/pair codehashes | listed | identical sizes + keccak unchanged | unchanged |
| `ghostRewardState.rewardRate` | 11,227,792,859,814,951 wei/s | 11,227,792,859,814,951 wei/s | 0 |
| SHHH/WETH reserves | 198,176.517157692586745258 / 0.416807743804193933 | identical | 0 |
| Existing live exploiter pending | 161,936.210835971185327552 SHHH | 163,440.106322576651980736 SHHH | +1,503.8955 SHHH (~1.55 days × 970.08/day); stake unchanged, zero GHOST/allowance |
| ETH price | $1,525.89 | $1,541.37 (DefiLlama ts 1798145498) | +1.02% |
| 1-day accrual claim/value | 2 max stakes ≈646.7 SHHH/day ≈$2.06/day | 1 stake =485.0406 SHHH=$1.56 gross/$1.47 net; 10 stakes=881.892 SHHH=$2.84 gross | Dossier per-share rate correct; realized **now** needs accrual; single-stake 1d <$5 |
| Pool extraction cap | ~$636 | 0.4168077 WETH = **$642.45** | +$6.45 from ETH price |
| 1000 SHHH quote | ≈0.0020864 WETH | 0.002086408507029426 WETH | exact match |
| Net economics | not fully costed; implied ~$2.06/day | Primary 7-day 20-stake plan: gross $20.24 − gas $1.07 = **$19.17**; 1-year weekly **$392.79**; 10-year optimized theoretical **$593.18** | Dossier omitted gas/time and did not optimize share/stake count |

## 2. Cross-chain funding and repatriation (ETH treasury)
- **ETH → target chain:** none — the target is **Ethereum mainnet**, the treasury chain itself; native ETH is gas. Minimum funding is simply ETH in the executing EOA (setup gas $0.883; total lifecycle gas $1.073). No bridge/swap needed.
- **Gas-token acquisition:** ETH is native; acquisition via CEX/withdrawal or on-chain swap to ETH if starting from another asset; no wrapped gas token needed.
- **Target chain → ETH (profit exit):** SHHH → WETH via Uniswap V2 router `0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D` path [SHHH,WETH], exact pair `0x54b866bA55deB44eF7549B245234d01Df632c837` (0.30% fee + price impact; 30 bps), then `WETH.withdraw()` unwraps to native ETH. Live quote for 6,467.208687 SHHH = 0.013133804712131811 WETH; fork swap returned exact same wei. No bridge/CEX.
- **Fallbacks/failure modes:** The SHHH/WETH V2 pair is the **only observable exit**: Uniswap V3 factory `0x1F98431c8aD98523631AE4a59f267346ea31F984` has no SHHH/WETH or GHOST/WETH pools at any fee tier (100/500/3000/10000), Sushi V2 factory has no pair, Uniswap V2 has no GHOST/WETH pair (`evidence/flashloan_liquidity.json`). If this pair is drained/paused/loses WETH, realizable value = $0 (no CEX/OTC/alternate market observed). There is no bridge risk.
- **Net repatriated value:** $20.24 gross less $1.07 gas = **$19.17 net** for first 7-day cycle; all values in ETH already.

## 3. Private mempool / front-running
- **Ethereum mainnet private route:** **Flashbots Protect** `REDACTED` (or **MEV Blocker** `https://rpc.mevblocker.io`). Exact command: `export PRIVATE_RPC_URL=REDACTED; CONFIRM_BROADCAST=YES CONFIRM_MAINNET=YES ACTION=claim SELL=1 ./submit.sh` (equivalently `forge script script/SilentExploit.s.sol:SilentExploit --rpc-url "$PRIVATE_RPC_URL" --broadcast ...`). Never submit claim+swap to a public mempool; `run.sh --dry-run` uses read-only RPC only.
- **Copycat analysis:** Stake txs carry zero value/profit and can be copied harmlessly (they just add share and dilute each other). The value tx is `claimAllGhostRewards` + approve + swap; a searcher seeing it in a public mempool could copy the claim for their own already-staked address or sandwich the SHHH→WETH swap (the pair has only 0.4168 WETH and 198k SHHH; 6,467 SHHH is ~3.3% of SHHH reserve). Mitigation: private RPC submission, set `MIN_WETH_OUT`, and separate/private claim+swap. Because attacker-specific stakes are keyed by `msg.sender`, a copycat cannot claim the attacker's accrued SHHH; worst case is sandwich/price degradation or gas race on the public copy of the swap.

## 4. Flashloan feasibility
All hypotheses tested with live on-chain proofs (`evidence/flashloan_liquidity.json`, pin 26702718):
1. **Atomic flashloan of required asset GHOST:** **unnecessary/impossible for GHOST, required amount effectively 0.** `stakeGhost` requires no GHOST transfer (GHOST `transferFrom` returns `false`, ignored); zero balance/allowance suffices. If one tried to borrow GHOST anyway: Aave V3 data provider `0x7B4E...bff8` `getReserveTokensAddresses(GHOST)` reverts/no reserve (GHOST not listed); Balancer V2 Vault `0xBA12...F2C8` GHOST balance = **0**; Uniswap V3 `getPool(GHOST,WETH,fee)` = `0x0` at all 4 tiers; Uniswap V2 GHOST/WETH pair = `0x0`; Sushi GHOST/WETH = `0x0`. GHOST totalSupply is only 38,023.94 GHOST, so no deep lender exists.
2. **Other assets/liquidity checks:** Aave V3 aWETH `0x4d5F...14E8` holds **372,880.064602453763899123 WETH**; Balancer V2 Vault holds **1,230.734457966252002233 WETH**; both 0 GHOST/0 SHHH; Aave flashloan fee would be 5 bps (~0.05%) if used, but no token acquisition is needed. Uniswap V3 no SHHH/GHOST pools; only V2 pair has 198,176.517 SHHH + 0.4168077 WETH. Native ETH cannot be flashloaned for gas.
3. **Acquisition-only flashloan:** not needed — exploit starts with 0 GHOST and 0 allowance; buying GHOST would require an unavailable market and adds cost. No WETH/USDC acquisition required.
4. **LP/receipt/PT token flashloan:** SHHH/WETH V2 LP token exists (totalSupply 326.458 LP) but `RewardDistributor` accepts no LP/receipt/PT token; flash-borrowing LP/SHHH does not help because SHHH is the output, not input.
5. **Flashloan + collateralized loop:** no collateral, lending market, or loop needed; phantom stake requires zero principal. No borrow/repay path exists or is useful.
6. **Cross-chain / non-atomic variant:** each `stakeGhost` is atomic and permissionless; reward accrual is inherently time-based (cannot flashloan elapsed time/emissions). Non-atomic substitute is own-gas EOA staking now and claiming later; capital locked = 0, gas only.
- **Final determination:** **unnecessary** — capital is gas dust ($0.883 setup / $1.073 all-in first cycle) because required principal is zero and GHOST has no lender liquidity. `flashloan_feasible=false`, provider `none (zero principal; GHOST no lender liquidity)`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability
- **All-in minimum:** zero token principal; setup gas 20 stakes = 5,000,888 gas @ 114,554,976 wei = 0.0005728 ETH = **$0.883**; later claimAll+approve+swap gas 1,078,039 gas = $0.190; full 7-day cycle gas **$1.073**. A single stake 1-day cycle needs ~$0.089 total gas for $1.47 net. Both far below **$500**; shortfall = $0.
- **Loopability:** **yes** — one-time setup of 20 phantom stakes (share 95.2381% of emissions; existing live stake holds 1/21), then repeat claim+sell. Binding constraints: (a) total emissions 970.081 SHHH/day and (b) finite pool WETH 0.4168077 WETH; gas is minor. Weekly 20-stake simulation (constant-product, exact reserves, 0.30% fee): year-1 net **$392.79** (52 claims; final WETH reserve 0.155); optimizing claim interval/horizon, every 8 weeks over 10 years (65 cycles) yields **$593.18 net** with 0.023389 WETH left. Profit per first cycle $19.17; cumulative decay curve from price impact: week 1 WETH out 0.01313, week 52 cumulative 0.261804 WETH, 10-year cumulative 0.393419 WETH (pool WETH cap 0.4168077 = $642.45 gross). Stop condition: marginal claim gas exceeds remaining sale value or pool WETH reserve near zero / emissions paused / RD paused.

## 6. Maximum profit and siblings
- **Optimized size:** With 20 stakes share is 95.24%; adding stakes has O(N²) setup gas and diminishing share (20→50 stakes raises 7d gross only 0.01313→0.01351 WETH while gas rises ~$0.88→$3.86). 20 stakes is near-optimal for 7-day/first cycle; 10–30 stakes for 1-year plan. Max live-liquidity-capped theoretical: **$593.18 net over 10 years** (0.393419 WETH gross $606.24 less $13.05 gas) vs absolute pool WETH $642.45. 1-year practical weekly net **$392.79** (0.261804 WETH gross $403.48 − $10.69 gas). No oracle/NAV marks used; every dollar comes from live V2 WETH reserve.
- **Sibling table:**

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| Silent RewardDistributor (target) | Ethereum | `0xEc9d...7398` / GHOST `0x15Ac...96AE` / SHHH `0x3F9E...9EF0` | pair 0.4168 WETH ($642.45) + 198,176.5 SHHH | **$19.17 first 7d; $392.79 1yr; $593.18 max 10yr** | LIVE fork-proven at 26702718 | evidence/live_state.json; fork_verify.log |
| Old RewardDistributor v1 | Ethereum | `0x5FE657e51564ABb0083A30BB749C89DF8D60aC2f` | 1,434.064 GHOST staked (fragments 1,434,064,000) | $0 | `isInitialized()=false`; unprivileged `stakeGhost` eth_call reverts selector `0x87138d5c`; cannot exploit | evidence/old_sibling_rd.json |
| Silent deployments on Arbitrum | Arbitrum | 14 addresses in `addresses/silent-protocol.json` | no GHOST/SHHH/RewardDistributor deployment | $0 | no same bug/subsystem on Arbitrum | campaign addresses/silent-protocol.json |
| Existing live same-bug exploiter | Ethereum | `0x89b7554A...1330` | pending 163,440.106 SHHH (belongs to beneficiary `0xb7Af...433e`) | $0 to attacker | not attacker-controlled; only proves bug active; its 163,440 SHHH tokens are not claimable by new attacker | evidence/live_state.json |
| Uniswap V3 / Sushi / V2 GHOST-WETH pools | Ethereum | factory queries | none exist | $0 | no alternate market or exit | evidence/flashloan_liquidity.json |
| Other SHHH pairs | Ethereum | Uniswap V2/Sushi/V3 queries | only V2 SHHH/WETH pair | same pool cap | no alternate exit | evidence/flashloan_liquidity.json |
| Duplicate/overlap check | All dossiers/prior reports | `pocs/INDEX.csv`, `extractables/` | — | — | Only EX-90 targets Silent Protocol/RewardDistributor; EX-34 "ghost-position" is unrelated Delta protocol; no prior EX-01..EX-83 report overlaps | pocs/INDEX.csv |
- **Total cap:** 0.4168077 WETH gross from the only exit pool = **$642.45**; net max after gas ~$593 over 10 years. No sibling adds extractable value.

## 7. Timing, locks and maturity
- **Best execution window:** Immediately — `paused=false`, `initialized=true`, rewardRate active; write txs any block. There is no gate/epoch/oracle/victim/keeper required; `stakeGhost` is permissionless with no role. Keeper activity only affects rate when `distributeRewards()` is called (last call `1788368411` ≈ 2026-09-03; stale rate has accrued continuously).
- **Locks / maturity >24h:** No funds locked; profit requires emission accrual. First planned 7-day cycle matures **2026-12-31T20:48:59Z** (pin ts 1798145339 + 7 days); `maturity_days=7`, `maturity_date=2026-12-31T20:48:59Z`. Shorter 1-day claim is possible (~$1.47 net for 1 stake; 10 stakes ~$2.50 net) but below $5; accrual cannot be shortened without more stakes/dilution; can claim continuously once pending >0. No secondary market for accrued rewards exists.
- **Dated execution calendar:** **T0 2026-12-24T20:48Z** preflight/fork verify → same day broadcast 20 `stakeGhost` txs privately (gas $0.883, no value, ~1–2 min) → wait 7 days (emission accrual) → **T+7d 2026-12-31T20:48Z** `claimAllGhostRewards` + approve + swap SHHH→WETH privately (~$1.07 gas total including setup) → WETH unwrap → ETH; repeat claims weekly/8-weekly until stop condition. If front-run/diluted by new stakes, share adjusts pro-rata; no principal loss.

## 8. Risk assessment
| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: RewardDistributor paused or recovery withdraws (recoveryAddress/owner) | M | H | Preflight `paused`/state; claim promptly after each accrual; owner/recovery are privileged and could pause/change | Earned SHHH stays unclaimable while paused |
| Smart contract: code upgrade/change (RewardDistributor/SHHH/GHOST/pair) | L | H | Exact codehash checks in preflight; abort on change; no proxy observed | None after hash check |
| Smart contract: reward rate reduced/stopped by keeper (`distributeRewards` called with different supply or inflation paused by SHHH owner) | M | H | Monitor `ghostRewardState.rewardRate` and `inflationPaused`; claim/sell sooner rather than wait years; max 10yr model theoretical | Future rate not guaranteed |
| Market: SHHH price collapse/slippage on shallow V2 pool | H over long horizon | H | Sell in small claims; monitor reserves; stop when marginal revenue < gas; 10yr model accounts constant-product impact | Pool WETH cap $642.45; no alternate exit |
| Market: existing live exploiter or other copycats claim/sell 163,440+ SHHH, draining WETH | M | H | Include in monitoring; do not count existing pending; claim first cycle early; private claim/swap | Pool can lose >50% WETH from one large sell |
| Execution: tx revert, gas spike, wrong chain/nonce, RPC failure | L | M | Preflight chainid/codehash/state; fork tests 6/6; ephemeral dry-run; gas limits; private RPC | Cost limited to gas (~$0.03–$1.07) |
| MEV/front-running: sandwich claim+swap in public mempool | M | M | Flashbots Protect/MEV Blocker via `PRIVATE_RPC_URL`; `MIN_WETH_OUT`; separate claims | Residual builder/private-RPC trust |
| Bridge: not applicable (Ethereum native, no bridge) | L | L | No bridge exposure; ETH is treasury gas and exit asset | None |
| Regulatory/legal: token/emission characterization, tax, sanctions | L | L | Permissionless on-chain interaction; no KYC in contracts; consult local rules; small size | Reporting/tax obligations |
| Counterparty/admin: owner/keeper key compromise or malicious pause; GHOST/SHHH admin roles | L | H | No dependence on admin action to execute; monitor state before each claim; never lock principal | Privileged pause/rate change can end stream |
| **Worst-case loss** | — | — | Setup+claim gas at risk only (~$1.07) if paused/reverted/drained before sale; if sale executes into falling pool, proceeds can approach $0 but no principal was ever at risk; worst-case cost ≈ $1.07 plus gas of repeated claims if chasing stream (cap at ~$1–2) | ~$1.07 worst-case cash loss |

## 9. Execution package
- **Files:** `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/foundry.toml`, `broadcast/script/SilentExploit.s.sol`, `broadcast/test/SilentLive.t.sol`, `broadcast/unsigned_txs.json`, vendored `broadcast/lib/forge-std/`.
- **Env (names only):** `RPC_URL` (or `ETH_RPC_URL`), `PRIVATE_KEY` (broadcast only; dry-run ephemeral if unset, never printed), `PIN_BLOCK=26702718`, `STAKE_COUNT=20`, `ACTION=stake|claim`, `SELL=1`, `MIN_WETH_OUT`, `PRIVATE_RPC_URL`, `CONFIRM_BROADCAST=YES`, `CONFIRM_MAINNET=YES`, `GAS_LIMIT`.
- **Exact commands:**
  - Dry-run: `cd execution-campaign/reports/EX-90-silent-protocol-fake-ghost-stake/broadcast && RPC_URL=... PIN_BLOCK=26702718 ./run.sh --dry-run` — preflight + 4 fork tests + script simulation; captured in `evidence/dry_run.log`.
  - Broadcast stake: `ACTION=stake STAKE_COUNT=20 CONFIRM_BROADCAST=YES CONFIRM_MAINNET=YES PRIVATE_KEY=... PRIVATE_RPC_URL=REDACTED ./submit.sh`
  - Broadcast claim/sell after accrual: `ACTION=claim SELL=1 MIN_WETH_OUT=250000000000000 CONFIRM_BROADCAST=YES CONFIRM_MAINNET=YES ./submit.sh` (example min 0.00025 ETH).
- **Preflight checks / abort conditions:** chainid 1; head age <600s; RD/GHOST/SHHH/pair codehash exact; `paused=false`; `isInitialized=true`; totalCurrentStaked>0; ghostRewardState.rewardRate>0; pair WETH reserve>0; for claim pending>0; env confirm flags = YES. Any failure aborts before signing/broadcast.
- **Simulation/fork evidence:** `evidence/fork_verify.log` (6/6 tests at pin 26702718), `evidence/dry_run.log` (preflight at 26702759 + 4/4 tests + simulation of 3 stakes: `attacker_stake_count 3`, `attacker_ghost_balance 0`).
- **Rollback/exit plan:** stake revert leaves zero state; claim revert no mint; claim succeeds/swap fails leaves SHHH in EOA, retry approve+swap manually; if pool drained, stop spending gas (SHHH value $0). No principal/borrow to unwind.

## 10. Verdict and reasoning
**GO (`executable_within_budget`).** Live state at Ethereum block 26702718 confirms vulnerable code hashes, `paused=false`, `isInitialized=true`, active rewardRate 11,227,792,859,814,951 wei/s, existing live same-bug stake, and the only exit pool holding 0.4168077 WETH ($642.45). Zero-GHOST/zero-allowance stake is fork-proven (6/6 tests) and swaps claimed SHHH to ETH on the live pair. Minimum capital is **$1.07** (gas only; zero principal) vs $500 budget (shortfall $0). Expected net for the first 7-day 20-stake cycle is **$19.17** (gross $20.24 − gas $1.07); 1-year weekly net **$392.79**; theoretical 10-year optimized net **$593.18** limited by pool WETH. Category `executable_within_budget` (no principal lock/gate; emission accrual 7 days to first planned claim, maturity 2026-12-31T20:48:59Z). Decisive caveats: owner can pause/change rate; pool is shallow and existing exploiter's 163k pending could be sold; these are risks, not blockers. If emissions stop entirely before any claim or pool WETH is drained, value becomes $0 and only ~$1 gas is lost.

## 11. Evidence index
- `evidence/block_header.json` — pinned block 26702718 hash/ts/baseFee/gasPrice/chainId.
- `evidence/code_hashes.json` — live code sizes/keccak for RD, GHOST, SHHH, pair, live exploiter, old RD.
- `evidence/live_state.json` — all decoded live reads (RD/shhhhhh/GHOST/pair state, live stake, pending).
- `evidence/raw_rpc.json` — raw JSON-RPC requests/responses at pinned block.
- `evidence/swap_quotes.json` — Router.getAmountsOut quotes for 485/1000/6173/6467/5000/10000/100000 SHHH.
- `evidence/flashloan_liquidity.json` — Aave/Balancer/Uniswap V2/V3/Sushi liquidity & pair checks.
- `evidence/old_sibling_rd.json` — old RewardDistributor v1 state/revert.
- `evidence/fork_verify.t.sol`, `evidence/fork_verify.log` — 6/6 fork tests at pin 26702718 (state, negative controls, 1d and 7d claim/sell gas/outputs).
- `evidence/dry_run.log` — guarded `run.sh --dry-run` preflight + tests + script simulation.
- `evidence/calculations.json` — exact math/plans/max horizon.
- `evidence/prices.json` — DefiLlama price snapshot (ETH $1541.370285 at ts 1798145498).
- `evidence/UNVERIFIED.md` — limitations (future rate/pause/price, gas variance; no broadcast/sign).
