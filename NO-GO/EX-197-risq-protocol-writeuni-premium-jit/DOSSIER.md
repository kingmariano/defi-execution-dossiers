# Risq Protocol — writeUNI pool locked-premium JIT dilution (EXTRACTABLE)

- **Campaign:** remaining-defi-categories, wave 27, agent 8
- **Target:** Risq Protocol (`risq-protocol`, queue rank 1315, DefiLlama category Prediction Market, primary track `prediction-launchpad`; protocol is an on-chain options AMM originally deployed on BSC/Polygon/Avalanche)
- **Chain:** BSC (chainId 56), pinned block **141133073** (timestamp 1798077672)
- **Verdict:** **EXTRACTABLE — confidence HIGH** (deterministic fork PoC + 1,000-run fuzz on deployed bytecode)
- **Net USD at x=1 UNI:** gross $0.32785 − gas $0.02064 = **+$0.30721** (max ~+$0.628 at x≈98.07 UNI; max theoretical premium 0.148590471161417012 UNI = $0.65569 before gas)
- **Gate:** attacker must provide UNI before the expired option is unlocked and then wait the pool's 14-day `lockupPeriod` (capital lockup); the option has been expired and Active since 2021-10-30, so the path is executable now.

## Addresses / deployments (verified at BSC block 141133073)

| Role | Address |
|---|---|
| Risq UNI Pool (`writeUNI`, ERC20 LP token) | `0x0a985cb13e44184405990c6eD0C717AaEcEd4666` |
| RisqUNIOptions (owner of pool; factory of pool) | `0x602849036425F037eFE22C329b766A4af05c322e` |
| Underlying token (`UNI`, Binance-Peg, 18 decimals) | `0xBf5140A22578168FD562DCcF235E5D43A02ce9B1` |
| Active expired option holder | `0x2f3152b2DFd50EEB76A2e846FFcc30E01ba3F3A1` |
| Deployer EOA (all Risq live creations) | `0xcfcb107e2c9c8b9715e78cf154906ae42b750b35` |

Pool storage layout at pin: `totalSupply` = `1000000000000000000000` (1000e18 writeUNI shares), UNI balance = `1148590471161417012` (1.148590471161417012 UNI), `lockedAmount` = `1000000000000000000` (1 UNI), `lockedPremium` = `148590471161417012` (0.148590471161417012 UNI), `totalBalance()` = `1000000000000000000` (1 UNI), `availableBalance()` = `0`, `lockupPeriod()` = `1209600` seconds (14 days).

Option `options(0)` at `0x602849036425F037eFE22C329b766A4af05c322e`: state = `1` (Active), holder = `0x2f3152b2DFd50EEB76A2e846FFcc30E01ba3F3A1`, strike = `2648000000`, amount = `1000000000000000000`, lockedAmount = `1000000000000000000`, premium = `148590471161417012`, expiration = `1635607660` (2021-10-30; already expired), optionType = `1` (Put).

## Bug (class U-05 share/LP NAV conservation, U-07 fee/premium accounting; cross-track BASIS/options LP-share analogue BAS-06/BAS-02)

`RisqUNIPool` (same code family as `RisqWBTCPool` in `risqprotocol/risq-options`) computes LP net asset value as:

```solidity
function totalBalance() public override view returns (uint256 balance) {
    return token.balanceOf(address(this)).sub(lockedPremium);
}
```

While an option is live (or expired-but-not-unlocked), the premium paid by the option buyer is excluded from `totalBalance()` via `lockedPremium`. `provide()` mints new writeUNI shares using the pre-deposit `totalBalance()`:

```solidity
if (supply > 0 && balance > 0)
    mint = amount.mul(supply).div(balance);
```

and `lock()` records the premium in `lockedPremium`. When the option expires, anyone can call `option.unlock(optionId)`; `unlock()` calls `pool.unlock(optionId)`, which only zeroes `lockedAmount`/`lockedPremium`. The next read of `totalBalance()` suddenly includes the entire premium (accounting profit to LPs), without any checkpoint/accrual mechanism restricting that profit to LPs who owned shares before the option's premium was earned. A new LP who calls `provide()` while the premium is still locked buys shares at the pre-unlock NAV (premium excluded) and then captures a pro-rata share of the existing LPs' locked premium after `unlock()`. The 14-day `lockupPeriod` only delays withdrawal; it does not prevent share dilution because the premium remains locked and share price is still stale for the 14 days after `provide`. If `unlock()` is called before the attacker's `provide()`, the share price is already updated and the profit is zero. The option here has been expired since 2021-10-30 but is still `Active`, so `unlock(0)` is permissionless now; the stale NAV has persisted for years.

