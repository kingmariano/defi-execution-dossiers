# Chikn Farm — repeatable WORM reward claim after Farmland transfer (unprivileged state-inconsistency drain)

- **Protocol:** Chikn Farm (Chikn / EGG / FEED / FERT / WORM ecosystem), slug `chikn-farm`, DefiLlama id 1196, category `Services`, track `services-tools`, queue/audit rank 2698 (wave 54, agent 25).
- **Chain:** Avalanche C-Chain (chainId 43114), pinned block **104357259**.
- **Affected deployed contracts (all unverified on Snowtrace/Etherscan but live runtime code audited and fork-tested):**
  - `farmingWormLP_V1` — `0x85fdcA3741395B7F9faa70Bf7cc40f4AC89127FF` (LP `eggAvaxJLP 0x3052a75dfD7A9D9B0F81E510E01d3Fe80A9e7ec7`; reward `WORM 0x79BA10485ae46a9436D560D9664369176EC2eB2b`; WORM balance 521,997,199.594242864653061401)
  - `farmingFeedDualRewardsLP_V1` — `0xA268bb74031aa9De6E8cfca89709884646eb938f` (LP `feedAvaxJLP 0x017025f07b23Bb30e1140dB10D3fe7A1626CFdD0`; WORM balance 53,386,878.393114073197472095)
  - `farmingFertDualRewardsLP_V1` — `0x8a9a93D2deA7DEc5340DE4CdAFffb57a398E488b` (LP `fertAvaxJLP 0x3B90A467f58631369903c2005457a3d28d47f3E5`; WORM balance 21,041,787.672608582567496764)
  - `farmingWormDualRewardsLP_V1` — `0x93c4F221Fb34483b6CA823B5DA40552bFb01c76B` (LP `wormAvaxJLP 0x10866fE002e9fcFD3f9Be92B6521Cdb4A9f8378b`; WORM balance 35,898,199.771055448103201797)
  - Farmland NFT proxy `0x00f5D01D86008D14d04E29EFe88DffC75a9cAc47` (impl `0xfad37ada4dd1f45e1037a2365600a4140774832a`), 5,000 NFTs; id `2000` is transferable and owner `0x0a5BCc27d332b839027d241a616f5267bAE1365f` at pin.
- **Total reward balance at risk (WORM):** `632,324,065.431020968521232057 WORM` across the four farms (sum of exact `balanceOf(farm)` at pin). `farmingWormLP_V1` additionally holds `205,000,000` units of Avalanche USDC (6 dp = 205 USDC) which is not paid by this path and is sweepable only by an authorized address (`Unresolved_786ae5df` requires `authorized[msg.sender]`; tested unprivileged `addAuthorized` reverts).
- **Related stack:** Chikn NFT/Farmland/Roostr proxies, EGG/FEED/FERT/WORM tokens, `Farmland` size-120 cap (`wormSiloByFarmSize(120)=16,000,000,000e18`), `wormSiloByFarmSize(0)=50e18`.

## Bug

The live farms extend the verified `FarmingLPV2` design (`FarmingLPV2.sol` source included under `work/chikn-farm/recon/src/farmingEggLP_V2/FarmingLPV2.sol`; bytecode selectors and behavior match the deployed variants). In the deployed farm:

- `activateFarm(uint256 id)` requires `FARMLAND.ownerOf(id) == msg.sender`, sets `activeFarm[msg.sender] = id`, and initializes `stakedFarm[id].sinceTs = block.timestamp`.
- `staking(uint256 amount)` transfers LP in; before adding the stake it credits/updates the account, then if `activeFarm[msg.sender] != 0 && ownerOf(activeFarm[msg.sender]) == msg.sender` it updates `stakedFarm[id]`, **otherwise** it calls `_updateNoFarmStaking(msg.sender, 0)` which sets `baseFarm[msg.sender].sinceTs = block.timestamp`. Crucially it does **not** clear `activeFarm[msg.sender]`.
- `wormClaimableView(address user)` (selector `0x6a06414a`) uses the owned-farm branch only when `activeFarm[user] != 0 && ownerOf(activeFarm[user]) == user`; otherwise it uses `baseFarm[user].sinceTs` and a base-farm cap of `50e18` WORM.
- `claimReward()` (selector `0xb88a802f`) computes `projection = wormClaimableView(msg.sender)`, then:
  - if `activeFarm[msg.sender] == 0`, it adds `baseFarm[msg.sender].rewardDebt` and resets `baseFarm` (`_updateNoFarmStaking(msg.sender, 0)`);
  - else it checks `ownerOf(activeFarm[msg.sender]) == msg.sender`; **if false, it does neither reset nor delete**, and still calls `_payRewards(msg.sender, projection)`.

Therefore, once a user has `activeFarm[user]` pointing at a Farmland NFT they no longer own, `baseFarm[user].sinceTs` remains fixed. Every subsequent `claimReward()` recomputes the same capped `50e18` WORM projection (the `baseFarm` cap) and pays it again, without reducing the user's entitlement or updating `sinceTs`. `withdraw()` also calls `claimReward(msg.sender)` first, so the attacker can even exit with LP principal after draining rewards.

The bug is a coupled-state desync between `activeFarm[user]` (stale, still non-zero) and `FARMLAND.ownerOf(activeFarm[user])` (changed), in the parallel-path comparison: `claimReward()` resets state on the `activeFarm==0` path and on the owned-farm path, but not on the stale-activeFarm path; `wormClaimableView()` has the matching stale branch but no non-zero-stale guard.

## Trigger / exploit path (no privileged role)

1. **Acquire a Farmland NFT temporarily** (ERC-721, 5,000 supply; permissionlessly transferable on secondary/OTC — in the PoC we model this with `vm.prank(owner)` transferring id `2000` to the attacker; no admin role is used).
2. Attacker calls `activateFarm(2000)` on the target farm while it owns the NFT: `activeFarm[attacker] = 2000`.
3. Attacker transfers the Farmland NFT to a second address it controls (`attacker2`). `activeFarm[attacker]` remains `2000`; `ownerOf(2000) == attacker2`.
4. Attacker acquires LP tokens (market purchase; PoC uses `deal(lp, attacker, totalSupply)` to model 100% LP capital; LP is recoverable) and calls `staking(amount)`. Because the attacker no longer owns id 2000, `staking` takes the fallback branch and sets `baseFarm[attacker].sinceTs = block.timestamp`, while `activeFarm[attacker]` stays `2000`.
5. Wait until `wormClaimableView(attacker)` reaches its base cap `50e18` WORM (`120 days` in the PoC; at 100% LP share a shorter period also reaches the cap; the cap is `wormSiloByFarmSize(0)=50e18`).
6. Call `claimReward()` repeatedly. Each call pays **50e18 WORM** (exactly `projection == 50e18`) and leaves `baseFarm[attacker].sinceTs` unchanged. `wormClaimableView(attacker)` remains `50e18` after every claim. This repeats until the farm's WORM balance is exhausted (when balance < projection, `_payRewards` transfers the remainder).
7. After draining, call `withdraw(stakeAmount)` to recover LP principal; `withdraw` itself calls `claimReward()` once more before returning LP.

## Fork evidence (deployed bytecode, pinned block 104357259)

Harness: `research/campaigns/remaining-defi-categories/waves/wave_54/work/chikn-farm/fuzz/test/ChiknDrainPoC.t.sol`
Logs: `work/chikn-farm/evidence/chikn-drain-poc-local.log` and `chikn-drain-fuzz-local.log` (4 tests pass, including `testFuzz_repeatable_claim_constant` 1000 runs, local Prized run; CI was unavailable — see below).

Results on the exact deployed addresses at block 104357259:

| Farm | WORM projection | Farm WORM before | Calls tested | Attacker WORM gained | Farm delta |
|---|---:|---:|---:|---:|---:|
| `0x85fd...` wormLP | 50,000,000,000,000,000,000 (50 WORM) | 521,997,199.594242864653061401 | 2 | 100 WORM | -100 WORM |
| `0xA268...` feedDual | 50 WORM | 53,386,878.393114073197472095 | 2 | 100 WORM | -100 WORM |
| `0x8a9a...` fertDual | 50 WORM | 21,041,787.672608582567496764 | 2 | 100 WORM | -100 WORM |
| `0x93c4...` wormDual | 50 WORM | 35,898,199.771055448103201797 | 2 | 100 WORM | -100 WORM |

- In `test_repeatable_claim_drains_farm` (wormLP): first `claimReward()` paid `50e18` WORM (`claim1 gas = 156,210` measured inside test); second and third `claimReward()` each paid exactly `50e18` WORM again; `wormClaimableView(attacker)` returned `50e18` unchanged after every claim; after 3 claims attacker gained `150e18` WORM and farm WORM balance decreased by exactly `150e18`; `withdraw(stakeAmt)` then returned the full `200,597,302,942,522,135,246,977` LP principal.
- In `test_all_four_farms_repeatable_claim`: all four farms independently returned the same `50e18` projection and paid `2 * 50e18` WORM per two repeated calls; total 8 calls = `400e18` WORM. The same `FARM_ID=2000` was transferred between attacker-controlled addresses; no farm-specific role or signature was required on any call.
- `test_known_positive_controls`: the same harness detected a mock vulnerable farm missing the per-user accounting guard (`withdrawAnyone` drained 50 WORM) while a patched mock (`withdrawOwn` with caller balance check) rejected the attacker; mock sticky reward repeated payouts; a patched mock rejected.

## Before / after state at pin

- `farmingWormLP_V1` WORM balance: `521,997,199,594,242,864,653,061,401` before; after 3 repeated claims `521,997,049,594,242,864,653,061,401` (exact delta 3 × `50e18` = `150,000,000,000,000,000,000`), attacker WORM balance `+150e18`, LP stake unchanged until withdrawal and fully recovered by `withdraw`.
- `activeFarm[attacker] = 2000`; `ownerOf(2000) = attacker2`; `lpStaked[attacker] = 200,597,302,942,522,135,246,977`; `claimReward` leaves `baseFarm.sinceTs` non-zero and unchanged; `wormClaimableView(attacker) = 50e18` before and after each claim.
- No admin, owner, `authorized`, signer, signature, oracle, or governance path is involved; `activateFarm`/`staking`/`claimReward`/`withdraw` are all external functions checkable by any EOA.

## Economics (honest market valuation and gas gate)

- Gross value at risk in the four farms: `632,324,065.431020968521232057 WORM`. At the pinned WORM/WAVAX pair (`0x10866f...`), reserves `352,025,024.364287279306122592 WORM / 8.975131917643289256 WAVAX`; with WAVAX ≈ $5.58 (DexScreener WAVAX price at snapshot) WORM ≈ **$1.42e-7**; WORM/EGG pair (`0xe028...`, reserves `14.760330043926462096 EGG / 5532.237084595977449814 WORM`, EGG ≈ $1.05e-4) implies ≈ **$2.8e-7**. Gross farm reward value ≈ **$90–$180** at current thin-market spot; the 205 USDC held in `farmingWormLP_V1` is not reachable by this path.
- Per call: 50 WORM ≈ `$0.000007` (at $1.4e-7) to `$0.000014` (at $2.8e-7). Measured gas for `claimReward()` inside test: `156,210` gas (first call; repeated calls similar). Avalanche C-chain base fee ~25 nAVAX ⇒ ~`0.003905 AVX` ≈ **`$0.0218` per call** at $5.58/AVAX. Net per call ≈ **−$0.0218** (revenue is ~1500× below gas).
- Draining all 632.3M WORM at 50 WORM/call requires ~**12.65 million calls** (~1.98e12 gas), ~`$278,000` gas cost for ~`$90–$180` gross reward. At current prices/liquidity the state bug is **not economically positive after gas**; it is a real unprivileged reward-drain primitive whose economic gate is the gas cost vs WORM price/liquidity. Shorter-path upside if WORM revalues > ~1000× or gas/revenue conditions change; the contract balance is already sitting there, so the trigger is immediate.
- LP principal is recoverable via `withdraw` (no capital lockup beyond temporary LP ownership; no flash loan needed); acquiring the Farmland NFT is permissionless (transferable ERC-721; 5,000 supply), though its market price is a capital/opportunity-cost gate. There is no owner/admin/authorized path in this finding.

