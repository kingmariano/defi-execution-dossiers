# ZoomSwap — Lottery `multiClaim(uint256[])` duplicate ticketId double-claim drains the lottery's ZM balance

- **Slug:** `zoomswap`
- **Category / track:** Farm / `farm-leverage` (IoTeX yield-farming AMM with Poké-style lottery side game)
- **Chain:** IoTeX (chain id 4689), proven at pinned block **55761766** (`0x352db66`, timestamp 1798018475)
- **Verdict:** **EXTRACTABLE** (confidence HIGH; deterministic pinned-block `eth_call` + `debug_traceCall` proof against the deployed proxy/implementation)
- **PoC reproduction:** `research/campaigns/remaining-defi-categories/waves/wave_17/work/zoomswap/poc/lottery_multiclaim_poc.py` → `work/zoomswap/evidence/poc_lottery_multiclaim.log`
- **Run command:** `cd research/campaigns/remaining-defi-categories/waves/wave_17/work/zoomswap/poc && python3 lottery_multiclaim_poc.py`
- **Note:** A Foundry fork test (`work/zoomswap/fuzz/test/LotteryDupClaim.t.sol`) is included but could not execute against IoTeX babel RPC: Foundry calls `eth_getTransactionCount` with an EIP-1898 blockHash object and IoTeX returns `failed to unmarshal height … hex string without 0x prefix` (see `evidence/forge_fork.log`). The direct pinned-block `eth_call`/`debug_traceCall` proof runs the deployed bytecode/state and is the recorded PoC.

## Addresses (IoTeX mainnet, chain id 4689)

| Role | Address |
|---|---|
| Lottery proxy (active) | `0x743eAE3D00CA22d62276D245689f8a11257265a7` |
| Lottery implementation (EIP-1967 slot `0x3608…` = `0xa68d79…`) | `0xa68d79fa5a3eb754e037cb70d39a082fdda080bc` |
| Lottery ticket NFT (ERC721, owner = lottery proxy) | `0x68f4a9DC347a4325f15de0827591490AdD811b9a` |
| Reward token ZM (ZoomSwapV2, 18 dec) | `0xf87aED04889a1dd0159d9C22B0D57b345Ab16dDD` |
| Example unclaimed winning-ticket owner (ticket 527) | `0xe8D5cD1758dA2ee26FbD7b4806d03bF06e8837DE` (plain EOA, code size 0) |
| Lottery admin EOA (`adminAddress()`) | `0xD67beC1aEDbC2bFE76165610c9d73De24B5fdf7B` |
| Lottery owner EOA (`owner()`, proxy) | `0xF1Fec77184fbB12E15Ae1c554c23B286f6fFF0Bc` |

Source lineage: the lottery is a PancakeSwap/Goose-style 4-number lottery (`buy`, `multiBuy`, `drawing`, `reset`, `claimReward`, `multiClaim`, `claimInfo` mapping on the ticket NFT). The implementation at `0xa68d79...` is unverified on IoTeXScan but matched by selector/behaviour audit and `goosedefi/goose-contracts` `Lottery.sol` + `LotteryNFT.sol` (PancakeSwap Lottery fork). The implementation address is stored in the proxy's EIP-1967 slot; proxy `issueIndex()=113`, `drawed()=true`, `drawingPhase()=false`, `adminAddress()` above.

## Bug (root cause)

`multiClaim(uint256[] memory _tickets)` in the lottery implementation:

1. loops over **every array element** `i` without tracking duplicates:
   - `require(msg.sender == lotteryNFT.ownerOf(_tickets[i]), "not from owner")`
   - `require(!lotteryNFT.getClaimStatus(_tickets[i]), "claimed")`
   - `reward = getRewardView(_tickets[i])`
   - `totalReward = reward.add(totalReward)`
2. only **after** the loop calls `lotteryNFT.multiClaimReward(_tickets)`, which sets `claimInfo[tokenId] = true` for each element (idempotent, loop inside NFT too);
3. then `ZM.safeTransfer(msg.sender, totalReward)`.

Because `claimInfo` is written only once after the loop, duplicate entries of the **same** unclaimed winning ticket are all accepted and counted in `totalReward`. The NFT's `claimInfo` ends at `true` once, but the ticket's reward `R` is paid `k` times (`k = len(_tickets)`). A single winner can choose `k` up to `floor(lottery ZM balance / R)` such that the transfer succeeds, or larger and cause a revert (ERC20 transfer exceeds balance). This is exactly the state-coupling gap (`claimInfo[tokenId] ↔ reward paid`) that the State Inconsistency pass flags: status is a per-ticket boolean, while the payout loop derives a sum from a caller-supplied multiset.

The already-deployed helper `claimReward(uint256)` is single-ticket and safe; `multiClaim` is the vulnerable parallel path for the same state.

## Path and state delta (IoTeX, pinned block 55761766)