## Path (all calls unprivileged)

1. Attacker obtains/holds `X` UNI (x=1 UNI in deterministic PoC; x can be 0.01–100 UNI). Attacker calls `UNI.approve(pool, X)`.
2. Attacker calls `pool.provide(X, 1)` at block 141133073. `lastProvideTimestamp[attacker] = block.timestamp`; `mint = X * 1000e18 / 1e18` (for X=1 UNI → 1000e18 writeUNI shares, supply becomes 2000e18; attacker owns 50%). Pool balance becomes `1.148590471161417012 + X` UNI; `lockedPremium` still `148590471161417012`; `totalBalance()` = `1 + X` UNI.
3. Attacker (or anyone) calls `option.unlock(0)` (option expired since 2021). `lockedAmount` and `lockedPremium` become 0; `totalBalance()` becomes `2.148590471161417012 UNI` for X=1, so the 0.148590... UNI premium is now claimable pro-rata by all current writeUNI holders including the new attacker shares.
4. Attacker waits `lockupPeriod` = 14 days (`vm.warp(block.timestamp + 1209600 + 1)`).
5. Attacker calls `pool.withdraw(amount, maxBurn)` with `amount = floor(totalBalance * attackerShares / totalSupply)` = `1074295235580708506` (1.074295235580708506 UNI) and `maxBurn = type(uint256).max`; burns 1000e18 writeUNI shares and receives 1.074295235580708506 UNI. Profit = `74295235580708506` wei UNI = **0.074295235580708506 UNI** on 1 UNI provided.

For general `X`, attacker profit = `floor((1.148590471161417012e18 + X) * M / (1000e18 + M)) - X`, where `M = floor(X * 1000e18 / 1e18)`. Profit grows monotonically toward the locked premium `0.148590471161417012 UNI`. 1,000-run fork fuzz over `X ∈ [0.01, 100] UNI` verified `profit > 0` and `profit <= lockedPremium` in every run (observed max 0.147090641924765411 UNI at X≈98.07 UNI).

## Before / after state (BSC block 141133073, x = 1 UNI)

| State | Before | After `provide(1e18,1)` | After `unlock(0)` | After 14-day `withdraw` |
|---|---:|---:|---:|---:|
| pool totalSupply (writeUNI shares) | 1000e18 | 2000e18 | 2000e18 | 1000e18 |
| pool UNI balance | 1148590471161417012 | 2148590471161417012 | 2148590471161417012 | 1074295235580708506 |
| lockedAmount | 1000000000000000000 | 1000000000000000000 | 0 | 0 |
| lockedPremium | 148590471161417012 | 148590471161417012 | 0 | 0 |
| totalBalance() | 1000000000000000000 | 2000000000000000000 | 2148590471161417012 | — |
| availableBalance() | 0 | 0 | 2148590471161417012 | — |
| attacker writeUNI shares | 0 | 1000000000000000000 | 1000000000000000000 | 0 |
| attacker UNI | 1e18 | 0 | 0 | 1074295235580708506 |
| attacker profit | 0 | — | — | +74295235580708506 wei UNI = 0.074295235580708506 UNI |

The profit is paid from the pool's existing locked premium, i.e. value transfers from the pre-existing LP(s) (holders of the 1000e18 writeUNI shares) to the attacker's newly minted shares; it is not newly created value, and the total pool remains solvent (just diluted). Option `options(0)` state remains Active until `unlock(0)` flips it to Expired; `pool.unlock` is `onlyOwner` and called by the option contract.

## Economics

