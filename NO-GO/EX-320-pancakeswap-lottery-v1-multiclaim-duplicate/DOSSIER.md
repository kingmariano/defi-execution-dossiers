# PancakeSwap Lottery — Legacy V1 `multiClaim` duplicate-ticket over-claim

- **Campaign / wave:** remaining-defi-categories, Wave 43, Agent 02
- **Target:** PancakeSwap Lottery (slug `pancakeswap-lottery`, queue rank 2101)
- **Category / track:** Luck Games / `nft-gaming`
- **Chain:** BSC (chain id 56)
- **Verdict / confidence:** EXTRACTABLE / HIGH
- **Reported:** 2026-12-28
- **No EX number assigned** (parent assigns campaign EX IDs from EX-01)

## 1. Summary

The legacy PancakeSwap Lottery V1 transparent proxy at
`0x3C3f2049cc17C136a604bE23cF7E42745edf3b91` is still live, still owns the
`LotteryNFT` contract (`0x5e74094Cd416f55179DBd0E45b1a8Ed030e396A1`), and still
holds **817.465310335513216964 CAKE** (18-decimal raw
`817465310335513216964`) at pinned BSC block `141,963,268`.

Its current implementation (`0x1698e1c459c64bcf8f44d9116260080d15d79e09`,
verified source name `Lottery`) has an unprivileged duplicate-input bug in
`multiClaim(uint256[] _tickets)`: the function validates every supplied ticket
ID and accumulates each ticket's reward **before** setting `claimInfo = true`
on any ticket. Passing the same unclaimed winning ticket ID N times in one
array makes `totalReward` equal `N * reward`, while
`lotteryNFT.multiClaimReward(_tickets)` merely writes the same boolean `true`
N times. The contract then transfers the inflated `totalReward` to the caller.

At the pinned block there are **6 unclaimed winning tickets** from issue 499
(out of 388 winning tickets; 382 already claimed), each with entitlement
`9.623165759637802 CAKE`. The ticket `2176941` is owned by
`0x5baf7bea3f252f9aa1ed70c2e506e72e49b4a3f9`, has `claimInfo = false`, and
`getRewardView(2176941) = 9623165759637800000` wei.

Calling `multiClaim([2176941] * 84)` from that owner (or from anyone who
acquires/owns an unclaimed winning ticket NFT) pays
`84 * 9.623165759637802 = 808.3459238095752 CAKE` in one transaction. An
85-element duplicate array reverts with `BEP20: transfer amount exceeds
balance`, confirming the 817.4653103355132 CAKE balance cap.

## 2. Addresses / deployment

| Role | Address | Notes |
|---|---|---|
| V1 proxy (fund-holding) | `0x3C3f2049cc17C136a604bE23cF7E42745edf3b91` | EIP-1967 transparent proxy `LotteryUpgradeProxy`; creation block 1,592,048 |
| V1 implementation (current) | `0x1698e1c459c64bcf8f44d9116260080d15d79e09` | Verified `Lottery`, solc 0.6.12; creation block 5,116,088; contains `multiClaim` bug |
| V1 earlier implementations | `0xb1cc7661...`, `0xc7ff3565...`, `0x127551b5...`, `0xc608bdef...` | Upgrade history; all verified `Lottery`; no funds held directly |
| LotteryNFT | `0x5e74094Cd416f55179DBd0E45b1a8Ed030e396A1` | `owner()` = V1 proxy; ERC-721 ticket; totalSupply 2,177,207 |
| V1 owner | `0x412febf6be0ca21209cab443143f01c7131c10f8` | EOA (no code) |
| V1 `adminAddress` | `0xad9d97fc7bf0ac6dc68d478dcb3709454519b358` | 3-of-7 Gnosis Safe proxy (singleton `0x2bb0...`) |
| V1 proxy admin (EIP-1967) | `0x8edb45f3a1d3452afeb63bd87149a0d1b4f53584` | 1-of-3 Gnosis Safe proxy (singleton `0x2bb0...`) |
| CAKE | `0x0E09FaBB73Bd3Ade0a17ECC321fD13a19e81cE82` | BEP-20 paid out by V1 |

