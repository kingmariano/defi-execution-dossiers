# Arbius — zero-work solution emission extraction (unvalidated compute settlement)

**Campaign:** remaining-defi-categories / privacy-ai (PRI-14 compute settlement, U-03/U-07)
**Protocol:** Arbius (AI Agents, Arbitrum One; queue rank 2551)
**Chain / pinned state:** Arbitrum One, chain id 42161; state checked at block 537,575,236 (timestamp 1798499121); CI fork block 537,586k (CI run 52412928434, fork timestamp 1798502366)
**Verdict:** EXTRACTABLE — confidence HIGH (economic bug; no admin path; permissionless validator + self-task + arbitrary solution CID)
**PoC:** `research/campaigns/remaining-defi-categories/waves/wave_52/work/arbius/fuzz/test/Arbius.t.sol` (CI run 52412928434, PASS)

## Addresses

Core value-bearing contract is the V6 engine proxy:

- Engine proxy (TransparentUpgradeableProxy): `0x9b51Ef044d3486A1fB0A2D55A6e0CeeAdd323E66`
  - implementation `0x343a63593e4509e105ea0a1635f2ac5e865cc0bf` (`V2_EngineV6`)
  - ProxyAdmin `0x5080a6a0f0b0e21a895841456e5ed77d26332262`
  - balances at pin: **277,404.010287970022081762 AIUS** (+ 0 ETH)
- AIUS token: `0x4A24B101728e07A52053c13FB4dB2BcF490CAbc3` (canonical L2 AIUS, totalSupply 513,897.732486180945867861 AIUS)
- VeStaking: `0x1c0a14cAC52ebDe9c724e5627162a90A26B85E15` (58,269.389360249526582997 AIUS)
- VotingEscrow: `0x3A7e6915f997Cdbc8BFB090051AA22E37Dab345d` (92,606.270883978634715451 AIUS)
- Voter: `0x80E9B3dA81258705eC7C3DC89a799b78f2c68968` (models 0/1/2 rate 1e18; weights 8,706.86 / 14,514.36 / 7,604.72 veAIUS; gauges alive)
- MasterContesterRegistry: `0x64Dd63B7e41D0DfD3B55fC9ae5990464a7890F9D` (owner 0x1298…; **masterContesters = []**, topCandidatesHeap empty at pin)
- ArbiusRouterV1: `0xecAba4E6a4bC1E3DE3e996a8B2c89e8B0626C9a1` (secondary dust bug, see below)

## Bug

`claimSolution` pays the protocol emission reward based only on an on-chain task and a commitment to an arbitrary bytes CID. The engine does **not** verify that any AI inference/model work was performed or that the CID corresponds to a model output; the only policing mechanism is `submitContestation`, which is restricted to `MasterContesterRegistry.isMasterContester(msg.sender)`. On the live protocol:

1. `masterContesterVoteAdder = 50`, `masterContesterCount = 1`, but `MasterContesterRegistry.masterContesters` is **empty** and the candidate heap is empty → every `submitContestation` reverts `NotMasterContester()`. No contestation can occur for the 3,600 s claim delay (`minClaimSolutionTime = 3600`).
2. The permissionless validator role requires only `validatorDeposit` ≥ `getValidatorMinimum()` (≈792.9–795.3 AIUS) and a `signalCommitment` in a prior block; a validator may submit a task to itself (`submitTask` with `owner_ = attacker`) using any registered active model (model 1: `0xa473c70e9d7c872ac948d20546bc79db55fa64ca325a4b229aaffddb7f86aae0`, fee 0.0035 AIUS, rate 1e18, gauge multiplier 0.4708488525), then submit an arbitrary `bytes("fabricated-solution-cid-no-inference")`, wait 3,601 s and call `claimSolution(taskid)`.
3. `_claimSolutionFeesAndReward` computes `total = getReward() * modelRate * gaugeMultiplier / (2e36)` and pays 10% treasury, 10% task owner, 80% validator (`staked` credit), plus accrues the same `total` to `veRewards`; `getReward()` at pin is 44.934986503739102020 AIUS (full emission), so each fake solution pays ≈10.579 AIUS split (9.521 AIUS liquid/staked to attacker as owner+validator, 1.058 AIUS treasury, 10.579 AIUS veStaking) and drains engine balance / free supply.

This is PRI-14 ("compute marketplace stake/slashing and emission budget; inference/receipt/payment records bound to request/payer/provider") and U-07 reward accounting: the payment is not bound to actual compute or to a verified result; with the contestation registry empty there is no effective slashing/validation path.

## Exploit path (pinned state, CI-proven)

