# EX-294 — SunflowerSwap — Ethereum mainnet

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-30T01:32:59Z / Ethereum block `26739863`
**Dossier:** `extractables/conditional/EX-294-sunflowerswap-v1-v2-reward-sweep.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The V1→V2 `getAmountV1()` reward-debt bypass is live in unchanged bytecode on Ethereum mainnet at block `26739863` and was reproduced on a fresh fork (5/5 tests PASS, including an atomic Aave V3 flashloan proof). However, **two live automated sweepers already harvest 100% of the V2 MasterChef SFR stream every ~41–125 blocks**: the MasterChef SFR balance is **0**, and only **0.015199 SFR (~$0.016)** has accrued in the 18 blocks since the last update. A full-cycle sweep costs **~$0.042** in gas, so executing now nets **−$0.0266**. Over an observed 10.09-hour / 3000-block window, 28 bot sweeps captured 2.68828 SFR ($2.845 gross) while paying $2.690 gas, leaving **$0.155 combined net** for both bots. The stream is not capturable at ≥$5 by a new entrant. **Verdict: NO-GO** (not maturity-gated: the stream is already consumed, marginal net ≈ 0 or negative).

## 1. Dossier re-derivation against live state

- **Chain / pin:** Ethereum mainnet (chain id 1), fresh pin block **26739863**, hash `0xe2198a0b161e90cfb7c7d309ae4c2041a377bc1b1001481106ca9fd2e5618b21`, timestamp `1798594379` = **2026-12-30T01:32:59Z**.
- **Contracts and code hashes (unchanged):**
  - V2 MasterChef `SunflowerMainV2` `0x8E678b655A6b6e7f31747557a6a90A529B67A990`, 8,322 B, keccak256 `0xff8843fbef5e020c1a07fac82f4fb25e27d39e07576b09fab4d017d8ce6edeb7` (identical to dossier/recon).
  - V1 MasterChef `SunflowerMain` `0x85FfB40D73759E7268C1ddE27E02AdC53BeE6873`, 8,432 B, `0x9cada23f0e40c522542bd904da9f7a691ae6dad189e84156af05138aadd6de0a`.
  - SFR `0x8ab98C28295Ea3BD2DB6aC8b3CA57A625C054BD1`, 6,887 B, `0xbc2599556ed9bb21c184608bea69f744879e5df728745b4fd306d157cea61dac`.
  - PCC `0xed6b0dC3AA8dE5908aB857a70Cb2Ff657d9b6C5d`, 7,476 B, `0x091ee04112103bfc09de2c9e913749e8868e3b437b838a287ab78db847ec922c`.
  - V2 router `0xB9Ae860bAf9D2708F616c226A13303C5abA5c513`; SFR/WETH pair `0x28f72434D130029254Fd04d772077d3bF08C032A`; PCC/WETH pair `0xB8c8a742D62f0A8b39F3F0c9E61C6C1f6b9A552B`.
- **Bug path in deployed code (verified from `evidence/SunflowerMainV2_deployed.sol`):**
  - `getAmountV1(account)` returns `sunflowerMainV1.userInfo(3, account)` dynamically while pool 3 has `allocPoint=2000` and `SFR.totalSupply() >= halfPeriod` (10,000e18; live 36,374.36e18).
  - `deposit(3, 0)` computes `userAmount = user.amount + getAmountV1(msg.sender)`, then `pending = userAmount * accSunflowerPerShare / 1e12 - user.rewardDebt`. A fresh V2 user has `rewardDebt = 0`, so the **entire historical `accSunflowerPerShare`** times the fresh V1 stake is claimable. `safeSunflowerTransfer` caps payment at the MasterChef's entire SFR balance across all pools.
  - `emergencyWithdraw(3)` sets `user.amount=0` and `user.rewardDebt=0` (and transfers `user.amount` PCC = 0), re-arming the full historical claim for the next `deposit(3,0)` while the V1 PCC stake is untouched.
  - `massUpdatePools()` is permissionless and mints 90% of all active-pool rewards to the MasterChef and 10% to devaddr `0xDE123ABC0D3E8caD8f9B4395afeb627A92B401c2`.
  - There is no pause guard on V2; owner `0xdd5b67e58b3a0ad20757c10cee9b0e33331eaafd` can only `set`/`add` allocations; not changed at pin.
- **Fresh fork proof** (`evidence/fork_test_eth_26739863.log`): at block 26739863, `test_sweep_now_math` minted and swept exactly `15198935294117643` wei SFR (0.0151989 SFR); `test_interval_60_and_100` proved two consecutive re-armed cycles (after 60 blocks: 0.065862 SFR; after 100 more: 0.084439 SFR); `test_sweeper_lean_gas` measured 389,693 gas for a single-call `massUpdatePools + emergencyWithdraw + deposit(3,0)`; `test_aave_flashloan_atomic` succeeded with Aave V3.
- **What changed since dossier pin:** live bots are actively calling the exploit every ~41–125 blocks, constantly resetting `lastRewardBlock` and draining the MasterChef SFR balance.

### Dossier claim vs live observation

| Item | Dossier said (block 26726755, 2026-12-28T05:32:11Z) | Live at block 26739863 (2026-12-30T01:32:59Z) | Difference / correction |
|---|---|---|---|
| Block | 26726755 | 26739863 | +13,108 blocks (+43.74 h) |
| V2 SFR balance | 0 at pin | **0** | Unchanged because bots sweep; `lastRewardBlock` is now 26739845 (18 blocks before pin), not near old pin |
| SFR totalSupply | 36,362.034389 SFR | 36,374.364291 SFR | +12.3299 SFR minted and captured by bots/dev |
| pool3 `accSunflowerPerShare` | 1,399,349,859 | 1,399,947,779 | +597,920 (13,108 blocks of accrual) |
| pool3 `lastRewardBlock` | not stated | **26739845** | Bots reset it 18 blocks before pin via `massUpdatePools` |
| SFR/WETH reserves | 28,834.10 SFR / 19.8385 WETH | 28,845.1925 SFR / 19.8309 WETH | Small drift; SFR price $1.0585 at ETH $1539.58 |
| PCC/WETH reserves | 2,299,942.48 PCC / 4.88265 WETH | 2,299,942.4766 PCC / 4.88271465 WETH | Unchanged; PCC price $0.0032685 |
| ETH price | $1,556.01 | $1,539.58 Chainlink (WETH/USDT pair $1537.69) | -1.05% |
| 100k-block reward | 84.4824 SFR, net +$85.7 using 0.5 WETH capital | Arithmetic verified: 84.4385 SFR; **unreachable** because bots reset every ~41–125 blocks | Dossier assumed a quiet 100k-block wait; live bots take each 41–125-block slice |
| Capital required | 0.5 WETH (~$778, >$500) for 213k PCC | Minimal to sweep 100k-block accrued SFR is 60,315.49 PCC ($197.1 principal); to sweep current 18-block accrual only **10.86 PCC ($0.0355)**; 0.5 WETH was 3.5× over-sized | Dossier overstated required capital and round-trip loss; optimal no-competition net at 100k blocks is $87.62, not $85.7 |
| Gas | 1.2–1.6M gas (~$1.6–1.9) | Full bot cycle 525,331 gas avg; at 0.05247 gwei incl. 0.005 gwei tip and ETH $1539.58 = **$0.0424**; lean sweep 389,693 gas + 21k base = **$0.0332** | Dossier gas estimate assumed 0.74 gwei / $1.6–1.9; live gas is ~$0.04, still above current 18-block reward $0.016 |
| Competition | Not analyzed | **2 live bots, 28 sweeps / 10.09 h; net $0.155 combined after measured $2.690 gas** | Decisive change; makes the stream economically non-capturable |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **Target chain is Ethereum mainnet** (the treasury chain). No cross-chain bridge is needed for principal, gas, or profit.
- **ETH → target:** none — sender needs ETH on Ethereum mainnet for gas and `SWEEP_ETH` (default 0.00025 ETH = $0.385). Gas token is native ETH; WETH is used only inside the router swaps.
- **Target → ETH:** none — swept SFR is sold to WETH and router `swapExactTokensForETH` unwraps to native ETH in the same transaction; the helper returns all ETH to the sender. Exit liquidity: SFR/WETH pair holds 28,845.19 SFR / 19.8309 WETH (~$30.5k); selling 84.44 SFR returns 0.05741 WETH ($88.38 at $1539.58) with ~1.4% price impact+fee; selling the current 0.0152 SFR returns 0.00001042 WETH ($0.0160). PCC/WETH pair holds 2,299,942.48 PCC / 4.8827 WETH (~$7.5k).
- **Gas-token acquisition:** native ETH already held; no bridge.
- **Fallback:** keep WETH instead of unwrapping if desired; SFR can also route via SFR→PCC→WETH (quote 11 SFR→6,059,878,766 gwei; slightly lower than direct 11 SFR→0.007537 WETH? direct 11 SFR = 0.007537 WETH vs via PCC 0.006060 WETH; direct is better). SFR/USDT pair has only $13.6 USDT, unusable.
- **Net repatriated value:** ETH is same-chain; all-in net now is **−$0.0266** after gas and swap loss (gross $0.0160).

## 3. Private mempool / front-running

- **Route:** Flashbots Protect RPC `REDACTED` or MEV Blocker `https://rpc.mevblocker.io`; command `forge script script/Sweep294.s.sol:Sweep294 --rpc-url "$PRIVATE_RPC_URL" --broadcast -vvvv` (submit.sh requires `PRIVATE_RPC_URL` and `CONFIRM_BROADCAST=YES`).
- **What copycats see / can steal:** the exploit is public on-chain and already actively exploited by two bots:
  - `0xf3939465534656AddDdC0332B7AC9cA3A166527f` (4,319-byte contract; EOA `0xF62B10B2A9C717f4a1E8A327d4494cF972aAA156` calls selector `0x5afb5777`; full buy 50 PCC → V1 stake → `massUpdatePools` → `emergencyWithdraw(3)` → `deposit(3,0)` → sell SFR → unstake/sell PCC in one tx; 513,909–535,474 gas; zero priority fee).
  - `0xd3cbdc13da47743f9f262da9deb4dfac82ec20e5` (23-byte EIP-7702 delegation designee; same sweep pattern).
