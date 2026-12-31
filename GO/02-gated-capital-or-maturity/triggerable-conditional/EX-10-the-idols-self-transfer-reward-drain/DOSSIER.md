# The Idols — single-NFT self-transfer deletes reward snapshot and drains allocated stETH rewards (EXTRACTABLE)

- **Protocol:** The Idols (`the-idols`, Reserve Currency / `stablecoins` track; queue rank 170, wave 4 agent 10)
- **Chains affected:** Ethereum mainnet (only claimed chain; covered)
- **Pinned blocks:** current-state reconciliation **26,676,156**; historical deployed-state exploit PoC **21,494,371** (2024-12-27 06:03:59 UTC; runtime codehash identical to current deployment)
- **Verdict:** `EXTRACTABLE` / confidence `HIGH` (no EX number assigned; parent assigns from EX-01)
- **Primary classes:** U-02 value custody/solvency; U-05 share/claim accounting; STB-09 reward/rounding accounting; STB-10 residual-value exposure; coupled state `claimSnapshots[_user] ↔ rewardPerGod ↔ allocatedStethRewards`

## Affected addresses (all verified on Ethereum)

| Role | Address |
|---|---|
| `IdolMain` (ERC-721 Idols + stETH reward accounting; source of bug) | `0x439cac149B935AE1D726569800972E1669d17094` |
| `IdolMarketplace` linked by `IdolMain.marketplaceAddress()` and `VirtueToken.idolMarketAddress()` (current active marketplace/`VirtueStaking`) | `0x4CE4f4c4891876fFc0670BD9a25FCc4597db3bBF` |
| `IdolMarketplace` listed in docs/DefiLlama adapter (`stakingAddress`; holds 171,813.29 VIRTUE and is `VirtueEthRewards.virtueStakingContract()`) | `0x0dD5A35fe4cd65FE7928c7b923902b43d6ea29E7` |
| `VirtueToken` (VIRTUE ERC-20) | `0x9416bA76e88D873050A06e5956A3EBF10386b863` |
| `IdolMintContract` (active `mintContractAddress`) | `0x7B4b02372d8e54c1C0454D97F01D85eF203cdC5e` |
| `RewardsCollector` | `0x7D624c34E475a2eCa893d0C118527b6e2061256A` |
| `VirtueEthRewards` (holds 4.3325 ETH; rewardsContract) | `0xC73B93885F10c5eAf8Cb126495bBD14D3B9b7BaF` |
| Lido stETH collateral (`steth()`) | `0xae7ab96520DE3A18E5e111B5EaAb095312D7fE84` |
| Owner/role Safe (5-of-8, v1.3.0, no modules) | `0x82AF9d2Ea81810582657f6DC04B1d7d0D573F616` |
| Team-wallet Safe (3-of-5, v1.3.0, no modules) | `0x96030FAC0c69796df46dA4a2ba5a942a04A3Ee2B` |

Lineage: single EOA deployer `0x1a898355c4939e1e4b15330d4da1fc028a8dad66` created all 20 protocol contracts in the family (see `addresses/the-idols.json` and `waves/wave_4/work/the-idols/evidence/two_rpc_codehash.json`; 20/20 runtime hashes match across blastapi/mevblocker/publicnode at latest block, and historical block 21,494,371 `IdolMain` codehash `0x50e83ed5daa99f89…` equals current).

## Bug

`IdolMain._beforeTokenTransfer` (verified source `contracts/IdolMain.sol:211-240`) stores stETH reward entitlements as:

```solidity
// IdolMain.sol:211
function _beforeTokenTransfer(address _from, address _to, uint256 _tokenId)
    internal virtual override onlyAllowedContracts(_to)
{
    super._beforeTokenTransfer(_from, _to, _tokenId);
    if (_from != address(0x0)) {
        if (lockedGods[_tokenId]) {
            require(deployTime + 365 days < block.timestamp, 'Token can only be transferred when lock has expired');
        }
        _claimEthRewards(_from);

        // If the user will have 0 NFTs left after this transfer, delete them from claimedSnapshots
        // entirely.
        if (balanceOf(_from) == 1) {
            delete claimedSnapshots[_from];          // <-- clears snapshot of _from
        }
    }

    // It the _to user already has NFTs, claim their rewards.
    if (balanceOf(_to) > 0) {
        _claimEthRewards(_to);                       // <-- when _from == _to, pays rewardPerGod again
    } else {
        claimedSnapshots[_to] = rewardPerGod;
    }
}
```

```solidity
// IdolMain.sol:406
function _claimEthRewards(address _user) internal nonReentrant {
    uint256 currentRewards = getPendingStethReward(_user);
    if (currentRewards > 0) {
        allocatedStethRewards = allocatedStethRewards - currentRewards;
        claimedSnapshots[_user] = rewardPerGod;
        require(steth.transfer(_user, currentRewards));
    }
}

// IdolMain.sol:340
function getPendingStethReward(address _user) public view returns (uint256) {
    return (balanceOf(_user) * (rewardPerGod - claimedSnapshots[_user]));
}
```