Reconciled at the pinned block (all reads via `babel-api.mainnet.iotex.io` with `--block 0x352db66`; repeatable with `poc/lottery_multiclaim_poc.py`):

- `issueIndex() = 113`; `drawed() = true`; `drawingPhase() = false`; `totalAmount() = 31,862,861,317,256,487,505` wei (31.86 ZM current round); `totalAddresses()=1`
- `ZM.balanceOf(lottery proxy) = 17,670,029,868,639,837,521` wei = **17,670.029868639837521 ZM**
- Ticket NFT `totalSupply()` on `0x68f4...` = **3,658**
- Full scan of all 3,658 ticket NFTs: **3,148 unclaimed** (`claimInfo=false`), **119 unclaimed tickets with matching ≥ 2 winning numbers**, across **39 distinct owners**; aggregate legitimate unclaimed reward = **6,514.29945247875 ZM**. (Unclaimed winners saved in `evidence/lottery_unclaimed_winners_summary.json`.)
- Chosen proof ticket **#527**:
  - `ownerOf(527) = 0xe8D5cD1758dA2ee26FbD7b4806d03bF06e8837DE` (code size 0 EOA)
  - `claimInfo(527) = false`
  - issue = 0; numbers `(4,5,1,3)` vs winning numbers `(4,5,8,3)` → 3 matches
  - `getRewardView(527) = 440,708,333,331,570,500,000` wei = **440.7083333315705 ZM**
- `multiClaim([527, 527])` from ticket owner succeeds; `debug_traceCall` shows the loop executes twice (two sets of `ownerOf`, `getClaimStatus`, `getLotteryIssueNumber`, `getLotteryNumbers`, `getLotteryAmount`) and the ZM `transfer` to the owner is exactly `58,069,803,920,813,720,000` wei = `2 × 440,708,333,331,570,500,000` wei.
- `multiClaim([527] × 40)` from the owner succeeds via `eth_call` at pinned block (`0x` result); `40 × R = 17,628,333,333,262,820,000,000` wei ≤ contract ZM balance `17,670,029,868,639,837,521` wei.
- `multiClaim([527] × 41)` reverts with `ERC20: transfer amount exceeds balance` (41 × R = 18,069,041,666,594,390,500,000 > balance) — proving the duplicate count is summed, not deduplicated.
- The owner of ticket #2302 (`0xb86692D2C7992065DfFb49126F664cAdCEb51aC5`, plain EOA, unclaimed, reward 176.377117533776430998 ZM) can likewise call with `k=100` (100×R = 17,637.7117533776431 ZM ≤ balance; `k=101` reverts); `eth_estimateGas` for `k=100` is `1,942,588` gas.
- The jackpot ticket #1526 (owner `0xF1Fe...`, 4 matches, reward 434.565623168371733299 ZM) can duplicate `k=40` (17,382.62 ZM). Every unclaimed winner is a ticket owner with the same path.

Attacker transaction path (any of the 39 unclaimed winning-ticket owners):

1. Build `uint256[] ids` containing `k` copies of the winning tokenId (e.g. `527`; `k=40` for max drain).
2. Call `lottery.multiClaim(ids)` from the ticket owner EOA/contract.
3. Loop validates `ownerOf(ids[i]) == msg.sender` and `!claimInfo[ids[i]]` `k` times; `totalReward += getRewardView(ticket)` `k` times; `lotteryNFT.multiClaimReward` sets `claimInfo[ticket]=true`; lottery sends `k × 440.7083333315705 ZM` to the caller.
4. Result: `claimInfo` flips once `false→true`, lottery ZM balance drops `17,628.33 ZM` (99.76% of its ZM) while the caller gains `17,628.33 ZM`. The remaining ~41.7 ZM can be swept by another duplicate call on a smaller unclaimed ticket or claimed normally by other winners.
5. If an attacker does not yet own a ticket, winning-ticket NFTs are freely transferable ERC-721s (and 119 unclaimed winners exist); any holder or transferee can execute the same path. No admin/governance key is needed.

## Economics / gate

- Lottery ZM balance at pin: `17,670.029868639837521 ZM`; maximum one-call extraction with ticket #527: `17,628.33333326282 ZM` (remaining `41.696535377017426 ZM`).
- ZM price at pin from DefiLlama (`iotex:0xf87aed...` historical price timestamp 1798013285): **$0.0015635467365157979/ZM**.
  - Gross max extraction ≈ `17,628.33333326282 × $0.0015635467365157979` = **≈ $27.56**.
  - Entire lottery ZM balance ≈ **$27.63**.