- UNI price (DefiLlama, 2026-12-24): **$4.41276467/UNI**; BNB price **$453.6982735/BNB**; gas price on BSC at pin **0.05 gwei**.
- x=1 UNI: gross profit 0.074295235580708506 UNI = **$0.327847**; gas for the full sequence (approve/provide/unlock/withdraw; forge test gas 909,700 including test overhead) at 0.05 gwei = 45,485,000,000,000 wei = 0.000045485 BNB = **$0.020636**; net = **+$0.30721**. 14-day opportunity cost on $4.41 at 4% APY ≈ $0.0068; net after gas and capital opportunity ≈ **+$0.300**.
- x≈98.07 UNI (fuzz max observed): gross 0.147090641924765411 UNI = $0.64908; gas $0.02064; net **+$0.62844**; capital $432.7 for 14 days (small % return but still positive net).
- Maximum possible profit is bounded by the locked premium 0.148590471161417012 UNI = $0.65569; maximum net after gas ≈ $0.6350. Profit cannot exceed the locked premium because only that amount is released by `unlock(0)`.
- Gate: `provide` sets `lastProvideTimestamp[attacker] = block.timestamp` and `withdraw` requires `lastProvideTimestamp[msg.sender] + 1209600 <= block.timestamp`; transferring writeUNI shares propagates the timestamp in `_beforeTokenTransfer`, so the 14-day capital lockup cannot be bypassed (test `test_exploit_jit_premium_capture` asserts immediate `withdraw` reverts). No flash-loan is possible; attacker needs own X UNI for 14 days. `unlock(0)` is permissionless and front-runnable: if someone unlocks before attacker's `provide`, profit is zero; attacker can bundle `provide` + `unlock` atomically in a helper contract or simply call `provide` first.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_27/work/risq-protocol/fuzz/test/RisqJit.t.sol`
- Foundry config: `research/campaigns/remaining-defi-categories/waves/wave_27/work/risq-protocol/fuzz/foundry.toml`
- Run: `cd research/campaigns/remaining-defi-categories/waves/wave_27/work/risq-protocol/fuzz && forge test -vv`
- Fork: `vm.createSelectFork("https://bsc-mainnet.public.blastapi.io", 141133073)` — executes deployed runtime bytecode at pinned block, no model contract.
- Result log: `research/campaigns/remaining-defi-categories/waves/wave_27/work/risq-protocol/fuzz/evidence/forge_test.log`
  - `[PASS] test_exploit_jit_premium_capture` — exact profit `74295235580708506` UNI wei
  - `[PASS] testFuzz_jit_profit_positive_and_bounded(uint256)` — **1,000 fuzz runs**, profit positive and ≤ lockedPremium every run
  - `[PASS] test_pinned_state_and_locked_premium` — asserts live pool/option state at pin
  - `[PASS] test_unlock_alone_does_not_pay_attacker` — baseline control (no profit without provide)

## Risks / limitations

- Absolute profit is tiny ($0.31–$0.63 net) because only one pool (`writeUNI`) has a non-zero `lockedPremium` (0.14859 UNI) at the pinned block; all other 28 BSC pools and all Polygon/Avalanche pools have `lockedPremium = 0`.
- The 14-day lockup means capital is locked for 14 days; net return on x=1 (~$4.41) is ~7% gross over 14 days (~190%+ annualized), but for large x the return on capital approaches zero even though absolute net stays positive (up to ~$0.63).
- If any third party calls `option.unlock(0)` before the attacker's `provide` transaction is included, the stale-NAV window closes and the profit is zero; attacker can avoid this by calling `provide` first and `unlock` in the same/next transaction.
- Profit depends on UNI price ≥ gas/opportunity cost; at pin UNI=$4.41 and gas $0.021, net is ~15x gas for x=1.
- Other Risq contracts (old/new RISQ tokens, 29 staking contracts, 9 TokenVesting, 3 bonding curves, Farm) were audited and no unprivileged value-extraction path found: `claimProfit` only pays the caller's own accrued share (new mints save `lastProfit` first), `buy/sell` lots require 10,000 RISQ per lot and round-trip loses value, liquidity mining Farm ended at block 18,611,254 and only pays users' own `userInfo`, vesting releases only to fixed beneficiary, bonding curve buy/sell round-trip loses 10% commission and no free token purchase of economic size; RISQ token contract holds 300.87785938 BUSD but is a plain BEP20 with no sweep/arbitrary-token function (permanently stuck, not withdrawable by anyone).