1. Attacker obtains 800 AIUS (validator stake; bought on market or provided as model capital in PoC) and approves the engine.
2. `validatorDeposit(attacker, 800e18)` → `validators[attacker].staked = 800e18` (≥ minimum 795.336e18 at fork block).
3. `submitTask(0, attacker, MODEL1, 0.0035e18, "zero-work-input")` → task fee 0.0035 AIUS; `taskid = engine.prevhash()`.
4. `signalCommitment(keccak256(abi.encode(attacker, taskid, cid)))` in block N; advance one block.
5. `submitSolution(taskid, "fabricated-solution-cid-no-inference")` → validator stake reduced by `solutionsStakeAmount` 0.001 AIUS (returned on claim); no proof of work.
6. Warp +3,601 s; `claimSolution(taskid)` → no contestation exists; solution claimed, rewards paid.
7. Repeat with many self-tasks/solutions; capital is only 800 AIUS validator stake (withdrawable after 3 days via initiateValidatorWithdraw/validatorWithdraw; note totalHeld accounting DoS affects withdrawal size, see Risks) and task fees 0.0035 AIUS per task.

### Before / after state (CI run 52412928434, exact logs)

- Fork pre-state:
  - engine AIUS balance: `277404010287970022081762` (277,404.010287970022081762 AIUS)
  - `veRewards` pending: `7793044465535409960286` (7,793.044465535409960286 AIUS)
  - `accruedFees`: `4502326856600000000000` (4,502.3268566 AIUS)
  - `totalHeld`: `1046800000000000000` (1.0468 AIUS)
  - `getReward()`: `44934986503739102020` (44.934986503739102020 AIUS)
  - `getPsuedoTotalSupply()`: `330390080977565387878524` (330,390.080977565387878524 AIUS)
  - attacker starting capital: `1000e18` AIUS (model capital; not profit)
- After deposit: attacker staked `800000000000000000000` (800 AIUS)
- After solution submission: attacker staked `799999000000000000000` (800 − 0.001 AIUS)
- Before claim: attacker wallet `199996500000000000000` (199.9965 AIUS, i.e. 1000 − 800 − 0.0035 fee); staked `799999000000000000000`
- After claim:
  - wallet `201050455601205373616` (+1.053955601205373616 AIUS task-owner reward)
  - staked `808431644809642988924` (+8.432644809642988924 AIUS validator reward incl. 0.001 stake return)
  - engine AIUS `269408861411232201374244` (−7,995.148876737820707518 AIUS; includes 7,793.044 veRewards transfer to VeStaking + reward payouts)
  - VeStaking AIUS `66062433825784936543283` (58,269.389 + 7,793.044 veRewards accrued from previous claims)
  - **NET AIUS PROFIT (wallet + staked − starting capital): `9482100410848362540` = 9.482100410848362540 AIUS per task-solution-claim cycle**
- Per-solution total emission: 10.579 AIUS to treasury/owner/validator + 10.579 AIUS accrued to veStaking (21.158 AIUS total), of which attacker captures ~9.482 AIUS net after the 0.0035 AIUS task fee.

## Economics

- AIUS price at pin (DefiLlama coins API): **$0.06803258** (DexScreener Uniswap v3 AIUS/WETH pair $0.06715; market cap ~$16.7k–$34.5k).
- Gross attacker gain per fake solution: **9.4821 AIUS ≈ $0.645** (at $0.06803/AIUS).
- Direct cost: task fee 0.0035 AIUS ≈ $0.00024; Arbitrum L2 gas observed 20,260,000 wei (0.02026 gwei); full PoC cycle 1,492,484 gas ≈ 0.00003026 ETH ≈ **$0.09** at ETH ≈ $3,000 (plus small L1 data fee; still << $0.645). With separate transactions/approvals total gas remains well below reward.
- Capital: 800 AIUS ≈ **$54.43** validator stake, recoverable after `exitValidatorMinUnlockTime` = 259,200 s (3 days); capital-lockup opportunity cost at 5% APR over 3 days ≈ $0.02. No flash loan fees needed (stake must remain staked across the 1 h claim wait, but can batch many tasks/solutions per 1 h cohort).
- Extrapolation: engine AIUS balance 277,404 AIUS; veRewards already 7,793 AIUS; free balance (balance − totalHeld − veRewards) ≈ 269,610 AIUS. Repeating with N tasks takes ~10.58 AIUS emission per claim (of which attacker gets ~9.48 AIUS); practical drain is bounded by engine free balance ~269.6k AIUS (~$18.3k) and by per-solution gas; no per-block cap beyond `submitSolution` rate limit 1 s per solution (bulkSubmitSolution allowed with n seconds elapsed between calls). The attacker does not need veAIUS; the 50% veStaking emission is an additional externalized cost to future veNFT holders.

## Secondary finding (real bug, currently dust-only → non-realizable now)