- Both bots watch blocks; any public-mempool tx would be front-run in the next block. Even a private bundle only protects ordering within its target block; bots already sweep continuously every ~41–125 blocks. Because they pay **0 priority fee** and rely on base fee, our private transaction can be ordered first in a block by paying a small tip, but the time interval between bot sweeps is already shorter than the 47.5-block break-even, so the economic edge is ~$0.00–0.03 per race and not scalable to $5.
- `emergencyWithdraw(3)` / `deposit(3,0)` reset only the attacker's own V2 accounting; a failed race reverts the helper (no SFR received → `"no SFR swept"`), costing only gas.

## 4. Flashloan feasibility (all hypotheses)

1. **Atomic flashloan of required asset (PCC/WETH): FEASIBLE, fork-proven.** Aave V3 Pool `0x87870Bca3F3fD6335C3F4ce8392D69350B4fA4E2` holds **405,054.599 WETH** liquidity via aWETH `0x4d5F47FA6A74757f35C14fD3a6Ef8E3C9BC514E8` at pin; `FLASHLOAN_PREMIUM_TOTAL() = 5` (0.05% / 5 bps). Fork test `test_aave_flashloan_atomic` borrowed **0.0005 WETH** (≈ 213 PCC), fee **0.00000025 WETH** ($0.000385), executed the entire exploit, sold SFR/PCC back to WETH, approved Pool repayment (`amount+premium=0.00050025 WETH` pulled by Pool `transferFrom`), and left **+0.00000742264 WETH ($0.0114) before gas** in the receiver. Feasible interface: `flashLoanSimple(receiver, WETH, amount, "", 0)` + `executeOperation` approve Pool; repayment exact `amount + amount*5/10000`. Alternative lender: Uniswap V2 PCC/WETH pair `0xB8c8…` holds **2,299,942.48 PCC / 4.8827 WETH**; Uni V2 flash swap of 10.86 PCC costs 0.3% = 0.0326 PCC ($0.0001). Balancer V2 Vault `0xBA122…` holds 1,215.46 WETH too. **Fork proof PASS but does not rescue economics:** gross now $0.016 vs full-cycle gas $0.042, net −$0.027.
2. **Acquisition-only flashloan: FEASIBLE but UNNECESSARY.** Borrowing 0.0000215 WETH (≈$0.033) to buy 10.86 PCC costs 5 bps = 1.1e-8 WETH ($0.000017); capital is dust (<$0.10) and well under the $500 budget. Minimum PCC for full 18-block sweep = `0.015198935e18 * 1e12 / 1,399,947,779 = 10.8568 PCC` ($0.0355).
3. **LP / receipt / PT token flashloan: NOT APPLICABLE.** The exploit stake is plain PCC deposited into V1 pool 3; there is no LP/receipt/PT token whose flashloan simplifies it. V1 SFR_V1 has no DEX pair (`getPair` returns `0x0` on both V1 and V2 factories).
4. **Flashloan + collateralized loop: NOT APPLICABLE / NEGATIVE.** No leverage is needed; flashloan principal is ~0.03–200 USD, and a collateralized loop would add interest, gas and liquidation risk without increasing the capped MasterChef SFR balance. Lending markets on Ethereum do not accept PCC as collateral (checked indirectly: no need; capital dust).
5. **Cross-chain / non-atomic variant:** not needed; atomic same-chain execution exists. Non-atomic multi-tx is strictly worse: the attacker's PCC stake and pending claim sit exposed while bots reset `lastRewardBlock`; manual separate tx would also cost multiple base fees.
6. **Final determination:** **feasible** (Aave V3 WETH 405,054.6 WETH liquidity, 5 bps; Uni V2 PCC flash swap 0.3%); **unnecessary** because minimum capital is $0.10 dust; **economically non-viable** now due to $0.042 gas vs $0.016 gross and active bots. `verdict.json`: `flashloan_feasible=true`, provider `Aave V3 Pool (WETH, 5 bps); Uniswap V2 PCC/WETH pair flash swap (0.3%)`, `flashloan_fee_usd=0.000385` for the 0.0005 WETH fork-tested borrow (minimum-size fee $0.000017).

