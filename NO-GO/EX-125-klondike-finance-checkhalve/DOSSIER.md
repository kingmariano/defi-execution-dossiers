# Klondike Finance — `checkhalve` backdated reward accrual in WBTC-KBTC LP KlonPool (`0xDE8f…48148`)

- Campaign target: `klondike-finance` (queue rank 1004, wave 21, agent 2)
- Track / category: `basis-options` / `Synthetics` (Ethereum)
- Chain: Ethereum mainnet, pinned block **26,694,212** (timestamp **1798042499**), base fee ~0.478 gwei, ETH ~$1,501
- Verdict: **EXTRACTABLE** — confidence **LOW** (the accounting bug is proven on deployed bytecode; the positive net is small and capital-gated to holders of the WBTC/KBTC LP token or both underlying assets)
- Dossier path: `extractables/klondike-finance-checkhalve.md` (no EX number assigned; parent assigns)
- PoC: `research/campaigns/remaining-defi-categories/waves/wave_21/work/klondike-finance/fuzz/test/Checkhalve.t.sol`
- Supporting harness: `.../work/klondike-finance/fuzz/test/KlondikeOther.t.sol`
- Address map + full lineage: `research/campaigns/remaining-defi-categories/addresses/klondike-finance.json`

## 1. Protocol, addresses and authority

Klondike Finance is a 2021 algorithmic-synthetics protocol. The DefiLlama adapter (`projects/klondike/index.js`), the archived `klondike-finance/klondike-protocol-v2` repository, Etherscan V2 verified sources and a full CREATE scan of deployer EOA `0x4bFC3b8C82909ad224d1e2c0305fA5bFAb1E7F1c` (nonce 2,072, 38 contracts) establish the live set on Ethereum. Core addresses relevant to this finding (all verified on Etherscan):

| Role | Address | Code size / keccak-256 |
|---|---|---|
| **WBTC-KBTC LP KlonPool** (vulnerable) | **`0xDE8fBa1447f7c29F31Bd4aa0b9b1b51Eb6348148`** | 8,272 B / `0x1bd1094db6…` (full hash in `addresses/klondike-finance.json`) |
| Staking/LP token (`lpt`) | `0x1F3D61248EC81542889535595903078109707941` (UniswapV2 WBTC/KBTC pair) | 10,253 B UniswapV2Pair |
| Reward token (`klon`) | `0xB97D5cF2864FB0D08b34a484FF48d5492B2324A0` (KLON, 18 decimals) | 6,193 B |
| KLON/WBTC exit pair | `0x734e48A1FfEA1cdF4F5172210C322f3990d6D760` | UniswapV2Pair |
| Uniswap V2 Router | `0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D` | shared external |
| Owner / operator of pool | `0x2C5bA02bB750a24af83105beD28734e0e22933DF` / `0x901f9da0bc4b6327a18322717d0f29a34dffecc0` (2-of-5 MultiSig) | Timelock / MultiSig |

Authority: the pool is `Owned` by the Timelock and `Operator` is the 2-of-5 MultiSig; the finding uses only the permissionless `stake(uint256)` and `getReward()` functions. The address set is complete; all other 37 deployer-created contracts are catalogued in `addresses/klondike-finance.json`, and no other chain is claimed or found. The DefiLlama adapter's `0x451D00AF…fa7d` entry is an EOA with no code and zero balance (not a deployment).

## 2. Bug — `checkhalve` changes reward rate without resetting `lastUpdateTime`

`WBTCKBTCLPTokenKlonPool` (`contracts/distribution/WBTCKBTCLPTokenKlonPool.sol`, verified bytecode at `0xDE8f…`) combines the Synthetix reward accumulator with a decay modifier:

```solidity
modifier updateReward(address account) {
    rewardPerTokenStored = rewardPerToken();
    lastUpdateTime = lastTimeRewardApplicable();      // min(now, periodFinish)
    if (account != address(0)) {
        rewards[account] = earned(account);
        userRewardPerTokenPaid[account] = rewardPerTokenStored;
    }
    _;
}

modifier checkhalve() {
    if (block.timestamp >= periodFinish) {
        initreward = initreward.mul(decayRate).div(100);
        rewardRate = initreward.div(DURATION);
        periodFinish = block.timestamp.add(DURATION);   // new 30-day period
        emit RewardAdded(initreward);
    }
    _;
}

function stake(uint256 amount) public override updateReward(msg.sender) checkhalve checkStart {
    require(amount > 0, "Cannot stake 0");
    super.stake(amount);
    emit Staked(msg.sender, amount);
}
```

