# TopCut Finance — EXTRACTABLE (HIGH): permissionless leaderboard purchase snipes 1% weekly vault reward

- Target: TopCut Finance (`topcut-finance`, Prediction Market, Arbitrum, queue rank 1157, wave 24 agent 4).
- Verdict: **EXTRACTABLE / HIGH** (timing + capital gate, not negative).
- Chain: Arbitrum One (42161); pinned block **536081831** (timestamp 1798058415, 2026-12-23 20:40:15 UTC), state verified on `arb1.arbitrum.io/rpc` and `arbitrum-one.public.blastapi.io`.

## Addresses
- TopCutVault `0x3cfc3CBA1B4aAF969057F590D23efe46848F4270` (runtime hash `0x37c5332666d3413aab82e7eaa2d9bb6c20878a1ba4bf0c63ce84008654def070`, 4,542 bytes)
- TopCutNFT `0xFbEc13381B63E811538F63177CfD2B5FF925e88b` (CREATE2 by vault, runtime hash `0x03830eb9b4033bcd32bb808c6f95cd26ee8340977f543221c21b23fa1e1bc46e`, 6,946 bytes)
- 14 TopCutMarket instances (all verified, blocks 348072025–368343615): `0x9A5f16c1f2d6b8c9530144aD23Cfa9B3c4717eF1`, `0x135a74aaac0e9f4622b94800d069d531d31c4f46`, `0x10EF281AAc569Cb011BfcB4e1C6cA490011486a5`, `0xB8eC8622D8B7924337CA7B143683459fE5a13f79`, `0xE8B9a818D57E2413E05144311E2d4d190c3f711c`, `0x9681F8Ede1F272F7790Aea193aCBeEF7136cFf17`, `0x8B64Cf63B08f7eB3ad163282bf61d382DfFF0586`, `0xE6f44D70b36C45FA3095E3E04E0480135630E089`, `0x6b68bbf0492fe5c57b2aff348b9903db0ba5faa7`, `0xdFdab494A0e8d5BE32116ec8E0e0E1513f302089`, `0x8c48c844Ee0C630829f1aa21559ec6968bd4cA14`, `0x6Af65424256e841Ad1BB870207E261496540ce62`, `0x3399Ed0f6dB9706b05BBD60C1F53487367f36307`, `0x20BfF01e822C4163563b0F8aA01f0d5FDE7a644f`
- PSM ERC20 (external, used by vault) `0x17A8541B82BF67e10B0874284b4Ae66858cb1fd5`
- Deployer EOA `0xbff0b8ccd7eba169107bbe72426db370407c8f2d`; NFT treasury `0xa0BFD02a7a47CBCA7230E03fbf04A196C3E771E3`; current leader `0xd156D589f747499d0F2b256F7B93c902F326c005`.

## Bug
`TopCutVault.updatePoints(address _trader, uint256 _refID)` is public payable and anyone can call it with ETH. It adds `msg.value` to `loyaltyPoints[_trader]` and `affiliatePoints[_refID]`, and if `newPoints > leadingPoints` sets `loyaltyPointsLeader = _trader; leadingPoints = newPoints`. It then calls `_distributeLoyaltyReward(loyaltyPointsLeader)`, which when `block.timestamp >= nextDistributionTime` sends `loyaltyDistribution = address(this).balance / 100` (1%) to the leader, resets `loyaltyPoints[leader] = 0`, `loyaltyPointsLeader = address(0)`, `leadingPoints = 0`, and advances `nextDistributionTime += 604800`.

The leaderboard position can therefore be bought for `leadingPoints + 1 wei`. When the points price is less than 1% of the vault balance (i.e. `99 * leadingPoints < balance`), the caller receives more ETH than they paid, extracting existing vault ETH. After the reset, the next epoch's leaderboard is empty, so a 1-wei payment wins 1% of the vault.

## Path
1. Wait until `block.timestamp >= nextDistributionTime` = `1798344000` (`2026-12-27 04:00:00 UTC`; pinned timestamp 1798058415).
2. Any EOA/contract calls `TopCutVault.updatePoints(attacker, 0)` with `msg.value = 51,769,997,149,067 wei` (`leadingPoints + 1`).
3. Since `newPoints > leadingPoints`, `loyaltyPointsLeader` becomes attacker; `_distributeLoyaltyReward` sees timestamp due and computes `(17,078,916,318,966,944 + 51,769,997,149,067) / 100 = 171,306,863,161,160 wei`.
4. Vault sends 171,306,863,161,160 wei to attacker, resets leader/leadingPoints, advances `nextDistributionTime` by 7 days.
5. From `2027-01-03 04:00:00 UTC` (`1798948800`), send 1 wei via `updatePoints(attacker, 0)` to become leader (leadingPoints=0) and receive 1% of the then-current vault balance; at current post-first-distribution balance this is 169,593,794,529,548 wei, net +169,593,794,529,547 wei for 1 wei.

