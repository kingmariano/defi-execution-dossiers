# Super DCA — legacy Unichain gauge duplicate-pool reward capture

- **Protocol:** Super DCA (DCA Tools; primary track `farm-leverage`)
- **Chains:** Unichain (live exploit), Optimism/Base (same legacy gauge code but no mint rights), Arbitrum (DCA token only)
- **Queue rank / wave / agent:** 859 / 18 / 5
- **Verdict:** EXTRACTABLE (no EX number assigned; parent assigns)
- **Confidence:** HIGH (fork PoC against deployed bytecode at pinned block; exact state reconciliation)

## Addresses

- Legacy `SuperDCAGauge` (still DCA token owner): `0xdB5c81D1d9cAB87482372863053455526629BA80` (Unichain, code 17,720 B, verified source, `DEFAULT_ADMIN_ROLE`/`MANAGER_ROLE` = dev EOA `0xC07E...`)
- `SuperDCAToken` DCA: `0xb1599CDE32181f48f89683d3C5Db5C5D2C7C93cc` (same address OP/Base/Unichain/Arbitrum; on Unichain `owner() == 0xdB5c...`)
- Current Unichain gauge (adapter hook): `0x8E89b081498095669007DA306dCd7Ce7cab43A80` (does **not** own DCA; its staking `0xC133...` has 0 staked)
- Canonical legacy-gauge pools (Unichain): `PoolKey(USDC,DCA,0x800000,tickSpacing=10,hooks=0xdB5c)` poolId `0x96d6388a3de74aaa9654faa41052a0dd634d8c50b883793f4c6fa866290a4015`; `PoolKey(address(0),DCA,0x800000,10,0xdB5c)` poolId `0x5643bba67fc1de0dab2f303511feb461b92a66c8fd2c33e7ef225cf92d20dcd5`
- Live trigger/LP contract currently harvesting canonical old-pool donations: `0xD3f93652cCb7660e019754cAF17F8Ef2A5E44dd6` (called by EOA `0x81D60e58601f4647131148D964d5A255BfcE6EfF`; trace `cast run 0xc67ab832...` shows `modifyLiquidity(liquidityDelta=0)` on the old ETH/DCA pool triggering `beforeRemoveLiquidity` → DCA mint 0.429 DCA dev / 0.429 DCA community donation → `take(DCA)` 0.08975 DCA)

## Pinned state (Unichain block 67276000, timestamp 1798024359)

- `DCA.owner()` = `0xdB5c81D1d9cAB87482372863053455526629BA80` (old gauge; verified on-chain)
- `oldGauge.totalStakedAmount()` = 3,010 DCA (`3010e18`)
- `oldGauge.tokenRewardInfos(address(0))` stakedAmount = 2,006 DCA (`2006e18`)
- `oldGauge.tokenRewardInfos(USDC 0x078D...)` stakedAmount = 1,004 DCA (`1004e18`)
- `oldGauge.mintRate()` = `3858024691358024` wei/sec = 10,000 DCA/month
- `oldGauge.lastMinted()` = 1798024316; `DCA.balanceOf(oldGauge)` = 3,010 DCA
- Old gauge source: `_beforeInitialize` only checks that DCA is one of the currencies; it does **not** enforce a tick spacing, listing, or verified-router whitelist. `_afterInitialize` only requires `key.fee.isDynamicFee()` (`fee == 0x800000`). `_beforeAddLiquidity`/`_beforeRemoveLiquidity` call `_handleDistributionAndSettlement`, which mints `rewardAmount = bucketStaked * (rewardIndex - lastRewardIndex) / 1e18`, sends 50% to `developerAddress` and donates the other 50% to `msg.sender`'s pool (`poolManager.donate(key, ...)`).

## Bug

The legacy `SuperDCAGauge` has no pool-key uniqueness guard (no `tickSpacing` requirement) and remains the owner/minter of DCA on Unichain. The canonical legacy pools use `tickSpacing = 10`. Any user can initialize a **duplicate** DCA/USDC (or DCA/ETH) Uniswap v4 pool with the same fee flag `0x800000` and hook `0xdB5c`, but a different tick spacing (e.g., 60). Because `_handleDistributionAndSettlement` identifies the reward bucket only by the non-DCA currency address (`otherToken`), triggering the duplicate pool accrues the existing bucket's reward and donates the **entire 50% community share** to the attacker's duplicate pool. The attacker is the only LP in that pool, so the donation is credited to their position as fee growth and can be taken as DCA. Existing stakers are not required; the bucket stake already exists (2,006 DCA ETH bucket + 1,004 DCA USDC bucket = all 3,010 DCA staked, owned by the deployer EOA).

This is unprivileged: no owner/manager role, no whitelist, no stake required, and no privileged caller. The duplicate pool is a normal permissionless `PoolManager.initialize` + `modifyLiquidity` with dust liquidity (L=1 full range).

## Path / trigger sequence