Modifier order is `updateReward` → `checkhalve` → body. On the first interaction after a period expires with no interaction since its last update:

1. `updateReward(msg.sender)` sets `lastUpdateTime = lastTimeRewardApplicable() = old periodFinish` and records the old-period accrual in `rewardPerTokenStored`.
2. `checkhalve()` then sets a **new** `rewardRate` and `periodFinish = now + 30 days`, but does **not** advance/reset `lastUpdateTime` to `block.timestamp`.
3. `stake()` increases `totalSupply`/`balanceOf[msg.sender]` by the attacker's chosen amount.
4. `getReward()` (still same block) calls `updateReward`; `rewardPerToken()` now computes `(now - oldPeriodFinish) * newRewardRate / totalSupply` and pays the attacker `A/(S+A)` of that entire backdated interval.

This is a coupled-state desynchronization: `periodFinish` and `rewardRate` moved forward, `lastUpdateTime` stayed at the stale old `periodFinish`, so the new rate is retroactively applied from the old period end to `block.timestamp`.

### Pinned state (block 26,694,212, timestamp 1798042499)

- `periodFinish = 1,795,546,787` (2026-11-24); `lastUpdateTime = 1,792,954,823` (2026-10-25); **no interaction after expiry** (lastUpdateTime < periodFinish, periodFinish < now by 2,495,712 s = 28.89 days).
- `totalSupply() = 1,694,537,145,261` LP units (the pool holds exactly this amount of `0x1F3D…` LP tokens).
- `initreward() = 1,669,510,477,316,255,315,195` KLON; `decayRate() = 75`; `DURATION = 2,592,000` s (30 days).
- `rewardRate() = 644,101,264,396,703` before trigger; after `checkhalve()` in the PoC: **`483,075,948,297,527`** KLON/s.
- Backdated accrual = 2,495,712 s × 483,075,948,297,527 = **1,205.618441 KLON**.
- KLON balance of pool: **15,007.988018 KLON** (raw `15007988017631837903374`), enough to pay the 602.81 KLON earned at `A = S`.
- LP pair 0x1F3D reserves: WBTC `61,782,494` sats, KBTC `5,592,387,483,747,198,809` raw; LP total supply `17,185,343,659,826`.
- KLON/WBTC exit pair 0x734E reserves: WBTC `79,227` sats, KLON `12,416,455,333,883,252,767,411` raw.

## 3. Exploit path (permissionless external actor)

Capital prerequisite: attacker must hold LP tokens of `0x1F3D` (or WBTC + KBTC to mint them). The attack is timing-gated to be the first staker after the expired period, but no privileged role, signature, or allowlist is involved.

1. Attacker holds `A = 1,694,537,145,261` LP units of `0x1F3D` (equal to existing pool `S`). At the pin this is 9.86% of the pair reserves: **0.06092 WBTC + 0.55143 KBTC** (about **$5,684** at the pin; see §4). Alternatively, an existing LP holder already holds this token — 46 LP holders appear on-chain, one holding 2,513,072,152,739 units.
2. `approve(pool, type(uint256).max)`.
3. First interaction after expiry: call `stake(A)`. This triggers `checkhalve()` and adds A to totalSupply (`S+A = 3,389,074,290,522`).
4. In the same block call `getReward()`. Because `lastUpdateTime` is still the old `periodFinish`, `earned(attacker)` is `A/(S+A) × 1,205.618441 = 602.809220538758852111 KLON`.
5. `withdraw(A)` returns the LP principal.
6. Sell 602.809220 KLON into the only KLON/WBTC pair via Uniswap V2 Router path `[KLON, WBTC]`. With reserves (79,227 sats WBTC / 12,416.455 KLON) and 0.3% fee, the output is **3,657 sats WBTC = 0.00003657 WBTC**.