## Before/after state at pinned block
| Field | Before | After first PoC call |
|---|---:|---:|
| block.timestamp | 1798058415 (pin) -> warped to 1798344000 | 1798344000 |
| vault ETH balance | 17,078,916,318,966,944 wei | 16,959,379,452,954,851 wei |
| leadingPoints | 51,769,997,149,066 wei | 0 |
| loyaltyPointsLeader | 0xd156D589f747499d0F2b256F7B93c902F326c005 | 0x0000000000000000000000000000000000000000 |
| nextDistributionTime | 1798344000 | 1798344600 (+604,800) |
| attacker payment | 0 | 51,769,997,149,067 wei |
| attacker reward | 0 | 171,306,863,161,160 wei |
| attacker net | 0 | +119,536,866,012,093 wei (0.000119536866 ETH) |

## Economics
- ETH/USD Chainlink at pin: `152,092,666,633` (8d) = **$1,520.92666633/ETH**.
- Gross profit: 119,536,866,012,093 wei = **0.000119536866 ETH ≈ $0.18181**.
- Gas at pinned baseFee `20,334,000` wei (0.020334 gwei), ~120k gas: 2,440,080,000,000 wei = 0.00000244008 ETH ≈ $0.00371 (plus small L1 data cost; net remains positive ~$0.178, i.e. ~0.0001171 ETH). At normal mainnet Arbitrum gas this is still positive.
- Second epoch with 1 wei payment: 169,593,794,529,547 wei = **0.000169593795 ETH ≈ $0.25792** (gas negligible), and repeats every 7 days as vault grows, as long as no one outbids; any competitor must pay >1 wei, and the starting leader can be displaced only by paying more than current leadingPoints (which resets each epoch). This is a repeating 1% drain of vault ETH for dust.
- Trigger/gate: `block.timestamp >= 1798344000`; profitability condition `99 * (leadingPoints + 1) < vault.balance` (at pin 5.125e15 < 1.7079e16). Capital required 0.00005177 ETH + gas.

## PoC path & reproduction
- Harness: `waves/wave_24/work/topcut-finance/fuzz/test/TopCutFork.t.sol`
- Tests:
  - `test_poc_leader_sniping_profit` — PASS, logs `vault_balance_before=17078916318966944`, `leading_points_before=51769997149066`, `payment=51769997149067`, `reward_received=171306863161160`, `net_profit_wei=119536866012093`.
  - `test_poc_second_epoch_one_wei_capture` — PASS, logs second epoch `second_epoch_vault_balance=16959379452954851`, `second_epoch_payment=1`, `second_epoch_net=169593794529547`.
  - `test_before_distribution_update_points_no_reward` — PASS (negative timing control: before due, payment gives no reward).
  - 2 fuzz tests x 1000 runs + `test_other_extraction_paths_fail` PASS (full log in `work/topcut-finance/evidence/topcut_fuzz.log`).
- Reproduce: `ARB_FORK_URL=https://arbitrum-one.public.blastapi.io forge test --fork-url $ARB_FORK_URL --match-test test_poc_leader_sniping_profit -vv` in `work/topcut-finance/fuzz/` (pin 536081831 hardcoded in test `setUp`).
- Limits: 50,000-call invariant target not completed; 100-call invariant passed in 15.43s (~154ms/call remote archive state), estimated ~2.1h for 50k; documented honestly. Other complexity: 14 markets, 40 NFTs, PSM pool; all checked.

## Risks / notes
- The leaderboard reward is an intended feature, but the open `updatePoints` price of leadership is economically mispriced: `leadingPoints` is denominated in wei contributed, while the reward is 1% of the entire vault, and the reset makes the next epoch free (1 wei). The extraction is unprivileged, profitable after gas, and repeatable weekly.
- No access control prevents the call; `_refID=0` is valid (NFT ID 0 exists; current supply 40) and any caller can use it.
- Other paths verified non-profitable: affiliate reward quote uses `max(totalRedeemedAP, ethBalance)+points` (no flash/donation profit) and all 40 NFTs are owned by treasury; PSM 100M redeem pays 0.00854 ETH while PSM acquisition cost is ~$4k; `extractTokenBalance` requires 10 ETH and forbids PSM; markets are underfunded vs pending claims, old early-market keeper bug has 0 ETH or pending > balance; NFT mint sends 1 ETH to vault.
