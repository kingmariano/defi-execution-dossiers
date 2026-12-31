# EX-137 decompiled / source verification

## Live target

- Proxy `0x8d6Fd7e2806D6FEb1B18394705b7CC28DcdB51f0` is a verified `RewardProxyContract`
  (Etherscan V2 source, compiler 0.8.20, runs 100000). It stores owner in slot 0
  (`0x03E443DD5932B559A994A20FB89DC68063A5b3CE`) and `rewardContractAddress` in slot 1.
- Live `getCurrentRewardTracker()` returns `0x3b149Ccc1d5c21a6B0922D8c21998cc5e0fC0B94`
  at both dossier pin 535942456 and fresh pins. Etherscan's metadata field pointed at the
  historical implementation `0x7cf052b14c5417f86f1f3c5ceefc98431a90d808`; live proxy slot 1
  and the selector scan confirm the dossier's `0x3b149...` implementation is current.
- Proxy bytecode: 1420 bytes, keccak `0xb00c409cba88c156be4c697ae8782667c92215dacfe4334c3f8dc81ec7261b08`
  (identical at old and fresh pins). Implementation bytecode: 10248 bytes, keccak
  `0x7974b843729fd1677a5e501559d225ca7c6c385596f137d44d8521500a96c175`.
- Target implementation has no verified source on Arbiscan; heimdall decompile output was
  generated and checked. It has the same RewardTracker selectors:
  `payTradingFee(address,uint256)=0x223512fb`, `claimReward()=0xb88a802f`,
  `updateRewardInfo()=0x4756cc67`, `queryRewardInfo(uint256)=0x8ccb6acf`,
  `currentInfoIndex()=0x56935be8`, `lastCalculateTime()=0x1e583c7d`,
  `owner()=0x8da5cb5b`.

## Verified sibling implementation source (0x7cf052b14c5417f86f1f3c5ceefc98431a90d808)

Etherscan V2 verified source `contracts/RewardTracker.sol` (19837 chars) matches the
observed selectors and decompiled logic:

- `payTradingFee(token, paidFee)` requires allowed token and `paidFee > 0`, pulls `paidFee`,
  computes `rewardAmount = paidFee * bonusRate / offset` (30000/100000 = 30%),
  adds `rewardAmount` to `allRewardInfoMap[currentInfoIndex].tokenRewardInfoMap[token].totalRewardsForNextRound`
  and to `userPaidMap[msg.sender]`; if `userLastClaimIndexMap[msg.sender] == 0` sets it to
  `currentInfoIndex`; then calls `updateRewardInfo()`.
- `updateRewardInfo()` is public and if `block.timestamp - lastCalculateTime >= calculateInterval`
  calls `createNextRoundInner()`: `currentInfoIndex++`, copies each token's
  `totalRewardsForNextRound` from old round into new round's `totalRewardsForCurrentRound`.
- `claimReward()` sets `userLastClaimIndexMap[user] = currentInfoIndex`, loops over tokens,
  and pays `(myPaid * currentRoundReward * offset) / currentAllPaid / offset` where
  `currentAllPaid = oldRound.totalRewardsForNextRound`, `currentRoundReward = oldRound.totalRewardsForCurrentRound`,
  `myPaid = oldRound.userPaidMap[user]`. No access control and no minimum fee beyond `paidFee > 0`.
- There is no check in `claimReward()` that `userPaid == totalRewardsForNextRound` beyond arithmetic;
  choosing an allowed token whose round-93 `next` is zero (WETH) makes the attacker the sole payer.
- `receive()` accepts ETH, `withdrawTokens`/`withdrawETH` are onlyOwner.

## Live fork proof

`evidence/LiquiXFork.t.sol` run at Arbitrum block 536385081 (timestamp 1798143206):
- `test_fresh_exploit_all_tokens` PASS: `payTradingFee(WETH,4)` -> `currentInfoIndex` 93->94,
  topup `222,500,208,185,796,913` wei WETH, `claimReward()` pays full round-93 WETH pool
  `223,778,787,554,896,446` wei; attacker WETH net = `1,278,579,369,099,529` wei; attacker
  deltas for WBTC/ARB/LINK/USDC/USDC.e/USDT/DAI all 0; RT WETH ends 0.
- `test_fresh_exploit_link_choice` PASS: choosing LINK gives `60,343,304,640,714,241` wei
  LINK (pool, since RT LINK balance > pool), smaller in USD than WETH.
- `test_fresh_exploit_aave_flashloan` PASS: Aave V3 Pool flashLoanSimple borrow
  `222,500,208,185,796,917` WETH, premium `111,250,104,092,899` wei (5 bps rounded up),
  net `1,167,329,265,006,630` wei WETH.
- Negative controls PASS: no topup reverts; fresh address `claimReward()` without paying fee reverts.