V2 lottery (`0x5aF6D33DE2ccEC94efb1bDF8f92Bd58085432d2c`) is not affected:
its `claimTickets` zeroes `_tickets[id].owner` inside the per-ticket loop and
requires `msg.sender == _tickets[id].owner` for every entry, so a duplicate
entry fails on the second occurrence; it also has `nonReentrant`.

## 3. Bug and path

`Lottery.multiClaim(uint256[] memory _tickets)` (verified source lines):

```solidity
function multiClaim(uint256[] memory _tickets) external {
    uint256 totalReward = 0;
    for (uint i = 0; i < _tickets.length; i++) {
        require (msg.sender == lotteryNFT.ownerOf(_tickets[i]), "not from owner");
        require (!lotteryNFT.getClaimStatus(_tickets[i]), "claimed");
        uint256 reward = getRewardView(_tickets[i]);
        if(reward>0) {
            totalReward = reward.add(totalReward);
        }
    }
    lotteryNFT.multiClaimReward(_tickets);
    if(totalReward>0) {
        cake.safeTransfer(address(msg.sender), totalReward);
    }
    emit MultiClaim(msg.sender, totalReward);
}
```

The loop checks `getClaimStatus(id) == false` for all array entries while
`claimInfo` is still false. Only after the loop does `multiClaimReward` set
`claimInfo[id] = true` for each entry (idempotent assignment). There is no
length limit, no uniqueness check, and no per-ticket balance deduction before
the aggregate transfer.

Path:

1. Acquire/hold one unclaimed winning V1 ticket NFT (ERC-721 standard,
   transferable; at pinned block ticket `2176941` is owned by
   `0x5baf7bea3f252f9aa1ed70c2e506e72e49b4a3f9`).
2. Encode `multiClaim(ids)` with `ids = [2176941] * 84`.
3. During the loop all 84 iterations pass `ownerOf` and `!getClaimStatus`;
   `totalReward` becomes `84 * 9.623165759637802 = 808.3459238095752 CAKE`.
4. `lotteryNFT.multiClaimReward` marks ticket 2176941 claimed.
5. V1 transfers 808.3459238095752 CAKE to the caller. Contract CAKE balance
   falls from `817.465310335513216964` to `9.119386525938016964` CAKE.

## 4. Before / after state (pinned block 141,963,268)

| Item | Before | After `multiClaim([2176941] x84)` |
|---|---:|---:|
| V1 CAKE balance | 817.465310335513216964 CAKE (`817465310335513216964`) | 9.119386525938016964 CAKE (`9119386525938016964`) |
| Caller (owner `0x5baf...`) CAKE | baseline | baseline + 808.3459238095752 CAKE (`808345923809575200000`) |
| Ticket 2176941 claimInfo | false | true |
| Ticket 2176941 owner-of | `0x5baf...` | unchanged (NFT not burned) |
| Reward entitlement | 9.623165759637802 CAKE (`9623165759637800000`) | paid 84x |

Boundary: 85 repeats revert (`BEP20: transfer amount exceeds balance`), so the
maximum single-call drain is 84 repeats = 808.3459238095752 CAKE. The same
duplicate-ticket attack also works on the other 5 unclaimed winning tickets
(2164676, 2168392, 2171178, 2176951, 2176967); any one is sufficient.

## 5. Economics

- Gross extracted: **808.3459238095752 CAKE**.
- CAKE price at audit (DefiLlama/CoinGecko 2026-12-28): `$1.485550175`.
- Gross USD: **~$1,200.84**.
- Cost: BSC gas for one `multiClaim` call (~1.49M gas at observed BSC gas
  price < 0.1 gwei ≈ < $0.05), plus acquiring one unclaimed winning ticket
  NFT. If bought from its owner at the ticket's legitimate entitlement
  (9.623 CAKE ≈ $14.30), net is still **~$1,186**; if the attacker is the
  ticket owner, cost is gas only. Permissionless: no role, whitelist,
  signature, or governance path is required; the only check is ERC-721
  `ownerOf(msg.sender == ticket owner)` on a transferable NFT.
