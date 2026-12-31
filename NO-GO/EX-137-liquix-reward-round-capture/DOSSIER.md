# LiquiX — RewardTracker stale-round minimal-fee capture (arbitrary payer takes prior-round reward pool / entire token balance)

- **Slug:** `liquix`
- **Category / track:** Liquidity Manager / `farm-leverage`
- **Chains:** Arbitrum One (proven at pinned block **535942456**); same RewardTracker implementation family also live on Optimism and Polygon.
- **Verdict:** **EXTRACTABLE** (confidence HIGH; deterministic Foundry fork PoC against the deployed proxy/implementation at the pinned block).
- **PoC harness:** `research/campaigns/remaining-defi-categories/waves/wave_16/work/liquix/fuzz/test/LiquiXExploit.t.sol`
- **Run log:** `research/campaigns/remaining-defi-categories/waves/wave_16/work/liquix/fuzz/testrun_pin.log`
- **Run command:** `forge test --fork-url https://arb1.arbitrum.io/rpc --fork-block-number 535942456 --match-path test/LiquiXExploit.t.sol -vv`

## Addresses

| Role | Chain | Address |
|---|---|---|
| RewardTracker proxy (Arbitrum main) | Arbitrum One | `0x8d6Fd7e2806D6FEb1B18394705b7CC28DcdB51f0` |
| RewardTracker implementation (current) | Arbitrum One | `0x3b149Ccc1d5c21a6B0922D8c21998cc5e0fC0B94` |
| WETH (allowed fee token) | Arbitrum One | `0x82aF49447D8a07e3bd95BD0d56f35241523fBab1` |
| RewardTracker proxy (Optimism main) | Optimism | `0x3f28b47050A4B79E515fCfCE2af41744c42084Ae` |
| RewardTracker proxy (Polygon main) | Polygon | `0xb8C9f8Eef9324eE5E1ad713dBD27A82a37BC0E00` |
| Deployer/owner EOA (privileged) | all three | `0x03E443DD5932B559A994A20FB89DC68063A5b3CE` |

## Bug (root cause)

The RewardTracker proxy delegates to a per-chain implementation with the following accounting logic (verified source also exists on-chain for sibling deployments and matches every selector observed on the live implementations):

1. `payTradingFee(token, paidFee)` is **permissionless**. It pulls `paidFee` from `msg.sender` and credits
   `rewardAmount = paidFee * bonusRate / offset` (`bonusRate = 30000`, `offset = 100000`, i.e. 30% of the fee)
   to `map[currentInfoIndex].token[token].totalRewardsForNextRound` and to
   `userPaidMap[currentInfoIndex][token][msg.sender]`. If `userLastClaimIndexMap[msg.sender] == 0` it sets it to
   the current round index.
2. `updateRewardInfo()` is also permissionless and, once `block.timestamp - lastCalculateTime >= 3 days`,
   calls `createNextRoundInner()`: `currentInfoIndex++` and
   `map[new].totalRewardsForCurrentRound = map[old].totalRewardsForNextRound`.
3. `claimReward()` pays each token by
   `myReward += myPaid * currentRoundReward / currentAllPaid` where
   `myPaid = map[i].userPaidMap[msg.sender]`,
   `currentAllPaid = map[i].totalRewardsForNextRound` and
   `currentRoundReward = map[i].totalRewardsForCurrentRound`.
   Thus **round `i`'s reward pool is divided only among payers in round `i` in proportion to their round-`i` fee**.

If a round is stale (the 3-day interval has elapsed) and no other payer has yet paid a fee in the current round, any unprivileged address can:

- pay the **minimum** `paidFee = 4` token-wei in the current round (for an allowed token), which yields
  `rewardAmount = floor(4 * 30000 / 100000) = 1` token-wei;
- `payTradingFee` immediately calls `updateRewardInfo()` and advances the round, copying the previous round's
  accumulated pool into `map[current].totalRewardsForCurrentRound`;
- call `claimReward()` and receive the **entire prior-round pool** for that token, because
  `myPaid == currentAllPaid == 1` wei (sole payer in that round).

The check is only economic dilution (denominator grows with other payers), not an access control or minimum fee.
The same defect is present even if the proxy were fully funded; on Arbitrum at the pinned block the accounting
claim (`223,778,787,554,896,446` wei WETH owed for round 93) exceeds the proxy's actual WETH balance
(`1,278,579,369,099,529` wei WETH). The attacker atomically supplies the shortfall before `claimReward()` in the
same call flow. The payout transfer succeeds, returning the shortfall to the attacker and paying them the entire
pre-existing WETH balance as net profit.

## Path and state delta (Arbitrum, pinned block 535942456)

Live state at pin (re-read at latest block 535942476, state unchanged):