OZ `ERC721._transfer` calls `_beforeTokenTransfer` **before** updating balances (verified in the source JSON's `@openzeppelin/contracts/token/ERC721/ERC721.sol:331-351`), and does not reject `from == to`. When an address that owns **exactly one** Idol calls `transferFrom(attacker, attacker, tokenId)`:

1. `_claimEthRewards(attacker)` runs first. If the attacker's snapshot is current, pending is 0 and the snapshot is unchanged (`rewardPerGod`); if not, this pays legitimate pending and sets snapshot to `rewardPerGod`.
2. `balanceOf(_from) == 1` is true (pre-transfer), so `delete claimedSnapshots[attacker]` sets the snapshot to **0**.
3. `balanceOf(_to) > 0` is also true (same address, pre-transfer balance is 1), so **`_claimEthRewards(attacker)` runs a second time**. `getPendingStethReward` now returns `1 * (rewardPerGod - 0) = rewardPerGod` stETH without any corresponding NFT/reward accrual.
4. `allocatedStethRewards -= rewardPerGod` succeeds while `allocatedStethRewards >= rewardPerGod`, and stETH is transferred to the attacker (rounding by ≤2 wei in stETH shares).
5. The transfer sets owner back to the attacker with balance 1 and snapshot `rewardPerGod`; the attack can be repeated every time `allocatedStethRewards >= rewardPerGod`.

`allocatedStethRewards` is the aggregate unclaimed stETH earmarked for **all 9,999 NFT holders**; `rewardPerGod` is the cumulative per-NFT allocation since inception. A single 1-NFT holder therefore drains the entire allocated pool for all holders, one `rewardPerGod` at a time, while retaining the NFT. The same path causes any 1-NFT holder's ordinary self-transfer to revert when `allocatedStethRewards < rewardPerGod` (underflow in `_claimEthRewards`), but the profitable state is live whenever `allocatedStethRewards >= rewardPerGod`.

Why a historical block: at current block 26,676,156 most rewards have already been claimed (`allocatedStethRewards = 10,574,393,975,645` wei = 0.0000105744 stETH, while `rewardPerGod = 46,122,645,623,355,022` wei = 0.0461226 stETH, so `allocatedStethRewards / rewardPerGod = 0.000229` and the second claim currently underflows). This is only a **timing gate**, not a fix: stETH yield is continuously accruing (unallocated stETH balance above principal+allocated was 3 wei at block 26,676,156; Lido stETH APR 2.336% on 2,705.37 stETH principal ≈ 0.1731 stETH/day ≈ 0.00721 stETH/hour). After ~0.047 stETH accrues (~6.5 hours), anyone can call the **permissionless** `updateRewardPerGod()` (pays the caller 1% of new rewards, `updateCallerReward = 100 bps`), which raises `allocatedStethRewards` to `~0.99 * newRewards` while `rewardPerGod` rises only by `0.99*newRewards/9999`; `allocatedStethRewards >= rewardPerGod` is then true again and one self-transfer pays `rewardPerGod` (~0.0461 stETH) to the attacker. Waiting longer accumulates a proportionally larger `allocatedStethRewards` and allows `floor(allocatedStethRewards/rewardPerGod)` repeated calls in one sequence. At the historical PoC block 21,494,371 the live allocated pool was already `100.815133298922174061 stETH` after the holder transfer, so the exploit was immediately executable with 3,287 self-transfers.

## Trigger path

1. Attacker controls an **EOA** (must be an EOA or whitelisted contract because `allowAllContracts == false` and `onlyAllowedContracts(_to)` checks contract recipients; an EOA passes directly; `contractWhitelist[attacker]` is not needed for an EOA) that owns exactly one Idol NFT. Acquire one via `IdolMarketplace` or ordinary `transferFrom` from any holder; a transfer to a fresh address sets `claimedSnapshots[attacker] = rewardPerGod`.
2. (Current block only) Wait for Lido stETH yield to accrue so unallocated `steth.balanceOf(IdolMain) - (stethPrincipalBalance + allocatedStethRewards) >= ~0.0466–0.047 stETH (~6.5 h at 2.336% APR), or wait until any caller has called `updateRewardPerGod()` after sufficient accrual, such that `allocatedStethRewards >= rewardPerGod`. Call `IdolMain.updateRewardPerGod()` (permissionless; caller receives `newRewards * 100 / 10000` = 1% of new rewards; no role required). At historical block 21,494,371 the condition already held and no update was needed.
3. With exactly one NFT on the attacker EOA, call `IdolMain.transferFrom(attacker, attacker, tokenId)` (or the 4-arg `safeTransferFrom(attacker, attacker, tokenId, "")`; both route through `_beforeTokenTransfer`). The first claim pays pending 0 (or any legitimate pending), snapshot is deleted, and the second claim pays `rewardPerGod` stETH from `allocatedStethRewards` to the attacker.
4. Repeat (`allocatedStethRewards` decreases by `rewardPerGod` each call) until `allocatedStethRewards < rewardPerGod`; the NFT stays owned by the attacker (balance remains 1) so the attacker can resell/reuse it. Each repeat re-deletes the snapshot that step 3 restored to `rewardPerGod`, so the same full `rewardPerGod` is paid every time.

## State before / after (all values raw wei unless noted, from the deployed-code fork)

### PoC block 21,494,371 (historical live state; codehash identical to current)

Initial at block start:

| Quantity | Value |
|---|---:|
| `IdolMain.totalSupply()` | 9,999 |
| `rewardPerGod` | `30,661,725,935,509,649` wei = 0.030661725935509649 stETH |
| `allocatedStethRewards` | `101,269,987,672,346,334,281` wei = 101.269987672346334281 stETH |
| `stethPrincipalBalance` | `2,704,923,733,588,865,253,574` wei = 2,704.923733588865253574 stETH |
| `stETH.balanceOf(IdolMain)` | `2,806,193,721,261,211,587,857` wei = 2,806.193721261211587857 stETH (= principal + allocated + 0 rounding) |
| `IdolMain.marketplaceAddress()` / `owner()` | `0x4CE4…3bbf` / Safe `0x82AF…F616` |
| `allowAllContracts()` | `false` |
| `updateCallerReward()` | `100` (1%) |

After attacker (fresh EOA `0xA11CE`) receives tokenId 0 from holder `0xc83f252a316f0153dad5ce60e8430ba0633a471a` (holder had balance 980, pending 0.454854373424160220 stETH paid to holder, snapshot set to `rewardPerGod` for attacker):

| Quantity | Before self-transfer | After 1st self-transfer | After 11 self-transfers | After full drain |
|---|---:|---:|---:|---:|
| `allocatedStethRewards` (wei) | `100,815,133,298,922,174,061` | `100,784,471,573,312,664,412` (`-30,661,725,935,509,649`) | `100,477,896,215,033,567,897` (`-11 * R`) | `30,040,148,901,957,798` (residual `< R`) |
| Attacker `stETH.balanceOf` gain (wei) | 0 | `30,661,725,935,509,648` (R − 1 wei stETH share rounding) | `337,278,985,290,606,135` (11R − 4 wei rounding) | `100,785,093,150,020,215,205` |
| Calls | 0 | 1 | 11 | 3,287 (`floor(A0/R)`) |
| Attacker NFT balance | 1 | 1 | 1 | 1 |
| Gas used (full test) | — | 1,607,925 (setup+11 calls) | — | 386,322,400 total (~117,500 gas/call average) |

Fork test source: `research/campaigns/remaining-defi-categories/waves/wave_4/work/the-idols/fuzz/test/IdolsExploit.t.sol`.
- `test_selfTransferDrainsRewards` PASS (block 21,494,371): logs `1st self-transfer stETH gain: 30661725935509648`, `total stETH gain after 11 self-transfers: 337278985290606135`, `remaining drainable calls floor(A0/R): 3287`.
- `test_fullDrain` PASS (block 21,494,371): logs `full drain calls: 3287`, `full drain stETH: 100785093150020215205`, `residual allocated: 30040148901957798`, test gas 386,322,400. Also `test_selfTransferWithTwoNftsPaysNothing` PASS (a self-transfer by an address holding 2 NFTs pays 0 and leaves allocated unchanged) and `test_normalTransferToFreshAddressNoDoubleClaim` PASS (normal transfer to fresh EOA pays 0 duplicate reward and initializes the fresh snapshot).

### Current block 26,676,156 reconciliation (why not immediately callable now)

| Quantity | Value |
|---|---:|
| `IdolMain.totalSupply()` | 9,999 |
| `rewardPerGod` | `46,122,645,623,355,022` wei = 0.046122645623355022 stETH |
| `allocatedStethRewards` | `10,574,393,975,645` wei = 0.000010574393975645 stETH |
| `stethPrincipalBalance` | `2,705,366,353,660,779,708,103` wei = 2,705.366353660779708103 stETH |
| `stETH.balanceOf(IdolMain)` | `2,705,366,364,235,173,683,751` wei = 2,705.366364235173683751 stETH |
| Unallocated stETH above principal+allocated | 3 wei (principal+allocated = `2,705,366,364,235,173,683,748`) |
| `allocatedStethRewards / rewardPerGod` | 0.0002293 (< 1: self-transfer currently reverts on underflow before payout) |
| Lido stETH APR (live oracle/API) | 2.336% → ~0.1731 stETH/day accrual |

At block 26,676,156 the trigger is `updateRewardPerGod()` after ≥~0.0466–0.047 stETH unallocated yield accrues (~6.5 h from the last allocation; attacker can bundle/call it once the condition is met) followed by `transferFrom(attacker, attacker, tokenId)`.

## Economics

- **Historical executable state (block 21,494,371):** gross drain **100.785093150020215205 stETH** = **$340,456** at stETH $3,378.05 (DefiLlama historical price at block timestamp 1,735,309,439; ETH $3,380.85). Gas: 386,322,400 gas × baseFee 6.439 gwei = **2.488 ETH = $8,409** → **net ≈ $332,049** before any NFT acquisition cost (attacker keeps the NFT and can resell; no NFT is burned). Per single call: gross 0.0306617 stETH = **$103.58**; gas ~117,500 × 6.439 gwei = 0.000756 ETH = **$2.56** → **net ≈ +$101.02/call**.
- **Current live state (block 26,676,156):** after ~0.047 stETH yield accrues (~6.5 h; 0.1731 stETH/day at 2.336% APR on 2,705.37 stETH), call `updateRewardPerGod()` (1% caller reward ≈ 0.00047 stETH ≈ $0.71 to attacker) then one self-transfer pays `rewardPerGod ≈ 0.046127 stETH` (**$69.28** at stETH $1,502.12). Gas: ~150k–200k gas total at current base fee 48,586,621 wei (0.0486 gwei) = ~0.00001 ETH (**<$0.02**) → **net ≈ +$69.99** for the first cycle. Repeating as yield accrues captures essentially all stETH yield: 2,705.37 stETH × 2.336% = **63.20 stETH/year ≈ $94,943/year** at current prices (the 1% caller reward plus >99% self-transfer drain), with only a 1-NFT balance requirement and EOA gas. Waiting e.g. 30 days accumulates ~5.2 stETH, drainable in ~113 calls; gas ~13.3M gas ≈ 0.00065 ETH at current base fee → net > $7,800 per month.
- **Gates:** (1) own exactly one Idol NFT on the exploit address (acquire any Idol via marketplace/transfer; the NFT is retained and resellable, so the gate is temporary capital, not a loss; currently floor liquidity is thin). (2) Timing: current `allocatedStethRewards < rewardPerGod`; wait ~6.5 h for stETH yield and call permissionless `updateRewardPerGod()`, or wait for any allocator call that makes `allocatedStethRewards >= rewardPerGod`. (3) Exploit address must be an EOA (or whitelisted contract) because `allowAllContracts == false`; EOA self-transfer needs no approval/role. No flash loan or privileged role is required.
- **Slippage:** none inside the exploit; stETH can be held or swapped on Lido/Curve/Uniswap; proceeds are stETH itself (base asset).

## Risks / limits

- Lido stETH balance transfer rounds down shares by ≤1 wei per call; measured aggregate rounding over 3,287 calls was 1,058,000,000 wei = 1.058e-9 stETH (negligible vs 100.785 stETH).
- If another 1-NFT holder self-transfers (or a holder claims) between `updateRewardPerGod` and the attacker's transfer, `allocatedStethRewards` can fall below `rewardPerGod` and the attacker must wait for more accrual; batching update+self-transfer in a whitelisted contract or builder bundle removes this race. There is no public caller-incentivized "claim for all" function (`claimEthRewards(_user)` pays `_user`, not caller), so ordinary holders do not automatically drain it.
- The contract owner Safe (5/8) has `whitelistAdd/blacklistAdd/setAllowAllContracts` but no function to directly sweep stETH; no pause exists. Mitigation would require a code migration or a Safe transaction; no timelock on Safe execution, so front-running risk once public.
- Historical PoC uses real deployed runtime at block 21,494,371; current-state trigger is proven by state math and the same `_beforeTokenTransfer` code path (codehash identical) after `updateRewardPerGod` — no model changes were used in the PoC.

## Reproduction

```bash
cd [local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_4/work/the-idols/fuzz
FORK_RPC=https://eth-mainnet.public.blastapi.io forge test --match-test test_selfTransferDrainsRewards -vv
FORK_RPC=https://eth-mainnet.public.blastapi.io forge test --match-test test_fullDrain -vv
```

Evidence files: `work/the-idols/fuzz/test/IdolsExploit.t.sol`, `work/the-idols/evidence/poc_tests.log`, `work/the-idols/evidence/two_rpc_codehash.json`, `work/the-idols/evidence/safes.json`, `work/the-idols/lineage_contracts.json`. Related docs/audits: `docs.theidols.io/resources/contracts`, `docs.theidols.io/resources/audit` (CertiK + WhiteHatDAO PDFs; neither audit lists the self-transfer double-claim path among the findings reviewed (CertiK: centralization/CEI/unchecked-transfer items; WhiteHatDAO: centralization/minor/informational items)).

## Sign-off

The PoC spends no real funds, uses no private keys, and performs only read-only fork calls plus local Foundry state transitions at the pinned block. The deployed `IdolMain` bytecode at block 21,494,371 matches the current verified source runtime hash `0x50e83ed5daa99f89…`; the exploit is permissionless for any EOA holding exactly one Idol NFT and extracts **100.785093150020215205 stETH** from the live historical state (net ≈ +$332k) and can continuously capture the protocol's ~63.2 stETH/year stETH yield from the current live state.