- Gate/timing: none. State is dormant since 2021; V1 is not paused; the 6
  unclaimed tickets remain claimable at any block.

## 6. Proof of concept

- Harness source: `research/campaigns/remaining-defi-categories/waves/wave_43/work/pancakeswap-lottery/fuzz/test/PancakeLotteryV1MultiClaim.t.sol`
- Run log: `.../work/pancakeswap-lottery/evidence/forge_test.log`
- Pinned fork: BSC block `141,963,268` via
  `https://bsc-mainnet.public.blastapi.io` (archive state).
- Command:
  `cd .../work/pancakeswap-lottery/fuzz && forge test --match-test "test_" -vv`
- Result: 4/4 pass:
  - `test_pinned_state_and_entitlement` — reward 9623165759637800000,
    V1 balance 817465310335513216964, ticket unclaimed and owned by 0x5baf...
  - `test_multiClaim_duplicate_drains` — 84 repeats succeed; exact balance
    deltas; residual 9119386525938016964.
  - `test_multiClaim_85_reverts_balance_cap` — 85 repeats revert.
  - `test_nonowner_reverts` — caller not owning ticket reverts `not from owner`.

Pinned state evidence:
`.../work/pancakeswap-lottery/evidence/state_pinned.json`,
`.../evidence/pinned_v1_unclaimed.json`.

## 7. Risks and remediation

- **Risk:** Anyone holding/acquiring any unclaimed winning V1 ticket can drain
  all CAKE held by V1 (6 unclaimed winners' entitlements plus protocol
  residual), breaking prize-conservation and taking other users' funds. There
  are 6 live unclaimed issues (57.74 CAKE legitimate total entitlement vs
  817.47 CAKE contract balance).
- **Fix:** Deduplicate `_tickets` (e.g., require strictly increasing IDs or
  track a `seen` mapping) and/or mark `claimInfo[id] = true` inside the same
  loop before summing; add a maximum batch length and `nonReentrant`.
  Alternatively migrate users to a patched V1 implementation and sweep the
  residual only after claim window/entitlement reconciliation.
- **Why V2 is safe:** V2 `claimTickets` binds each ticket to its owner,
  consumes ownership per ticket in the loop, and limits array length to
  `maxNumberTicketsPerBuyOrClaim` (100) with `nonReentrant`.

## 8. Falsifier

This EXTRACTABLE verdict is overturned if at the pinned block (or any current
block) `claimInfo(2176941) == true` for all six unclaimed tickets, or V1's CAKE
balance is 0, or `multiClaim([2176941] * 84)` reverts instead of transferring
808.3459238095752 CAKE, or `ownerOf`/`getClaimStatus` no longer permit the
duplicate loop (e.g., implementation upgraded to deduplicating logic). Those
are exactly the conditions disproved by the fork test at block 141,963,268.

## 9. Skills record

- **nemesis-auditor:** Feynman/State loops over V1 `multiClaim` exposed that
  the claim-state write is delayed until after aggregate reward summation,
  coupling `claimInfo` and `totalReward` across an array without per-element
  reconciliation. Cross-feed also identified public-view permissionlessness of
  V1 lottery and its legacy residual balance.
- **state-inconsistency-auditor:** Coupled pair `claimInfo[tokenId]` ↔
  `totalReward`; parallel paths `claimReward` (single, safe) vs `multiClaim`
  (aggregate, checks before mutate) mismatch; duplicate array entries are the
  partial/multi-mutation that breaks the invariant `paid <= entitlement`.
- **feynman-auditor:** Asked why the claim flag is set by a separate
  `lotteryNFT.multiClaimReward` call after summation; and why array entries
  are not deduplicated. Verified true positive via fork PoC and opposite
  boundary (85 reverts).