The trigger is live at the pinned block because `lastUpdateTime` is 2026-10-25 (before the 2026-11-24 period end) and no user has interacted with the pool since; any first call to `stake/withdraw/getReward` triggers the decay reset. If a third party interacts first, the backdated accrual is credited to pre-existing stakers instead; the attacker must be the first staker (can monitor `lastUpdateTime`/`periodFinish` on-chain).

## 4. Economics and gating

Executed against deployed bytecode at the pinned block in `Checkhalve.t.sol` (`test_checkhalve_exploit`):

| Quantity at pin | Value |
|---|---:|
| Existing pool stake `S` | 1,694,537,145,261 LP |
| Attacker stake `A` (to capture 50%) | 1,694,537,145,261 LP |
| LP value of `A` at pair reserves (WBTC $46,659.94 / KBTC $5,153.50 from Llama at the pin) | 0.06091978 WBTC ($2,842.51) + 0.55142967 KBTC ($2,841.79) = **$5,684.31** |
| Backdated accrual pool | 1,205.618441 KLON |
| Attacker KLON earned (`A/(S+A)`) | **602.809220538758852111 KLON** |
| Realized WBTC from selling into the 0x734E pair | **3,657 sats = 0.00003657 WBTC = $1.706** at $46,659.94 |
| Gas measured in PoC for `stake+getReward+withdraw` | **376,784 gas**; full attack including approvals and KLON swap ≈ 580,000–700,000 gas |
| Gas cost at 0.477674 gwei × ETH $1,501 | **$0.27 for the measured calls; $0.42–$0.50 all-in** |
| **Net after gas (LP holder / holder of WBTC+KBTC)** | **≈ +$1.20 to +$1.43** (A=S); at larger A the gross approaches the 1,205.6 KLON / ~$3.0 sale value, max net ≈ +$2.5 |

Honest capital/timing gates:
- **LP acquisition gate:** if the attacker must buy 0.551 KBTC from the only KBTC market (0x1F3D, 5.59 KBTC reserve), buying 9.86% of the KBTC reserve and later selling it back loses roughly 2× the ~10% price impact plus 0.3% fees (on the order of **hundreds of USD**), far exceeding the ~$1.7 reward. There is no other KBTC lender/market for a flash loan. The attack is therefore net-positive only for an actor **already holding the LP tokens or both WBTC and KBTC** (which existing 0x1F3D LPs do). An existing LP holder can simply stake their LP; no acquisition cost and no flash fee is required. If the attacker already holds both underlying assets, minting/burning LP has no swap cost and adds ~200k gas (~$0.14).
- **Timing gate:** must be the first interaction after `periodFinish` (currently true; at the pin no post-expiry interaction occurred). If another user calls first, the window closes; the attacker can watch chain state and front-run.
- **Liquidity gate:** the KLON/WBTC pair is the only exit and has just $37 of WBTC on the other side; realization is capped at that shallow liquidity (3,657 sats for 602.8 KLON). Larger stakes/higher KLON amounts push price impact up.

**Economics verdict:** positive net (~$1.2 at current state for an existing LP holder) after gas and slippage; tiny absolute gain and capital-gated. Confidence is therefore **LOW**, and it is not a scalable or high-value extraction. The gross is still above zero, so under the campaign rule it is reported as EXTRACTABLE rather than as a negative. The larger root cause is the stale `lastUpdateTime` reset; waiting longer before the first post-expiry interaction (the decay period) grows the stale accrual linearly until the pool's 15,007.99 KLON is exhausted, but realization remains bounded by the thin KLON/WBTC exit pair (~$37 WBTC side, max ~0.00079 WBTC if sold all at once).

## 5. Other Klondike state checked (no additional live extraction found)