- Gas: IoTeX EIP-1559 `baseFeePerGas = 0xe8d4a51000 = 1e12 wei`; `eth_estimateGas` for `k=40` = `851,084` gas (k=100 = `1,942,588` gas) → gas cost ≈ `0.000851 IOTX` ≈ **$0.0022** at IOTX `$0.00258` (negligible; net profit ≈ $27.56).
- No flash loan, bridging, capital lockup, or price impact needed: only the gas for the claim and ownership of one unclaimed winning ticket (a class of 119 tickets/39 owners at pin; or a ticket bought/transferred OTC). The lottery is currently drawn (`drawed=true`, issue 113), so buying a **new** ticket is blocked (`buy`/`multiBuy` require `!drawed()`), but no privilege is needed for an existing ticket owner; the ticket NFT is transferable.
- Trigger: the lottery's `multiClaim` is callable while drawn, and `claimInfo` is false. All values are directly observable on-chain at a pinned block (`getRewardView`, `claimInfo`, `ownerOf`, `ZM.balanceOf`).

## Reproduction

1. Run the self-contained Python pinned-block reproduction (no transactions; uses `eth_call` and `debug_traceCall`):
```
cd research/campaigns/remaining-defi-categories/waves/wave_17/work/zoomswap/poc
python3 lottery_multiclaim_poc.py
```
Expected key output:
```
pinned_block 55761766
lottery_ZM_balance_wei 17670029868639837598721
ticket 527 owner 0xe8d5cd... claimInfo False reward_wei 440708333331570500000
multiClaim_k40_success True None
multiClaim_k41 execution reverted: ERC20: transfer amount exceeds balance
k2_transfer_amount_wei 881416666663141000000 expected_2x_reward 881416666663141000000 match True
POC_OK
```
2. Supplementary controls (all pinned `eth_call` at block `0x352db66`):
   - `multiClaim([527])` from owner `0xe8D5...` returns `0x` (baseline valid single claim).
   - `multiClaim([527])` from `0x0000...beef` reverts `not from owner`.
   - `multiClaim([527]×41)` from owner reverts `ERC20: transfer amount exceeds balance` (41×440.7083333315705 = 18,069.04166666 ZM > 17,670.02986864 ZM).
   - `debug_traceCall` with `[527,527]` shows two complete iterations (`ownerOf`, `getClaimStatus`, `getLotteryIssueIndex`, `getLotteryNumbers`, `getLotteryAmount` twice), one `multiClaimReward` call, and one ZM transfer of `58,069,803,920,813,720,000` wei = `2×440,708,333,331,570,500,000` wei.
   - `eth_call` executes the deployed proxy/implementation state at pinned block; no transaction is broadcast and no state is modified.
3. Foundry fork harness `work/zoomswap/fuzz/test/LotteryDupClaim.t.sol` compiles but IoTeX babel RPC rejects `eth_getTransactionCount` with an EIP-1898 blockHash object (`failed to unmarshal height ... hex string without 0x prefix`); `evidence/forge_fork.log` records the attempt and is not counted as a pass.

## Risks / assumptions

- The exploit requires the caller to be the owner of an unclaimed winning ticket. That is an unprivileged external actor role (any of 39 owners at pin; NFT is transferable), not admin/owner/governance. The lottery admin (`0xD67b...`) and owner (`0xF1Fe...`) are not required for the bug.
- `drawed()` is true and `buy`/`multiBuy` are blocked, so a brand-new attacker cannot purchase a ticket from the contract today; however, 119 unclaimed winning tickets already exist and are transferable ERC-721s. The same bug applies to any ticket that becomes owned via transfer or any future round if admin resets.
- The result depends on the deployed implementation at `0xa68d79...`; proxy EIP-1967 slot currently points there. If the owner upgrades the proxy to a patched implementation (duplicate check or claim-before-credit), the bug is fixed.
- `ZM.safeTransfer` reverts on insufficient balance (no silent cap in this deployed implementation), so `k` must be chosen ≤ floor(balance/R) per call. At `k=40` for ticket 527 the call succeeds; `k=41` reverts.
- The stated dollar value uses DefiLlama's ZM price at pin (~$0.00156); the thin ZM/WIOX pool would give less on a large instantaneous sale, but the claim itself is a direct transfer of ZM from the lottery contract, so the nominal extraction is exact and any positive ZM market sale makes it net-positive.
- No admin/owner key is compromised; no off-chain component is required.

## Files

- `work/zoomswap/poc/lottery_multiclaim_poc.py` — pinned-block `eth_call`/trace proof.
- `work/zoomswap/evidence/poc_lottery_multiclaim.log` — captured run.
- `work/zoomswap/evidence/poc_trace_k2_pinned.json` — `debug_traceCall` trace showing 2× ZM transfer.
- `work/zoomswap/evidence/unclaimed_winners_keyed.json`, `lottery_unclaimed_winners_summary.json` — all 119 unclaimed winning tickets/39 owners and rewards.
- `work/zoomswap/evidence/deployer_creations.json`, `factory_669_pairs.json`, `smartchef_pools.json` — lineage/full discovery.
- `work/zoomswap/fuzz/test/LotteryDupClaim.t.sol` — Foundry fork harness (Fork RPC incompatibility recorded in `evidence/forge_fork.log`; not counted as passed).