## 5. Minimum capital and loopability

- **All-in minimum at pin:**
  - Principal: 10.8568 PCC = **$0.0355** (bought with ≈0.0000215 WETH; $0.000017 flashloan fee if borrowed).
  - PCC round-trip loss: **$0.000213** (two 0.3% fees + price impact on $0.0355 principal).
  - Gas: full-cycle 525,331 gas at 0.05247 gwei = **$0.0424**; lean sweep-only 389,693+21,000 base = $0.0332, plus eventual SFR sale (~100k gas ≈ $0.008).
  - Total **~$0.08–$0.10** all-in (or ~$0.043 with Aave flashloan principal + fee + gas), far below the **$500** budget. **No capital gate.**
- **Loopability:** mechanically **yes** — after a sweep, `emergencyWithdraw(3)` resets V2 `rewardDebt` while the V1 PCC stake remains, and the fork test proved two consecutive cycles. **Economically no viable loop at current state**: binding constraint is live bot competition + gas.
  - Emission to MasterChef: `0.001953 * 0.9 * 12250/25500 = 0.000844385 SFR/block` = **$0.0008937/block** (6.0796 SFR / $6.435 per day gross at $1.0585/SFR).
  - Break-even interval at full-cycle gas $0.0424: **47.5 blocks**. At 41 blocks net ≈ **−$0.006**; at 48 blocks net ≈ **+$0.000**; at 88 blocks (median observed) net ≈ **+$0.035**; at 513 blocks (max gap observed) net ≈ **$0.409**.
  - Observed live bots: 28 sweeps in 3000 blocks / 10.09 h; gaps 41–513 blocks (median 88, mean 107.8; last gaps 68,108,69,72,58,46,59,49,41,48). Combined measured gas consumed **$2.690** of **$2.845** gross → combined net **$0.155** in 10 h across both bots. A new entrant must outbid them at ≤41–50-block cadence; steady-state gas at 41–49 blocks is $6.23–$7.42/day vs $6.435/day gross, i.e., **≈$0/day or negative**. Zero profitable loops at current state (`loops=0`).