- `currentInfoIndex() = 93`
- `lastCalculateTime() = 1791129908` (stale by > 3 days; block timestamp `1798019842`)
- `queryRewardInfo(93).rewardAmountList[WETH] = 223,778,787,554,896,446` wei
- `RewardTracker.WETH.balanceOf = 1,278,579,369,099,529` wei
- `bonusRate = 30000`, `offset = 100000`
- `RewardTracker` proxy owner `0x03E4...`; `allowedTokenList` includes WETH, WBTC, ARB, LINK, USDC.e, USDC, USDT, DAI.

Attacker transaction path (no privilege beyond an EOA/contract account and 0.223 WETH temporary capital/flash):

1. Wrap `0.23 ETH` to WETH, approve `RewardTracker` for 4 wei (or max).
2. `RewardTracker.payTradingFee(WETH, 4)`:
   - transfers 4 wei WETH from attacker to proxy;
   - credits `userPaidMap[93][WETH][attacker] = 1` wei and `map[93].next[WETH] = 1` wei;
   - sets `userLastClaimIndexMap[attacker] = 93`;
   - calls `updateRewardInfo()`: `currentInfoIndex` becomes **94**, `map[94].current[WETH] = map[93].next[WETH] = 1` wei.
3. Transfer `pool - (RT_balance_after_fee)` = `222,500,208,185,796,913` wei WETH to the proxy as temporary top-up.
4. `RewardTracker.claimReward()`:
   - loop starts at `i = currentInfoIndex - 1 = 93`, down to `userLastClaimIndex = 93`;
   - numerator `myPaid = 1`, denominator `currentAllPaid = 1`, pool `map[93].current[WETH] = 223,778,787,554,896,446`;
   - transfers `223,778,787,554,896,446` wei WETH to attacker;
   - `RewardTracker` WETH balance becomes `0`.

Net state delta (confirmed by `test_exploit_topupWETH`):

- attacker WETH start `230,000,000,000,000,000` wei
- attacker WETH end `231,278,579,369,099,529` wei
- **net profit `1,278,579,369,099,529` wei WETH (~$1.94 at WETH $1,518.08)**
- temporary top-up (`222,500,208,185,796,913` wei) returned in the same transaction sequence; 4 wei fee is included in the received pool, so net profit equals the pre-existing proxy WETH balance exactly.
- `RewardTracker` WETH balance went from `1,278,579,369,099,529` to `0`; `currentInfoIndex` 93 → 94.

The control `test_control_donationOnlyNoProfit` shows that without top-up, the claim reverts because the proxy is short WETH relative to the accounted round pool.

## Economics / gate

- Net gain: `0.001278579369099529 WETH` ≈ **$1.94** at the DefiLlama current WETH price ($1,518.08), plus any residual spoof. If the proxy were solvent rather than short by the round-pool difference, the same call captures the whole round pool for 4 wei of fee.
- Temporary capital: `0.222500208185796913 WETH` returned in the same transaction; flash-loanable or own funds. No lockup.
- Gas: pinned Arbitrum base fee `20,030,000 wei` (0.02003 gwei); a compact exploit transaction is well under 0.5M gas (~$0.015 or less), leaving net positive even at conservative gas assumptions.
- Trigger: current round is stale (`block.timestamp - lastCalculateTime >= calculateInterval`), and there are no competing payers in the current round. Both are observable on-chain before sending; the first payment atomically advances the round.
- Similar live state exists on Optimism: `currentInfoIndex = 55`, `lastCalculateTime = 1728621079` (stale), WETH balance `0.006518939723729790`, round-55 WETH pool `49,918,638,368,366` wei (≈$0.076 immediate for a 4-wei WETH fee); advancing to round 56 and paying tiny WETH/OP fees exposes the round-55 next-reward pool (`617,336,478,394,213` wei WETH + `918,469,957,911,304,855` wei OP). Polygon round-41 pool is only 1 micro-USDC unit and is not economically positive.

## Reproduction

```
cd research/campaigns/remaining-defi-categories/waves/wave_16/work/liquix/fuzz
forge test --fork-url https://arb1.arbitrum.io/rpc --fork-block-number 535942456 \
  --match-path test/LiquiXExploit.t.sol -vv
```

Result: `test_exploit_topupWETH` PASS with logs above; `test_control_donationOnlyNoProfit` PASS.

## Risks / assumptions

- The exploit depends on the on-chain state remaining stale and no third party paying a material fee in the current round before the attacker's transaction; both are continuously observable and the attacker can submit atomically.
- Top-up must be transferred before `claimReward`; both can be in one attacker contract transaction (top-up + claim), or top-up can be a flash loan.
- The same root cause exists in sibling RewardTracker implementations (sources on `smart-contract-sanctuary-arbitrum` for `0x914d...`, `0x7cf0...`, `0x24895...`, `0x28c2...` match observed selectors; current implementation `0x3b149c...` has the same `payTradingFee`/`updateRewardInfo`/`claimReward` selectors). The deployed target address and pinned block above are the verified Arbitrum instance.
