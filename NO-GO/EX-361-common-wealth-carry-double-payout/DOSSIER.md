# Common Wealth (WLTH) — carry-fee double-payout via ended-stake PreviousStake credit

- **Protocol:** Common Wealth (rebranded WLTH; app.wlth.xyz)
- **Chain:** Base (chain id 8453)
- **Category / track:** Launchpad / prediction-launchpad track (on-chain investment slices, staking, marketplace)
- **Pinned block:** 76,397,479 (Base), timestamp 1,798,469,871
- **Verdict:** EXTRACTABLE / HIGH

## Addresses

| Role | Address | Evidence |
|---|---|---|
| Vulnerable fund (tSPAX) | `0xdddf2D5BD302eBdf72CA29800Cd55B4d27787069` | TransparentUpgradeableProxy, EIP-1967 impl `0x6a03ef8156ca0d239518b975aa4619729876dd8e` (InvestmentFund v0.8.18). Fund USDC balance 141,217.693656 USDC at pin. |
| Fund investment NFT (tSPAX) | `0x70D1ba374e89Be5bB863e35E409f4F47af2c8040` | InvestmentNFT proxy; `getInvestmentValue(holder)=1,012.000000 USDC`; total investment 215,000 USDC. |
| StakingForDiscount proxy | `0x5E71a0c7022D02639dFfAA386a0044c51b3B339b` | TransparentUpgradeableProxy, impl `0xed7b975a6e1a73122cf30267a597d655a7fc4a8f` (StakingForDiscount, identical verified source); owner `0xaCB1b9D369B078CF1e4db91740Ac0bDbDB7744B9`. |
| USDC (investment/currency) | `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913` | Funds' `currency()`; 6 decimals. |
| WLTH token | `0x99b2B1A2aDB02B38222ADcD057783D7e5D1FCC7D` | StakingForDiscount `wlth()`. |
| PoC holder (unprivileged investor) | `0xA6e5Fde4e6D81FbDa6184cC56E9E031825231d85` | Owns 4 tSPAX InvestmentNFTs (value 1,012 USDC), has ended 69,950.924 WLTH stake in StakingForDiscount, and unclaimed payout entitlement. |

## Bug

`StakingForDiscount` (0x5E71/impl 0xed7b) records a `PreviousStake(value, duration)` when an ended stake is fully unstaked. The recorded previous stake is later treated as **fully accrued** (`_startTimestamp = 0` branch in `_calculateDiscountForSingleStake` returns the full un-prorated discount), and `InvestmentFund.getAvailableFundsDetails` recomputes the user's carry fee at **withdrawal time from the current/last stake state**, even though the payout's carry fee was **already collected separately** to the treasury by `collectCarryToTreasury` and `s_carryCollected[payoutIndex]` is true.

Root cause chain:
1. `InvestmentFund._provideProfit` (impl 0x6a03) snapshots profit payout investors and later owner calls `collectCarryToTreasury(payoutIndex,count)`, which transfers carry fees to the treasury (`s_treasuryWallet`) using `_payoutCarryFee -> _getCarryFeeSize -> StakingForDiscount.calculateDiscountForPastInvestmentValue(_account, fund, payoutBlock)` and sets `s_carryCollected[payoutIndex] = true`.
2. Later `InvestmentFund.getAvailableFundsDetails(account)` still computes `carryFeeSize = _getCarryFeeSize(account, payoutBlock)` for **every** payout and pays `userIncomeBeforeCarryFee - userIncome*carryFeeSize/10000`, even when `s_carryCollected[i]` is true. The `_carryFee` return is only populated when `!s_carryCollected[i]`, so the recomputed discount silently diverts the already-collected carry fee a second time to the user.
3. `StakingForDiscount._processUnstake` pushes a `PreviousStake(pos.value,pos.duration)` for ended stakes (lines 716-725). `calculateDiscountForPastInvestmentValue` then includes `_caluclateDiscountFromPreviousStakes`, and `_calculateDiscountForSingleStake` with `_startTimestamp == 0` returns the full discount (lines 932-934) instead of a time-prorated one. It also ignores whether the stake existed at the payout block (uses current `s_stakes[msg.sender][fund]`/previous stakes) while using historical investment.

Effect: an investor with an ended stake can call `unstake(fund)`, which moves the old stake into `PreviousStake` and raises their current discount from 6.33% to 19.95%. Their `getAvailableFundsDetails` payout for the **same already-collected payouts** increases from 1,262.376219 to 1,461.537160 USDC. The extra 199.160941 USDC is paid out of the fund's USDC balance (`111...`/other investors' funds), while the treasury has already received the carry fee.

## Trigger / path