## 6. Maximum profit and siblings

- **Current-state optimized result:** MC SFR balance 0; `massUpdatePools` mints 0.0151989 SFR (18 blocks × 0.000844385). Required PCC 10.8568 ($0.0355). Gross SFR sale 0.0000104178 WETH = **$0.0160**; gas $0.0424; PCC roundtrip loss $0.0002 → **net −$0.0266**.
- **Maximum single event under observed live competition:** largest observed gap in 3000 blocks was 513 blocks → 0.43317 SFR sold for $0.4571 gross; gas $0.0424; PCC roundtrip $0.0061 → **net $0.4086** (`max_profit_usd=0.41`).
- **No-competition theoretical ceiling (UNREACHABLE while bots run):** 100,000 blocks × 0.000844385 = 84.4385 SFR sold for 0.05772 WETH = **$88.85**; 60,315.49 PCC needed, buy/sell loss **$1.1847**; gas $0.0424 → net **$87.62** over 13.89 days (dossier's $85.7 used 0.5 WETH and over-sized capital). Lifetime remaining SFR supply 60,000 − 36,374 = 23,626 SFR would take years at current 0.000844/block and cannot be captured against active bots.
- **Siblings / overlaps:**

| Target | Chain | Address / notes | TVL / liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| V2 MasterChef pool 3 (primary) | Ethereum | `0x8E678b…A990` | ~$84.4k LP/PCC in V2 at dossier pin; SFR/WETH pool 19.83 WETH | $0 now (negative); $0.41 max single observed gap; $87.62 theoretical no-bot | Live, actively swept by 2 bots | live_state, competitor_sweeps, fork_test |
| V1 MasterChef pool 3 / SFR_V1 | Ethereum | `0x85FfB4…6873`, `0xe05e…F0b` | 422,249.27 PCC staked; 25,893.44 SFR_V1 held | $0 | No V1/V2 factory pair for SFR_V1 (getPair = 0x0) | v1_factory_and_sfrv1_pairs |
| V2 active pools 0,2,4,6,7 | Ethereum | same V2 MC | LP tokens WETH/USDT, PCC, SFR/WETH, ROSE, WETH/ROSE | Rewards all minted to same MC balance and swept in same call; no separate bug | Included in primary | live_state |
| Moonbeam Sunflower/SolarBeam | Moonbeam 1284 | MasterChef `0x1b9df0…9797`, SUNF `0xE343…493D` | frozen at block 16,796,699 | $0 | Chain halted 2026-08-10; no tx possible; UNVERIFIED fresh RPC (dossier artifact) | dossier §5 / final_state.json |
| Duplicate check | — | `pocs/INDEX.csv` has only EX-294 for SunflowerSwap; no EX-01..223 report mentions SunflowerSwap/SFR/PCC | — | — | No duplicate/overlap | grep of pocs/INDEX.csv and reports |

- **What caps total:** live MasterChef balance cap (`safeSunflowerTransfer` caps at MC SFR balance), 2-bot competition, and SFR/WETH exit depth (19.83 WETH; selling 1,000 SFR yields 0.6625 WETH = $1020, severe slippage).

## 7. Timing, locks and maturity

- **Gate:** emission accrual since each pool's `lastRewardBlock`; permissionlessly updated every block by anyone calling `massUpdatePools()` / `deposit()` / `withdraw()`. Bots reset `lastRewardBlock` to current block every **41–125 blocks** (~8–25 minutes at 12 s/block).
- **Next gate / how to be first:** the next priceable window is the block immediately after a bot sweep; you must beat both bots to the next sweep. The current gap at pin is 18 blocks; any attempt to wait accumulates nothing because bots take the balance at ~41–125 blocks.
- **Locks > 24 h:** none for the exploit itself; V1 pool 3 lock is already satisfied (`SFR.totalSupply()≥halfPeriod`), and principal is recoverable in the same atomic call. The "100k-block wait" in the dossier is not a lock but a race that live bots win.
- **Dated calendar (actual live path):** T0 (any block) → acquire ~11–60k PCC → V1 deposit → `massUpdatePools` → `emergencyWithdraw(3)` → `deposit(3,0)` → V1 withdraw → sell PCC+SFR → ETH repatriated (same tx, seconds). No multi-day maturity path is viable. Maturity days 0 / date empty.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: live bug changes/fixes or pool3 alloc/ownership altered by owner | L | H | Re-read bytecode hash, `poolInfo(3)`, `halfPeriod`, `getBlockRewardNow` in script preflight; abort on change | Owner EOA could set allocPoint 0 / disable pool3 at any time |
| Smart contract: `safeSunflowerTransfer` cap / zero SFR causes revert | H | L | Helper requires `sfrSwept>0`; tx reverts atomically costing only gas | Gas spend ~$0.04 per failed attempt |
| Market: SFR/WETH liquidity/price drop; selling >1 SFR moves price | M | M | Exit size tiny now (0.015 SFR); quote via pair; full-sale in same tx | Larger accumulated SFR has slippage (84 SFR costs ~1.4% vs spot) |
| Execution: gas spike / base fee >$0.09 per sweep | M | H | Use current base fee; guard `SWEEP_ETH` ≤0.01 ETH; abort if net negative | At higher gas, economics worse |
| MEV / front-running by existing bots | **H** | **H** | Private Flashbots Protect/MEV Blocker; but bots already monitor state and zero-tip base-fee sweep every 41–125 blocks | Dominant blocker: new entrant loses races or earns ~$0 |
| Copycat / public mempool disclosure | H | H | Never submit publicly; use private RPC + atomic helper | Two bots already know the path; copycats add competition |
| Bridge / cross-chain | L | L | None needed (Ethereum target/treasury chain); WETH unwrap native | None |
| Regulatory / legal | L | M | Standard Ethereum DeFi interaction; token is old micro-cap; no KYC/allowlist in contracts; consider local law on exploiting public contracts | Legal classification jurisdiction-dependent |
| Counterparty / admin: V2 owner/devaddr; V1 owner can migrate/migrate LP | M | M | Preflight checks code/state; owner is EOA `0xdd5b…`; no pause observed | Owner can stop pool3 rewards or migrate LP, ending stream |
| Token behavior: PCC/SFR standard ERC20; `transfer(0)` works in emergencyWithdraw | L | L | Fork-tested actual PCC/SFR bytecode; zero-transfer succeeds | Unexpected token upgrade none (no proxy) |

- **Worst-case loss:** atomic tx reverts cost only gas ≈ **$0.04** (up to ~$0.10 at gas spike); accidental standalone deployment with no sweep costs deploy gas ~$0.02; max value exposed by `SWEEP_ETH` default 0.00025 ETH = **$0.385**, so worst-case bounded ~**$0.43**; even if old 0.5 WETH setup were used, round-trip loss would be ~$4.23 plus gas (still bounded because helper sells in same tx). No bridge/lock exposure.

## 9. Execution package

- `broadcast/src/SunflowerSweeper.sol` — atomic helper: ETH→PCC swap, V1 deposit, `massUpdatePools`, `emergencyWithdraw(3)`, `deposit(3,0)`, V1 withdraw, PCC+SFR→ETH, min-ETH-back guard, return ETH.
- `broadcast/script/Sweep294.s.sol` — Forge script; checks chain id 1 and live contract/state preflight; `vm.startBroadcast(pk)` reads `PRIVATE_KEY` from env only; logs swept SFR and ETH delta.
- `broadcast/submit.sh` / `run.sh` — default dry-run; `--broadcast` requires `CONFIRM_BROADCAST=YES` and `PRIVATE_RPC_URL`; checks env names and chain id; never echoes keys.
- `broadcast/unsigned_txs.json` — unsigned CREATE bytecode + call calldata (no signatures).
- `broadcast/README.md` — exact commands, env vars, addresses, expected output, abort conditions, explorer links, private mempool route, rollback.
- **Commands:** see README; dry-run `./submit.sh --dry-run`; broadcast `PRIVATE_RPC_URL=REDACTED CONFIRM_BROADCAST=YES ./submit.sh --broadcast`.
- **Simulation evidence:** `evidence/fork_test_eth_26739863.log` (5/5 PASS at fresh pin; includes Aave flashloan and negative controls in `negative_controls.json`).
- **Rollback/exit:** helper is stateless between calls and returns all ETH in the same call; failed race reverts; no residual approvals beyond helper call; do not rerun.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive verified blockers:
1. **Live competition has already captured the stream:** V2 MasterChef SFR balance = **0** at block 26739863; two contracts (`0xf393…527f`, `0xd3cb…e20e`) executed **28 sweeps in 10.09 hours**, taking 2.68828 SFR ($2.845 gross) and paying $2.690 measured gas — combined net **$0.155**. Current gap is 18 blocks, `lastRewardBlock=26739845`.
2. **Negative net now:** gross mintable now 0.015199 SFR = $0.0160; full-cycle gas $0.0424; PCC roundtrip $0.0002 → **net −$0.0266**.
3. **No viable loop/maturity path:** break-even 47.5 blocks; observed bot gaps have compressed to 41–49 blocks; even a theoretical no-competition 100k-block ceiling of $87.62 (13.9 days) requires bots to stop, which is not the live state. Max single observed-gap event = $0.4086, far below $5 and unreachable on demand.
4. **Per the time-accruing-stream rule:** this is a live permissionless repeatable stream, but it is **already being harvested by live bots**, with empirical combined net $0.155/10h and marginal net ≈$0; there is no accessible cumulative net reaching ≥$5 at current state. Hence `no_go`, not `maturity_gated`.

**What would change the verdict:** sustained absence of competing bots for ≥~5,600 blocks (~18.7 h) allowing a single sweep of ≥~5.04 SFR after gas, or a mechanism that captures ≥100% of emission with lower gas (impossible on Ethereum at current base fee) — otherwise NO-GO.

**Residual caveats for parent:** bot behavior can change block-to-block; re-pin before any hypothetical execution. Moonbeam chain halt was taken from dossier artifacts and not re-probed over RPC in this pass (UNVERIFIED, immaterial to Ethereum verdict). Source was reconstructed from dossier recon + fork behavior rather than fresh Etherscan V2 verification (bytecode hashes match dossier exactly).

## 11. Evidence index

- `evidence/live_state_eth_26739863.json` — full pinned state, raw call results/calldata, block metadata, all pool/pair/reserve/router quotes, computed mintable now.
- `evidence/block_header_eth_26739863.json` — raw `eth_getBlockByNumber` response at pin.
- `evidence/extra_reads_eth_26739863.json` — Aave V3 WETH liquidity 405,054.6 WETH / premium 5 bps, Balancer Vault 1,215.46 WETH, Uni V2 pair balances, factory pairs, Chainlink/WETH-USDT price.
- `evidence/v1_factory_and_sfrv1_pairs_eth_26739863.json` — V1 factory pairs, SFR_V1 getPair = 0x0 on both factories.
- `evidence/competitor_sweeps_eth_26736935_26739935.json` — 28 live bot sweeps, recipients, gas/fees, gaps.
- `evidence/calculations.json` — exact arithmetic for now, intervals, max gap, no-competition ceiling, competition P&L.
- `evidence/fork_test_eth_26739863.log` — forge test output (5/5 PASS: pin state, current sweep, interval loop, lean gas, Aave flashloan).
- `evidence/SunflowerMainV2_deployed.sol`, `evidence/SunflowerMainV1_deployed.sol` — deployed source used to re-derive bug path.
- `evidence/source_verification.json` — code hashes/sizes and vulnerable code path mapping.
- `evidence/negative_controls.json` — normal V2 staker control, SFR_V1 no exit, Moonbeam frozen, flashloan economics, bot capture.
- `broadcast/` — guarded scripts, unsigned tx JSON, README.
- **UNVERIFIED:** Moonbeam RPC frozen state (dossier artifact only, immaterial); exact future bot behavior (state changes every block). No unverified dependency for the Ethereum NO-GO numbers.