- **StabFund `0x5828…`**: zero token/ETH balance; all swap/trader paths gated to `allowedTraders = [0x1be8…]`; owner Timelock, operator MultiSig.
- **Old KBTC pools `0x4110…` (RenBTC), `0xb331…` (bDIGG), `0xa705…` (WBTC)**: period finished in 2021 and `lastUpdateTime == periodFinish`; fresh staker `earned()==0`, `getReward` pays 0, principal returned exactly. Their unclaimed KBTC/SHEN reward balances are owed to historical stakers and have no permissionless claim path.
- **New RewardsPool `0xe301`** (KXUSD-DAI LP / KLONX): period finished 2021, fresh stake/getReward/withdraw round-trip returns exact LP, zero KLONX/DAI gain; 84.77 DAI direct balance is `recoverERC20` owner-only.
- **LiquidBoardroom `0xacbd`** (KlonX staking): fresh stake/claim/withdraw returns exactly 1 KLONX; its only reward balances are KXUSD 1 wei and no KBTC. The reward-snapshot `stake(to,…)` missing `updateAccruals(to)` bug exists in code but current reward-token balance is dust (1 wei KXUSD) → non-realizable.
- **Old Boardroom `0x869`**: fresh staker gets zero KBTC; 0.136 KBTC residual is old-staker/owner-bound.
- **BondManager `0xbd75`**: `buyBonds` with KBTC mints 6,628,868 KBOND for 1,000,000 KBTC units at oracle price; `sellBonds` returns 0 because BondManager holds 0 KBTC synthetic. Loss to caller; no extraction. `KB-USD` totalSupply 0.
- **EmissionManager `0xcc126`** (public `makePositiveRebase`): at the pin `positiveRebaseAmount(KBTC)=0`, `positiveRebaseAmount(KXUSD)=0`; permissionless call succeeds but does not mint any token (supply unchanged); oracle TWAP averages after update remain below the 105% threshold (KBTC ~0.151 WBTC; KXUSD ~0.000407 DAI).
- **SwapPool `0xabd6`**: time-bounded 2021 window expired; no KLON→KLONX mint.
- **Multisig / Timelock**: required 2-of-5; owner/admin paths gated; no unconfirmed execution.
- **0x153705…** unverified oracle-like 9,144-byte contract: zero ETH/token balances; no value path.
- **Stale-but-locked values**: old Boardroom/old pools hold 39+ KBTC and ~195k KLON reward balances, but distribution logic gives fresh stakers zero retroactive reward and owner/operator withdrawals are gated to Timelock/MultiSig (or dead operator address(1) in `0xc350`).

## 6. PoC files and reproduction

Foundry 1.10.1, solc 0.8.24, read-only mainnet fork (no broadcasts/private keys). Run from `research/campaigns/remaining-defi-categories/waves/wave_21/work/klondike-finance/fuzz`:

```bash
forge test --fork-url https://eth-mainnet.public.blastapi.io --fork-block-number 26694212 \
  --match-contract Checkhalve -vv
forge test --fork-url https://eth-mainnet.public.blastapi.io --fork-block-number 26694212 \
  --match-contract KlondikeOther --fuzz-runs 1000 -vv
```

- `test/Checkhalve.t.sol::test_checkhalve_exploit` — **PASS**; logs: `pool_totalSupply_S=1694537145261`, `periodFinish=1795546787`, `lastUpdateTime=1792954823`, `now=1798042499`, `rewardRateBefore=644101264396703`, `rewardRateAfterStake=483075948297527`, `earnedAfterStake=602809220538758852111`, `klonGain=602809220538758852111`, `gas_stake_getReward_withdraw=376784`, `wbtcOut_sats=3657`.
- `test/KlondikeOther.t.sol` — **7/7 tests pass**: `test_authority_and_balances`, `test_old_pools_no_retroactive_reward`, `testFuzz_new_reward_pool_roundtrip`, `test_boardroom_stake_claim_withdraw_no_gain`, `test_old_boardroom_no_retro_reward`, `testFuzz_bond_manager_no_profit`, `test_emission_public_call_no_mint`.
- Harness code is in `.../work/klondike-finance/fuzz/`; result JSON is `waves/wave_21/results/klondike-finance.json`.

## 7. Risks / limits

- Profit is tiny (~$1.2 net at current state) and requires pre-existing LP/KBTC exposure; a generic actor who must acquire KBTC through the thin 0x1F3D pool loses far more to slippage. This is why confidence is LOW and the parent may choose to treat it as a low-severity/dust extractable.
- If the pool is interacted with before the attacker, `checkhalve` consumes the stale window and the opportunity is gone until the next expired period (and backdated accrual resets to a shorter interval).
- The KLON/WBTC exit pair is extremely shallow (~$37 WBTC side), so only a few hundred dollars of theoretical KLON rewards can be realized before price impact dominates.