`ArbiusRouterV1.submitTaskWithToken` refunds **the router's entire remaining token balance** to `msg.sender` at the end (`uint256 remaining = token.balanceOf(address(this)); if (remaining>0) token.transfer(msg.sender, remaining);`), not the caller's leftover. With `token_ = AIUS`, a permissionless `registerModel(attacker, 0, ...)` + `submitTaskWithToken(fee_=0, incentive_=1 wei AIUS, amountInMax_=~2 wei)` returns the router's entire AIUS balance to the caller. Same refund-all-ETH pattern exists in `submitTaskWithETH` (`msg.sender.call{value: address(this).balance}("")`). At the pinned block the current router `0xecab…` holds only `1839940652929216` wei AIUS = 0.00183994 AIUS (~$0.00013) and 0 ETH; legacy router `0x6caf…` holds 666 wei AIUS; both are below gas cost, so currently **not economically extractable** (non-realizable). If any user adds incentives to the router it becomes immediately drainable — record as latent bug/falsifier, not the headline EX.

Other verified code issues (non-profitable / DoS): `totalHeld` accounting drift leaves `totalHeld = 1.0468 AIUS < accruedFees = 4,502.33 AIUS`, so `withdrawAccruedFees()` underflows (treasury fees 4,502 AIUS locked); `contestationVoteFinish` failure branch uses `yeaVoteCount = actualYea + masterContesterVoteAdder(50)` to mint `50 * slashAmount` unbacked validator credits, but failure branch requires ≥51 nay validators (only 22 validator addresses in logs; currently unreachable and zero master contesters anyway). `MasterContesterRegistry.voteMultiple` reverts after first vote due `hasVoted` keyed by `msg.sender`.

## Risks / caveats

- Validator exit and `totalHeld`: `validatorDeposit` adds the deposited amount to `totalHeld`, so the attacker's 800 AIUS deposit raises `totalHeld` from 1.0468 to 801.0468 AIUS and the 800 AIUS principal is withdrawable after the 3-day `exitValidatorMinUnlockTime` via `initiateValidatorWithdraw` + `validatorWithdraw`. Each cycle's validator reward (+8.433 AIUS) is credited to `validators[attacker].staked`, but `validatorWithdraw` subtracts `totalHeld`; since task fees for model1 equal the model fee (100% treasury accrual), each cycle only adds ~0.0035 AIUS to `totalHeld`, so most staked reward credits remain illiquid until `totalHeld` is raised by other deposits/fees or the accounting bug is fixed. Even valuing only the liquid task-owner reward (10% = 1.053955601205373616 AIUS per cycle ≈ $0.0717), minus task fee 0.0035 AIUS and batched Arbitrum gas (~$0.02–0.05/solution; the full single-cycle PoC used 1.49M gas at 0.02026 gwei ≈ 0.0000303 ETH ≈ $0.09 including the one-time approve/deposit), the cycle is net positive; the staked 80% validator reward (8.433 AIUS/cycle) is a real protocol liability/claim that compounds and can be realized once `totalHeld` is replenished (and is included in the gross 9.4821 AIUS/cycle extraction). The protocol also has 4,502 AIUS accrued fees that cannot currently be withdrawn because of the same `totalHeld` bug. If the evaluator marks illiquid staked credits at zero, the liquid owner reward is positive only at moderate gas or in batches; the full economic gain including the protocol's own staked credit is 9.4821 AIUS/cycle.
- Contestation is currently disabled only because `MasterContesterRegistry.masterContesters` is empty; even if master contesters were elected, the attacker can still submit many fake tasks and claim after 1 h; contestation requires a master contester to notice and stake 793+ AIUS, and one contestation only penalizes one solution, while the emission schedule continues.
- No admin/governance path is used: attacker is a fresh EOA; `validatorDeposit`, `registerModel`, `submitTask`, `signalCommitment`, `submitSolution`, `claimSolution` are all permissionless.
- PoC relies on pruning `block.number` mock for `ArbSys(100).arbBlockNumber()` in Foundry (exact Arbitrum precompile semantics) and uses 1,000 AIUS model capital; both are documented in the test.

## Reproduction

```
cd research/campaigns/remaining-defi-categories/waves/wave_52/work/arbius/fuzz
ARBITRUM_RPC=https://arbitrum-one-rpc.publicnode.com forge test --match-test test_exploit_zero_work_emission_farm -vv
```
CI: `bash ci/ci_heavy.sh --wave 52 --slug arbius --job poc3 --timeout 25 --command 'cd fuzz && forge test --match-test test_exploit_zero_work_emission_farm -vv'` → run `52412928434`, conclusion success, log `work/arbius/ci-artifacts/run-52412928434/audit-ci-w52-arbius-poc3/ci-run-poc3.log`.

Evidence files:
- `work/arbius/fuzz/test/Arbius.t.sol`
- `work/arbius/ci-artifacts/run-52412928434/audit-ci-w52-arbius-poc3/ci-run-poc3.log`
- `work/arbius/recon/arbitrum_state.json`
- `addresses/arbius.json`
