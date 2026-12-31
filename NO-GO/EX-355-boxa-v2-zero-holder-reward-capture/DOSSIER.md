# Boxa V2 — dust holder captures pending holder rewards that should go to buyback (zero-holder pools)

- **Protocol:** Boxa V2 (BoxaUniHookV2 / BoxaUniLauncherV4)
- **Category / track:** Launchpad — `prediction-launchpad`
- **Chain:** Elysium (chainId `99901`)
- **Pinned block:** `32783000` (`0x517c78346e7190a307ac657b965951b50d2bab6954a97417977c9bb2a615e388`)
- **Status:** EXTRACTABLE (code path proven on the deployed contracts at the pinned block; low current materiality, scalable with fee accrual)

## Addresses

| Role | Address |
|---|---|
| Hook (`BoxaUniHookV2`) | `0x5125Be1752dE3c7dC16D68Fa10b2D6236697eAeC` (codehash `0x47aec2855e286fc715f90e7c1f0f86120abc82cedabc4bcd012a78e5d24fa1e2`, 17,855 bytes) |
| Launcher (`BoxaUniLauncherV4`) | `0x5999C897033a2425aAc81aB2a2DE85e5c6350194` (codehash `0x563b6d9e4802f7acdb0040f5239063cf6ed1595537bddbc703c97d8739650664`, 17,520 bytes) |
| Official Uniswap v4 PoolManager | `0xE2e105d3F7209A9DA11f83cCf3E7398a753823F1` |

### Current zero-holder pools with pending native rewards

| Symbol | Token | PoolId | Pending before (wei) | `earningSupply` | Buy-in (wei) | Claim received (wei) | Net before gas (wei) |
|---|---|---|---:|---:|---:|---:|---:|
| CHUTORO | `0xfE00d1B15c57E5Fb79e2cdBFBb2d626D83694e69` | `0xdfc6125c176907979989e97f72e01e75ef637d0fded696980f84c3c9a2fb0c6b` | 4,410,000,000,000,000 | 0 | 100,000,000,000 | 4,410,000,449,999,999 | +4,409,900,449,999,999 |
| NONONO | `0x19240df9BC1772D11239397d4F59BD33AeA0ca39` | `0x9f7a84d178ce2f4746a310e5fcd29de4e73cbad1befc3992f544cee18c254f82` | 178,200,000,000,000 | 0 | 100,000,000,000 | 178,199,999,999,999 | +178,099,999,999,999 |
| AMU | `0x9a466bBCC0338B69C65Bde42CA7D4dc6F8585120` | `0x223562ae5a2d9e3f1818633f078cf55cdc37ad3d069208b70638fd604006fff5` | 22,275,000,000,000 | 0 | 100,000,000,000 | 22,274,999,999,999 | +22,174,999,999,999 |

**Total:** pending before `4,610,475,000,000,000` wei (0.004610475 HYPE); spent `300,000,000,000` wei; claimed `4,610,475,449,999,997` wei; **net +4,610,175,449,999,997 wei (0.00461017545 HYPE) before gas**.

## Bug

`BoxaUniHookV2` accrues the holders' share of pool fees in `pendingHolderRewards(poolId)`. `releaseHolderRewards(poolId)` distributes that balance to the token's holders when `earningSupply > 0`; when there are no holders (`earningSupply == 0`), the documented fallback is to redirect the holders' share to the pool's buyback budget. The launch token `BoxaToken.distribute()` credits holders pro-rata by token balance at release time, and the hook's transient guard (which blocks claiming while the Uniswap v4 PoolManager is unlocked) only prevents transient token ownership inside an unlock. It does not prevent a real, settled dust purchase.