## Fix

- In `claimReward()` stale branch: if `activeFarm[msg.sender] != 0` but `FARMLAND.ownerOf(activeFarm[msg.sender]) != msg.sender`, clear `activeFarm[msg.sender]` and reset/delete `baseFarm[msg.sender]` (`sinceTs=block.timestamp`, `rewardDebt=0`) exactly like the owned/base paths before paying; or reject stale `activeFarm` and force `activateBaseFarm()`/`activateFarm()` reconciliation. Also make `staking()` and `claimReward()` share one `_activeFarmOrZero()` helper that checks ownership and clears stale IDs; `foreground`/`withdraw` should route through same helper. `activeFarm` should never remain pointing to an NFT the user transferred away.

## Risks / caveats

- **Economic gate:** At pinned prices the per-call gas far exceeds the 50-WORM payout and only slippage-limited WORM liquidity exists (WORM/WAVAX pool ~$50, WORM/EGG ~$0.002); this dossier records a proven code-path extraction primitive with LOW economic confidence, not a high-value exploit.
- **Unverified farm source:** the four live farms are unverified on Snowtrace; behavior is proven against deployed bytecode at pinned block via Foundry fork, and the decompiled ABI matches verified historical `FarmingLPV2` source; no source-level line numbers exist for deployed variants. The verified V2 source (`recon/src/farmingEggLP_V2/FarmingLPV2.sol`) shows the same missing-reset pattern.
- **Model changes in PoC:** Farmland acquisition is simulated with `vm.prank(currentOwner)` transferring id 2000 (market purchase model; no privileged role exists on the NFT); LP is supplied with Foundry `deal` (capital model) and recovered via `withdraw`; no real transactions/broadcasts were made.
- **Adjacent dust:** 205 USDC held by `farmingWormLP_V1` is guarded by `authorized`-only rescue (`Unresolved_786ae5df` requires `authorized[msg.sender]`; unprivileged `addAuthorized` reverts); no unprivileged path found. Other Chikn contracts (EggV2/FeedV2/Fert/Roostr/CoqFight/Nesting/Farmland/code proxies) were probed for public value-moving paths and revert/guard checks; no second positive found in the scoped review.
- **CI note:** GitHub Actions `ci_heavy.sh` job `drain-poc` (run `52527759188`) failed with repository-wide `startup_failure` (GitHub API also showed all concurrent repo runs from 12:56–14:03 as startup_failure, with jobs total_count 0). Local Prized fork execution was therefore used; log stored under `work/chikn-farm/evidence/`.

## Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_54/work/chikn-farm/fuzz
AVALANCHE_RPC=https://api.avax.network/ext/bc/C/rpc \
  forge test --match-path test/ChiknDrainPoC.t.sol -vv
```

Expected: `4 passed; 0 failed` — `test_repeatable_claim_drains_farm`, `test_all_four_farms_repeatable_claim`, `test_known_positive_controls`, `testFuzz_repeatable_claim_constant` (1000 runs).

Address discovery: `research/campaigns/remaining-defi-categories/addresses/chikn-farm.json` (49 core + 7 proxy/impl/factory rows; creators/txs/code hashes; lineage block). No EX number assigned (parent assigns campaign EX IDs from EX-01).