1. `PoolManager.initialize(PoolKey(USDC, DCA, 0x800000, tickSpacing=60, hooks=0xdB5c), canonicalSqrtPriceX96)` — old gauge `_beforeInitialize` accepts because DCA is in the pair; `_afterInitialize` accepts `0x800000`.
2. `PoolManager.modifyLiquidity` add L=1 full-range position (salt 0). The `beforeAddLiquidity` hook runs with pool liquidity 0, consuming any currently pending reward to `developerAddress` (small/negligible; no attacker cost). The attacker is now the sole in-range LP of the duplicate pool.
3. Wait Δt (PoC: 1 day; in production repeat trigger every block/few minutes). `_updateRewardIndex` accrues `elapsed * mintRate * bucketStaked / totalStaked`.
4. Trigger `modifyLiquidity` again (add 1 wei liquidity or remove) so `beforeAddLiquidity`/`beforeRemoveLiquidity` runs while pool liquidity > 0. Old gauge mints:
   - `developerShare = rewardAmount/2` to `0xC07E...`
   - `communityShare = rewardAmount - developerShare` to `PoolManager`, then `donate(key, communityShare, ...)` to the attacker's duplicate pool.
   The returned `callerDelta` from `modifyLiquidity` includes `feesAccrued`; attacker calls `PoolManager.take(DCA, attacker, amount)` to receive the community share. Repeat for the ETH/DCA duplicate pool to capture both buckets.

## PoC / before-after state

- PoC: `research/campaigns/remaining-defi-categories/waves/wave_18/work/super-dca/fuzz/test/OldGaugeUnichain.t.sol`
- Command: `forge test --fork-url https://mainnet.unichain.org --fork-block-number 67276000 --match-test test_duplicatePoolCapturesEmissions -vv`
- Result: **PASS** (gas 711,475; block 67276000; saved output `research/campaigns/remaining-defi-categories/waves/wave_18/work/super-dca/fuzz/evidence/poc_old_gauge_67276000.log`)
  - canonical sqrtP 506759937362405611992232829663885792, tick 313439
  - gauge totalStaked 3,010 DCA; ETH bucket 2,006 DCA; USDC bucket 1,004 DCA; mintRate 3.858e15; lastMinted 1798024316; block.timestamp 1798024359; DCA owner old gauge
  - after initial add: pool liquidity 1
  - after 1 day + trigger: **DCA gained by attacker = 55.592469545951511722 DCA** (exactly the 1-day USDC-bucket community share: 333.333 DCA/day × 1004/3010 × 50% = 55.5924695 DCA); gauge staked principal unchanged (3,010 DCA); DCA totalSupply after = 199,532,005,115,107,741,453,438 (111.185 DCA newly minted for this bucket: 55.592 DCA dev + 55.592 DCA attacker)
  - The same path with an ETH/DCA duplicate pool (tickSpacing=60) is expected to capture the ETH bucket's 111.074197 DCA/day community share (2006/3010 of 333.333 DCA/day × 50%); both buckets together = **166.666667 DCA/day = 5,000 DCA/month** (50% of all protocol emissions; the other 50% goes to `developerAddress`). The fork PoC proves the USDC bucket end-to-end (55.592469545951511722 DCA/day); the ETH bucket uses the identical `_handleDistributionAndSettlement` branch with `currency0=address(0)`.

## Economics

- DCA market price on Unichain at pin: new-gauge USDC/DCA pool tick 313985 ⇒ ~43.2 DCA/USDC (~$0.02315/DCA); new-gauge ETH/DCA pool tick 110932 ⇒ ~65,700 DCA/ETH (~$0.0231/DCA at ~$1515 ETH). At that marginal price 166.67 DCA/day ≈ **$3.86/day (~$115/month)**, with no privileged role, no capital lockup (L=1 full-range position is dust; PoC used only dust tokens; attacker recovers it on removal) and only Unichain gas.
- The 50% developer share is minted to the dev EOA in parallel, so total inflation is 333.33 DCA/day; attacker captures the community half that the protocol intended for canonical-pool LPs. Existing canonical old-gauge LPs/bot are currently capturing this stream; a duplicate pool lets any actor take it without sharing.
- Exit liquidity is shallow on Unichain (DefiLlama counts only new-gauge pools: non-DCA TVL ~$19.18; old-gauge pools add liquidity and are actively triggered). Realizable immediate USD is bounded by DCA pool depth; the attack is still net positive over gas (emissions are minted directly to the attacker, and DCA can be sold into Unichain USDC/ETH pools or held/LP'd). The exploit does not require bridging; no bridge was assumed.
- Trigger race: existing canonical LP contract `0xD3f936...` triggers roughly every ~150 blocks (76 `RewardIndexUpdated` logs in blocks 67,270,000–67,281,718). Attacker can trigger more frequently (every block / few blocks) so the duplicate pool receives the donation for each interval; first setup consumes only the pending interval to developer.

## Risks / notes

- The old gauge is still the DCA owner on Unichain; if the team transfers DCA ownership to the new gauge or sets old-gauge `mintRate` to 0 via its `MANAGER_ROLE`/`DEFAULT_ADMIN_ROLE` (dev EOA), the mint path stops. At the pinned block it is live and actively minting (trace above shows current `DCA.mint` calls from the old gauge).
- The same legacy gauge code on Optimism (`0xb4f4...`) and Base (`0xBc5F...`) lacks tick-spacing enforcement too, but those gauges are no longer DCA owner (`DCA.owner()` is new gauge on OP and dev EOA on Base), so `_tryMint` fails there and the duplicate-pool path mints nothing. Only Unichain old gauge retains mint rights.
- Not a negative: the finding is a live unprivileged extraction; no admin/owner role is used.

## Reproduction files

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_18/work/super-dca/fuzz/` (`foundry.toml`, `test/OldGaugeUnichain.t.sol`)
- Evidence: `work/super-dca/evidence/{all_dev_contracts_balances.json,discovery_tx.json,pools_candidates.json,pool_reserves.json,deploy_blocks.json,blockscout/...}`; PoC log `work/super-dca/fuzz/evidence/poc_old_gauge_67276000.log`
- Address set: `addresses/super-dca.json` (101 rows, lineage + code-hash clusters)