An unprivileged caller can therefore make themselves the sole earning holder of a zero-holder pool at negligible cost. For a 1e11 wei native buy, the attacker receives ~3.257e18 raw tokens (about 3.26 tokens). Calling `releaseHolderRewards(poolId)` then credits the attacker with the entire pending holder balance (plus the holder share of the dust buy's fee), and `claimRewards(token, attacker)` pays it out in native HYPE. The pending balance that would have gone to buyback is intercepted. The observed minimum holding threshold is between 3.26e16 raw tokens (1e9 wei buy, no credit) and 3.26e18 raw tokens (1e11 wei buy, full credit), so dust eligibility costs far less than the pending balance on any pool with >1e11 wei pending.

This is a post-fix bypass of the audited high issue: it uses genuinely purchased tokens held across transactions, not PoolManager reserves temporarily held during an unlock.

## Exploit path

1. Read `pendingHolderRewards(poolId)` and `token.earningSupply()` for a Boxa V2 pool. Select a pool with `earningSupply == 0` and pending > dust cost. Current zero-holder pools are CHUTORO, NONONO, and AMU.
2. **Tx 1:** swap a dust amount of native HYPE (the harness uses `100,000,000,000` wei) through the official Uniswap v4 PoolManager with the pool's PoolKey (`currency0 = address(0)`, `currency1 = token`, `fee = 0`, `tickSpacing = 200`, `hooks = 0x5125...`) to buy the token. Settle the HYPE and take the tokens. After settlement the attacker is the only holder and `earningSupply` equals their token balance.
3. **Tx 2:** call `BoxaUniHookV2.releaseHolderRewards(poolId)`. The hook calls `token.distribute(pending + dust-buy holder fee)`, setting the holder reward credit to the attacker's sole-holder balance, and clears the pool's pending holder rewards to zero.
4. Call `BoxaUniHookV2.claimRewards(token, attacker)` (can be in the same transaction as step 3 once the dust swap is settled in a prior transaction). The hook calls `token.withdraw(attacker)`, then `PoolManager.unlock` / `burn` / `take` pays the native reward to the attacker. With the current token contract, the dust buy and the release must not be inside the same call frame (`distribute` returns status `2` and credits nothing if the swap and release are combined in one call); separate transactions work and are what the PoC uses.

The attacker keeps the dust tokens; no sale or flash loan is needed. The pending balance is public, the calls are permissionless, and no role or allowlist is required.

## Before / after (pinned block 32783000)

CHUTORO (largest pool):
- Before: `earningSupply = 0`; `pendingHolderRewards = 4,410,000,000,000,000`; buyback budget = `8,064,000,000,000,000`.
- Attacker spends `100,000,000,000` wei and receives `3,257,095,007,756,402,766` raw tokens.
- After release: pending = `0`; buyback = `8,064,000,180,000,000` (+180,000,000 wei, the new dust swap's buyback share; the 4.41e15 pending did not go to buyback).
- Attacker claim receipt: `4,410,000,449,999,999` wei; net after buy: `+4,409,900,449,999,999` wei.

NONONO: pending `178,200,000,000,000` → `0`; claim receipt `178,199,999,999,999`; net `+178,099,999,999,999` wei.

AMU: pending `22,275,000,000,000` → `0`; claim receipt `22,274,999,999,999`; net `+22,174,999,999,999` wei.

State values were read with raw hook selectors `0xa9f9795b(bytes32)` (pending), `0x13d142f3(bytes32)` (buyback), `0xee460e24` (permissionless `processBuyback`), and token selectors `0xdc95029c` (`earningSupply`), `0x91c05b0b` (`distribute`). Token/hook balances and receipts reconcile to the wei.

## Economics

- Gross pending intercepted: `4,610,475,000,000,000` wei.
- Dust cost: `3 × 100,000,000,000 = 300,000,000,000` wei.
- Claim receipts: `4,610,475,449,999,997` wei (pending plus `450,000,000` wei holder share less `3` wei rounding).
- **Net before gas: `4,610,175,449,999,997` wei ≈ 0.004610 HYPE.**
- Gas: measured on the same contracts at a nearby block, a dust buy used ≈202,950 gas and release+claim used ≈150,916 gas. At the observed Elysium gas price of `0.5001 gwei`, one pool costs ≈`0.000177` HYPE, so three pools cost ≈`0.00053` HYPE. **Net after gas ≈ `0.00408` HYPE** — positive by roughly 23× the gas cost.
- Risks: the attack requires a pool with `earningSupply == 0` (no real holders) and non-zero pending rewards; current aggregate pending across the three pools is small (~0.0046 HYPE), but every fee accrual on a zero-holder pool increases the prize, and the dust cost is fixed. There is no lockup, oracle, or capital-at-risk requirement.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_46/work/boxa-v2/poc/`
  - `src/BoxaDustCapture.sol` — dust buy via the real PoolManager and `releaseHolderRewards`→`claimRewards`.
  - `test/BoxaDustCapture.t.sol` — forks Elysium at block `32783000`, reads deployed hook/token state, executes the attack for all three pools.
- Run from the `poc/` directory: `forge test --match-path test/BoxaDustCapture.t.sol -vv`
- Result: PASS at block `32783000` (gas 2,195,615 on the local fork harness; full log at `work/boxa-v2/evidence/poc_test.log`).
- Captured state: `work/boxa-v2/evidence/zero_holder_pools.json`.
- Pool launches (for lineage): CHUTORO `0x24b7611a95d7fdd56f405c29945cf1cb41bfe73db7420719d4da26beb9442c49` (block 4,780,059); NONONO `0x62a693c9eac5f4a2bb0e4fbf5081fce8e66403b258d703377045646733e2201b` (block 5,377,537); AMU `0x3c02d29e81d709eac65500150fe979b902e310a432d685ffb88bd2d847b14f9d` (block 9,950,447).

## Notes / non-findings checked

- The audited high issue (transient PoolManager reserve capture while unlocked) is fixed: `releaseHolderRewards`/`claimRewards` check the PoolManager's unlock transient slot and the token's transient guard; direct calls during an unlock revert or credit zero. This finding does not rely on that path.
- Existing-holder pools (e.g., E, LLM, UNBOX) have large `earningSupply` relative to pending; taking a majority share would require buying a large fraction of circulating tokens and paying round-trip fees, so it is not currently profitable.
- The buyback catch-up issue described in the audit's Pending low requires a large buyback budget and long-held price move; live budgets are small (CHUTORO 0.008064 HYPE, LLM ~24.29 BOXA, UNBOX ~1,532.56 BOXA), so it is not economically realizable at current state.
- Admin/owner upgrade paths, quote-asset allowlist actions and treasury actions are privileged and excluded from this finding.