1. Holder `0xA6e5...` has an ended stake: `stakeDetails(tSPAX)` = amount `69,950.924e18` WLTH, value `456.849484` USDC, duration `36,288,000` s, start `1,759,390,805`, end `1,795,678,805` < block timestamp `1,798,469,871`.
2. Holder calls `StakingForDiscount.unstake(tSPAX)` (`0x5E71...`).
   - No lock/guard prevents this after end; returns 99% (`69,251.41476 WLTH`) and pushes `PreviousStake(value=456.849484 USDC, duration=36,288,000)`.
3. `calculateDiscountForPastInvestmentValue(holder, tSPAX, 70,000,000)` rises `633 -> 1995` bps.
4. `getAvailableFundsDetails(holder)` rises `1,262.376219 -> 1,461.537160` USDC.
5. Holder calls `InvestmentFund.withdraw()` as `0xA6e5...`; fund transfers `1,461.537160 USDC` to holder.
6. Fund's USDC balance falls `141,217.693656 -> 139,756.156496`; holder gains `199.160941 USDC` above the pre-unstake entitlement, with no new capital at risk (the 1% stake fee was already sunk at the original stake; unstake itself returns 99% of existing claim).

## PoC

- Path: `research/campaigns/remaining-defi-categories/waves/wave_46/work/common-wealth/poc/`
- Test: `test/Exploit.t.sol :: test_carry_double_payout_via_ended_stake_previous()`
- command: `BASE_RPC=https://base-mainnet.public.blastapi.io forge test --match-test test_carry_double_payout -vv` (executed local under `flock /tmp/phase6-heavy-1.lock`, 1 passed, ~0.66 s after fork; fork pinned at 76,397,479)
- Output (`poc_result.txt`):

```
pin_block=76397479
nft_value_usdc6=1012000000
stake_amount_wlth=69950924000000000000000
stake_value_usdc6=456849484
stake_duration=36288000
stake_start=1759390805
block_timestamp=1798469871
fund_usdc_before=141217693656
avail_before_usdc6=1262376219
carry_before_usdc6=0
next_payout_before=8
discount_before_bps=633
discount_after_bps=1995
avail_after_usdc6=1461537160
holder_delta_usdc6=1461537160
fund_delta_usdc6=1461537160
extra_vs_pre_unstake_usdc6=199160941
fund_usdc_after=139756156496
```

## Economics

- Extra paid to holder: **199.160941 USDC** (6 decimals: 199,160,941).
- New capital required: **0** — the 69,950.924 WLTH was already staked and unlocked by the holder's own prior position; `unstake` returns 69,251.41476 WLTH (1% fee was paid at original staking and is sunk). Only gas is additional.
- Source of loss: fund USDC balance (other investors' unclaimed entitlements / principal), not treasury revenue. Treasury already collected the carry fee for payouts 4-7 (`carryCollected(i)=true`, payoutInvestorCount=281 each).
- Same pattern applies to other current 6a03 funds with collected profit payouts (tCEREBRAS 0x38c8, tSPACEX-SERIES2 0xfF7f, tSPAX 0xdddf; tXENERGY payout0 has 0 investors yet) and to older funds (Priceless/Alpha) where the carry fee is distributed at user withdrawal and the same `calculateDiscountForPastInvestmentValue` under-pricing avoids the protocol carry fee.

## Risks / caveats

- Requires an address that (a) held the InvestmentNFT at the profit payout snapshot(s) and (b) has an ended stake or otherwise increases its discount after carry collection. Address `0xA6e5...` satisfies both at the pinned block; 281 addresses were in the tSPAX payout snapshots. This is an unprivileged investor path (no admin role).
- If revisit after owner collects carry fees later or payout claims are all exhausted, check `carryCollected`/`userNextPayout`; at block 76,397,479 the listed holder has unclaimed entitlement and the exploit executes atomically.
- Owner `0xaCB1...` is an EIP-7702 smart-account EOA (code `0xef0100...63c0c19a...`), owner of ProxyAdmin/funds/staking. Not needed for this path, but admin trust is centralised (excluded from verdict per rules).

## Fix

- Snapshot carry-fee/discount basis per investor at `_provideProfit`/`collectCarryToTreasury` time; do not recompute or net carry fee from `getAvailableFundsDetails` once `s_carryCollected[index]` is true (for 6a03); use a stored per-payout fee amount.
- In `StakingForDiscount`, evaluate a stake as of the payout block timestamp (or store an explicit start timestamp with `PreviousStake` and prorate to the stake's actual end), so an ended stake cannot be re-credited as fully accrued after a payout; do not allow a later `unstake` to increase the discount used for an already-collected payout.
