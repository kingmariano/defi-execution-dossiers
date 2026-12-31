# Rain — `closePool(uint256)` accepts arbitrary winner and closes non-AI pools before `endTime`

- **Protocol:** Rain (prediction-market pools / launchpad, Arbitrum One)
- **Slug:** `rain` (queue rank 662, wave 14 agent 6)
- **Chain / chain id:** Arbitrum One / `42161`
- **Pinned block:** `535479595` (`timestamp 1797889263`, 2026-12-21 UTC)
- **Verdict:** EXTRACTABLE, confidence **MEDIUM**
- **Primary class:** U-06 / U-11 / PRD-01 / PRD-04 / PRD-15 (resolution authority, settlement timing, insufficient outcome validation)
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_14/work/rain/fuzz/test/RainClosePool.t.sol`
- **PoC output:** `research/campaigns/remaining-defi-categories/waves/wave_14/work/rain/fuzz/poc_output.txt`
- **Pinned evidence:** `work/rain/evidence/pinned_state.json`, `work/rain/evidence/aggregate_pools_pin.json`

## Affected deployed code

Rain pools are EIP-2535 diamonds. Both v1 and v2 pool families route `closePool(uint256)` to a verified `ResolutionFacet` implementation that has two missing guards:

1. It checks only `block.timestamp <= ds.startTime` (not `endTime`), and
2. It stores `ds.winner = ds.proposedWinner = proposedWinner` **without validating** `1 <= proposedWinner <= ds.numberOfOptions`.

`chooseWinner(uint256)` in the same facet *does* validate `option <= numberOfOptions`
(`ResolutionFacet.sol:117-118`), confirming the range check was simply omitted from the permissionless `closePool(uint256)` entry point.

Verified vulnerable deployed facets (Etherscan V2 source, same runtime behaviour checked in source):

| Facet | Family | Code hash | Pools using it at pin |
|---|---|---|---:|
| `0x11525B5a7029c31663d0F730dd4e0feC7eA9a62c` | v1 current | `0x3606b7c91c...` | 10 ended + 1 live non-AI pools |
| `0xfcc85893f66adf3657b7ffdd6ce034bb6cf23763` | v1 earlier | — | 1 ended non-AI pool |
| `0x50B53163686f760427BE67b212003dCC023f6b3C` | v2 current | `0x5c0ba221f5...` | 1 ended non-AI pool |
| `0x61b09c9ea08575f91fff6de32bf3579dff05d572` | v2 earlier | — | 36 ended non-AI pools |
| `0x17182c0b525bc94d45f8d1a8f425ae2cf45a90f9` | v2 earlier | — | 4 ended non-AI pools |

Representative vulnerable pools at the pinned block:

- **Live pool:** `0x0000ee6167936E03B58d80D2F4a3A5B6EEC86f6f` (v1, non-AI; `allFunds = 10.000000 USDT`, USDT balance `11.000000`, `numberOfOptions = 3`, `startTime` already passed, `endTime = 1863561600` (2029-05-17), `resolverIsAI = false`, resolver `0xe05643b2266929C5181cABf09BC15018fB5c80e4`, owner `0x5Ac77D82c3f79634723C23ECaeE6ED6ccC3f69f4`). Option funds are `5 / 4 / 1 USDT`; `totalVotes` is `10,000,000` per option.
- **Ended pool:** `0x729bF9bcf0ef11dF5C33a3597A58BCDc270bD2C7` (v1, non-AI; `allFunds = 397.649998 USDT`, USDT balance `398.649998`, `numberOfOptions = 4`, `endTime = 1782863999`, `resolverIsAI = false`).
- **Large ended RAIN pools:** `0x373294bc2f56e495714c19c4e94e28dd7b89df66` (balance `4,628,205.58 RAIN`, `allFunds 864,148.41 RAIN`) and `0xa6fd82af0f8f78e36431105704058ed7859bb5a6` (balance `321,137.63 RAIN`).

## Bug / path

`ResolutionFacet.closePool(uint256 proposedWinner)` (v1 current source):

```solidity
function closePool(uint256 proposedWinner) external {
    LibDiamond.DiamondStorage storage ds = LibDiamond.diamondStorage();

    if (block.timestamp <= ds.startTime) {          // <-- should require endTime (or privileged-caller exception)
        _revert(IRainPool.SaleStillLive.selector);
    }
    if (ds.poolFinalized) _revert(IRainPool.PoolClosed.selector);
    if (ds.resolverIsAI) _revert(IRainPool.InvalidCall.selector);

    ds.resolutionProposer = msg.sender;
    if (msg.sender != ds.poolOwner && msg.sender != ds.resolver) {
        _calculateAndEscrowBond();                  // bond = clamp(allFunds/1000, 10 USDT, 1000 USDT)
    }
    _calculatePoolFees();
    ds.poolFinalized = true;
    ds.endTimeCache = ds.endTime;
    ds.endTime = block.timestamp;                   // <-- overwrites endTime with now
    ds.winner = proposedWinner;                     // <-- NO 1..numberOfOptions validation
    ds.proposedWinner = proposedWinner;
    ...
}
```

`IResolution.sol` documents the function as: **"Callable after the sale period ends and before finalization."** The older `ResolutionFacet` at `0xa8dddb4cfac12e3a557d23b1ee07b9c257f3a3ef` enforced `block.timestamp < ds.endTime` unless called by pool owner/resolver. The newer facets replaced that with `block.timestamp <= ds.startTime`, exposing early closure to everyone and, combined with the missing `proposedWinner` bound, allowing any outcome id (including ids that map to no option) to become the stored winner.

Once `closePool(uint256)` returns, the resolution state is immediately final for the normal path:

- `ClaimFacet.claim()` (v1 current `0x9603561F8c3CD24b34BDA135fCBf4A8f2D3E73dC`) after the 2-hour `DISPUTE_WINDOW`:
  - `_firstClaimCheck()` for `NotDisputed` + non-AI pays `resolverShare` to `resolutionProposer` (the attacker);
  - `_transferClosingRewards(resolutionProposer, closingShare)` pays the 0.2% closing share to the attacker;
  - `_refundResolverBond()` refunds the attacker's bond when `proposedWinner == winner` (always true for this call);
  - each voter's payout is `userVotes[winner][user] * winningPoolShare / totalVotes[winner]`.
- With a valid but attacker-chosen winner, the attacker's freshly bought votes collect the majority of `winningPoolShare` and all option holders who voted differently lose.
- With an invalid winner (`proposedWinner > numberOfOptions`), `totalVotes[proposedWinner] == 0`, so **no normal voter can ever receive a reward** (`reward = 0`, and `claim()` reverts `IneligibleToClaim` for anyone except `resolutionProposer`). `winningPoolShare` (95% of `allFunds`) is permanently stranded in the pool contract. The attacker still claims `resolverShare + closingShare` (0.3% together) plus bond refund, because `claim()` exempts `resolutionProposer` from the zero-reward revert.

There is a 2-hour `DISPUTE_WINDOW` after the attacker calls `closePool`. Any pool participant (`userVotes[i][msg.sender] > 0` for some option) can call `openDispute()`. For non-AI pools the dispute replaces `resolver` with `disputeResolver` (`0xe056...`-style protocol resolver or AI dispute resolver) and posts a 10 USDT minimum dispute fee; the resolver then calls `chooseWinner(option)`. Therefore:
- If a participant disputes in time, the attacker's attacker-chosen or invalid proposal is rejected and the attacker's 10 USDT bond is lost/transferred to the dispute resolver (no profit).
- If nobody disputes within 2h (stale/abandoned pools, or passive voters), the attacker keeps the bond refund and fee/reward extraction; with an invalid winner the users' `winningPoolShare` remains frozen indefinitely unless the original resolver calls `tooEarly()` before first claim (external rescue not guaranteed).

## Before / after state (PoC)

`forge test --fork-url https://arb1.arbitrum.io/rpc --match-path test/RainClosePool.t.sol -vv` at block `535479595`:

### Scenario 1 — live pool `0x0000ee...`, early close + chosen winner 3

1. Attacker starts with `1,000.000000 USDT`. Approves pool and calls `enterOption(3, 3.000000 USDT)`.
   - Pool `allFunds`: `10.000000 -> 13.000000 USDT` (`13,000,000` raw).
   - `totalVotes[3]`: `10,000,000 -> 25,045,949`; attacker `userVotes[3] = 15,045,949` (~60.08%).
   - Pool USDT balance: `11.000000 -> 14.000000`.
2. Attacker calls `closePool(3)` at `block.timestamp = 1797889263`, which is before original `endTime = 1863561600`.
   - `poolFinalized = true`, `winner = proposedWinner = 3`.
   - `resolutionProposer = 0x...A11cE` (attacker).
   - `resolverBond = 10,000,000` raw (`10.000000 USDT`, minimum clamp since `allFunds/1000 = 0.013 USDT`).
   - Pool balance `14.000000 -> 24.000000 USDT` (attacker's 10 USDT bond escrowed).
   - Fees computed: `winningPoolShare = 12.350000`, `platformShare = 0.325000`, `liquidityShare = 0.156000`, `creatorShare = 0.130000`, `resolverShare = 0.013000`, implied `closingShare = 0.026000` (0.2%).
3. `vm.warp(block.timestamp + DISPUTE_WINDOW + 2)`; attacker calls `claim()`.
   - Attacker receives: bond refund `10.000000` (net zero vs posted bond) + `resolverShare 0.013000` + `closingShare 0.026000` + reward `15,045,949 * 12,350,000 / 25,045,949 = 7,419,062` raw (`7.419062 USDT`).
   - **Net attacker USDT profit = `4,458,062` raw = `4.458062 USDT`** over the `1,000.000000` starting balance (spent `3.000000` on votes; got `7.458062` in fees+reward).
   - Pool USDT balance after claim = `5.086938 USDT` (liquidity share + remaining protocol/stranded accounting).

### Scenario 2 — ended pool `0x729b...`, invalid winner 999 freezes `winningPoolShare`

1. Attacker starts with `200.000000 USDT`; approves pool and calls `closePool(999)` where `numberOfOptions = 4`.
   - No revert: `winner = proposedWinner = 999`.
   - `resolverBond = 10,000,000` raw (`10.000000 USDT`).
   - `resolverShare = 397,649` raw (`0.397649 USDT`), `winningPoolShare = 377,767,503` raw (`377.767503 USDT`).
2. Warp `DISPUTE_WINDOW + 2`; attacker calls `claim()`.
   - `_calculateAndDistributeFees` distributes `platformShare 9.941249` and `creatorShare 3.976499` (plus swap/burn/referrer paths), leaving `liquidityShare 4.771799` + `winningPoolShare 377.767503` in the pool.
   - Attacker receives `10.000000` bond refund + `0.397649` resolver share + `0.795299` closing share = `11.192948 USDT`; **net profit = `1.192948 USDT`** (0.3% of `allFunds`).
   - Pool USDT balance: `398.649998 -> 382.539302` (exactly `377.767503 + 4.771799`).
   - `totalVotes[999] == 0`, so every ordinary voter on options 1–4 gets `reward = 0` and reverts `IneligibleToClaim` (unless they are the resolutionProposer). `377.767503 USDT` (95% of `allFunds`) is frozen; only LPs can recover their pro-rata `liquidityShare` (`4.771799 USDT`) via `claim()`.

## Aggregate exposure at the pinned block (`535479595`)

`evidence/aggregate_pools_pin.json` (open pools among all 2,852 enumerated; balances read via Multicall3 at pin):

- **1 live non-AI `closePool(uint256)` pool:** `0x0000ee...` — `11.000000 USDT` balance (`allFunds 10.000000`).
- **52 ended non-AI `closePool(uint256)` pools** across both factories (11 v1 + 41 v2):
  - `1,117.839998 USDT` (`1,117,839,998` raw) across USDT pools.
  - `4,957,585.895926 RAIN` (`4,957,585,895,925,878,418,338,602` raw) across RAIN pools.
  - `100` raw of `0x007724b8c1e5261a7d3d59616060aac4d2b5c0d4` (non-usable/dust token).
  - Top pools by balance: `0x373294...` 4,628,205.58 RAIN; `0xa6fd82...` 321,137.63 RAIN; `0x3b8aab...` 6,869.69 RAIN; `0x729bF9...` 398.649998 USDT; `0x5969e2...` 199.000000 USDT; `0xa7e262...` 51.000000 USDT.
  - At ~0.95 × `allFunds` winning share, roughly **1,060 USDT + ~4.7M RAIN** of voter principal is freezable by calling `closePool(999)` on each pool (with a 10 USDT bond each, refunded if no dispute, forfeited per pool if disputed).
- All 219 open pools total `9,172.427119 USDT` + `4,958,799.895926 RAIN` + 100 raw other at pin; other open pools use old facets (no `closePool(uint256)` selector) and are not affected by this specific entry point.
- Rain `Reservoir` (`0x3783c98C39c48750D92A7086D3EacBD231EF26b5`) USDT balance is `0` at pin; no protocol treasury backstop exists to compensate frozen users.

## Economics / risk

- **Live-pool early-close path:** cost to attacker = `3 USDT` for votes (can be smaller if targeting a cheaper option / existing price), plus `10 USDT` bond refunded in the no-dispute path. Net = **+4.458062 USDT** (for the pinned state and option 3) with zero dispute. Risk: a single participant disputes within `DISPUTE_WINDOW = 7200 s`; then attacker loses the `10 USDT` bond and receives nothing (unless the resolved winner happens to match the proposal). Since options 1/2 hold 5/4 USDT and have voters, a rational active participant should dispute; extraction therefore depends on the pool being passive/abandoned or the attacker being able to front-run resolution before anyone notices. That conditionality is why confidence is **MEDIUM**, not HIGH.
- **Ended-pool invalid-winner path:** deterministic freeze for every pool where no participant disputes within 2h; attacker gains `0.3%` of `allFunds` (`1.192948 USDT` on `0x729b`), risk `10 USDT` bond if disputed. Even if every attacker is disputed, the griefing/freeze capability exists whenever participants are inactive for the 2h window, and the attacker can target the largest ended RAIN pools (~4.63M RAIN); on a pool of that size the fee is ~`0.3% × 864,148 RAIN ≈ 2,592 RAIN` (~$4.3k at the implied ~$0.00165/RAIN) for a 10 USDT bond, making the attack strongly profitable if the pool is abandoned.
- **Same-root bug affects AI pools partially:** `closePool()` (no argument) also checks only `startTime`, so any AI pool can be finalized early by anyone; however it does not let the caller choose the winner (resolver AI chooses), so the direct profit path above is specific to non-AI `closePool(uint256)`. Even there, `proposedWinner = 0` is also accepted and later `claim()` reverts `PoolNotClosed` when `winner == 0`, another freeze vector (zero bond loss if disputed? still lock).

## Fix

In `ResolutionFacet.closePool(uint256)`:

```solidity
if (block.timestamp < ds.endTime) {
    if (msg.sender != ds.poolOwner && msg.sender != ds.resolver) {
        _revert(IRainPool.SaleStillLive.selector);
    }
}
if (proposedWinner == 0 || proposedWinner > ds.numberOfOptions) {
    _revert(IRainPool.InvalidOption.selector);
}
```

Apply the same `endTime` check to `closePool()` and mirror the diff to every deployed earlier facet family (v1 `0xfcc858...`, v2 `0x50B531...`, `0x61b09c...`, `0x17182c...`). For already-closed/stranded pools, add a resolver-only recovery (`tooEarly()` reset + normal `chooseWinner`) and document/execute it before users are permanently locked.

## Reproduction

```bash
cd [local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_14/work/rain/fuzz
forge test --fork-url https://arb1.arbitrum.io/rpc --match-path test/RainClosePool.t.sol -vv
```

Expected: both tests pass; logs show live-pool attacker profit `4,458,062` raw USDT and ended-pool profit `1,192,948` raw USDT plus `winningPoolShare = 377,767,503` frozen. Pinned block is embedded in `setUp()` (`vm.createSelectFork("https://arb1.arbitrum.io/rpc", 535479595)`); no mainnet writes.
