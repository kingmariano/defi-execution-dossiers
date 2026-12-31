# Streme — `StakedTokenV2.stakeAndDelegate()` self-call mints unbacked stTokens and drains live clones; `StremeVaultAdmin.initialize()` is unguarded

- **Protocol:** Streme (`streme`, Launchpad / staking rewards; Base mainnet chain id 8453)
- **Slug / queue:** `streme` · audit_rank 2510 / queue_rank 2510 · wave 51 agent 6
- **Verdict:** **EXTRACTABLE** · **Confidence HIGH** (live fork PoC on deployed clone at pinned block; second live admin-takeover bug is confirmed but currently zero-value)
- **Pinned block:** Base **76545008** (timestamp **1798499377**, 2026-12-28 UTC)
- **Dossier path:** `extractables/streme-stakeanddelegate-selfcall.md` (no EX number assigned)
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_51/work/streme/fuzz/test/StremePoC.t.sol`
  — 5/5 tests pass at block 76545008; log `work/streme/evidence/streme_poc.log`
- **Fuzz harness:** `testFuzz_stakeAndDelegate_mintsAndUnstakes(uint96)` against deployed clone `0x24e9FC...` at block 76545008 — 1000 runs PASS (`work/streme/evidence/streme_fuzz.log`)
- **Full addresses / lineage:** `addresses/streme.json`

## Summary

Streme's old `StakedTokenV2` implementation `0x39eFc394Bfd63391172B59a43A1C613a05de6EfB` exposes an unprivileged `stakeAndDelegate(delegateTo, amount)` entry point that calls `this.stake(msg.sender, amount)` externally. Inside the self-call, `msg.sender` is the staked-token contract itself, so `stake()` executes:

```solidity
stakeableToken.transferFrom(msg.sender /* = address(this) */, address(this), amount);
_mint(to /* = original caller */, amount);
```

The stakeable asset is a Superfluid `SuperToken`. Its `transferFrom` skips the allowance check when `spender == holder` (`SuperToken._transferFrom`: `if (spender != holder) require allowance...`), and for a self-transfer (`from == to`) the balance check passes for any `amount <= stakedToken.balanceOf(stakeableToken)` without changing that balance (`SuperfluidToken._move` checks `availableBalance >= amount`, then subtracts and adds the same address). `StakedTokenV2` therefore mints `amount` stTokens to the attacker for free while the contract keeps the same underlying balance. After `lockDuration` (30 days on the top target), `unstake()` burns the minted stTokens and transfers `amount` of the real SuperToken out of the contract.

The same `_update` path credits the attacker with GDA pool units (`amount / 10**unitDecimals`). The factory holds a large `valveUnits` position (100% of the reward supply's units) in each pool, so capturing meaningful reward flow requires overwhelming those units; a free-mint call is limited by the staked contract's underlying balance. The direct underlying drain is real but small in USD at current prices; the protocol-wide reward flow is also small. The second finding is an unguarded initializer on the live `StremeVaultAdmin` `0x06F1...`:

```solidity
function initialize(IStremeVault _vault, address admin) public { ... } // no initializer guard
```

Anyone can re-initialize the contract and receive `DEFAULT_ADMIN_ROLE`/`ADMIN_ROLE`; the attacker can then `editAllocationAdmin(LETS, attacker)` and `updateMemberUnits`. At the pin the LETS allocation is already fully claimed (27B/27B), its box is empty, flow rate is 0, and a newly assigned member has 0 retroactive claimable, so this admin takeover currently yields no direct value; it remains a live access-control defect and future-risk if flows resume.

## Live vulnerable family (Base block 76545008)

| Item | Value / evidence |
|---|---|
| `StakingFactoryV2` | `0xC749105bc4b4eA6285dBBe2E8221c922BEA07A9d`; `stakedTokenImplementation()` = `0x39eFc394...` |
| Clones to vulnerable impl | **468 / 472** `StakedTokenCreated` events (blocks 39,369,087–39,378,565; `work/streme/evidence/factory_C749_staked_events_all.json`, `vuln_staked_scan.json`) |
| Unbricked vulnerable clones | **449** (`unitDecimals = 18`); 19 were bricked by setting `unitDecimals = max` |
| Unbricked clones with nonzero underlying | **180** (199 including bricked) |
| Fixed family | `0x87aDE29B...` (V2.5) and same-code `0x9140a67d...` (3 clones), `0x213e0C29...` (V2Special); V2.5 `stakedTokenImplementation()` = `0x87aDE29B...`; V1 impl `0xC92CBcd3...` has no `stakeAndDelegate` |
| Code hash (vulnerable impl) | size 12,175 B; `keccak = 0xd199a6d6d1680d3eb87ee66798095ae6a7120b2ba1a46a534ababf9c2691d9df` |
| Top PoC clone | `0x24e9FCf09B6Db5406b65208bfB446158bCebbB7d` (TF5 staked token; EIP-1167 proxy to `0x39eFc...`) |
| Underlying token | TF5 `0x235A8147a0272d6F0B87e58c817431fbE01AEB57` (18 decimals, SuperToken `getHost()` = `0x4C073B3b...`), Uniswap V3 TF5/WETH pool `0x1cF43ae...` |
| TF5 staked contract balance | `1,970,935.037927800878032653 TF5` at block 76545008 |
| Reward pool | GDA pool `0xe709B411c42BC9D8bb2A7D168216Cd3e72c53dFA`; factory valve units 5,000,000,000; existing staker units ~3,941,869 |

The `vuln_staked_values_corrected.json` reconciliation (only impl `0x39eFc`, unitDecimals 18) gives **1.93e-6 WETH** total spot value across the 180 funded vulnerable clones (~$0.0027 at the $1,400/WETH reference used in the wave evidence; top TF5 clone 1.465e-6 WETH ≈ **$0.00205**). `vuln_staked_reward_flows.json` reconciles 449 active reward flows with factory reward balances worth **0.00979 WETH** (~$13.7 at $1,400/WETH); 449/449 pools have active flow, but the factory's 100% `valveUnits` allocation (TF5: 5B units vs ~3.94M staker units) dilutes a single free-mint call to ~0.039% of flow (~$0.0021 on TF5).

## Root cause and path

1. `StakedTokenV2.stakeAndDelegate(delegateTo, amount)` (impl `0x39eFc...`) executes `this.stake(msg.sender, amount)`.
2. In `stake(address to, uint256 amount)`, `msg.sender` is the staked-token contract, not the attacker; `to` is the attacker. `stakeableToken.transferFrom(address(this), address(this), amount)` succeeds for `amount <= balanceOf(stakeableToken)` because the SuperToken skips allowance when `spender == holder` and self-transfer does not change the contract balance. `_mint(attacker, amount)` mints free stTokens and sets `depositTimestamps[attacker] = block.timestamp`.
3. After `block.timestamp > depositTimestamps[attacker] + lockDuration`, `unstake(attacker, amount)` burns the stTokens and transfers `amount` of the real SuperToken from the staked-token contract to the attacker. On the TF5 clone the PoC drains the entire pre-existing balance (leaving only 0.015845 TF5 accrued residual from 30 days of reward flow).
4. Because `_update` runs during `_mint`, the attacker also receives GDA units for free. Repeating `stakeAndDelegate` increases units without additional capital (limited per call by the contract's underlying balance; `SuperfluidToken._move` rejects `amount > availableBalance`), allowing gradual capture of the pool's reward flow, but the factory's valve units and current gas/price make bulk reward capture economically marginal.
5. Separate bug: `StremeVaultAdmin` `0x06F14CFa...` (code size 4,730, keccak `0x9465ddfa...`) has an unguarded `initialize(IStremeVault,address)`; calling it grants `DEFAULT_ADMIN_ROLE` and `ADMIN_ROLE` to the caller. The caller can then `editAllocationAdmin(LETS, attacker)` and `updateMemberUnits`. At block 76545008 the LETS allocation (`0x3Ea9...`, total 27B, claimed 27B) has `amountAvailableToClaim = 0`, box `0xc3C51C...` LETS balance 0, GDA pool `0x81ccdb9d...` balance 27.028B LETS but flow rate 0; after assigning attacker 1e12 units `getClaimableNow(attacker) = 0` and the GDA forwarder `claimAll` yields 0 LETS. The same code family includes `0xee54a115...` (no allocation found).

## PoC results (Foundry 1.10.1, Base fork block 76545008)

`work/streme/fuzz/test/StremePoC.t.sol` — command used locally under the required lock fallback:

```bash
flock -w 120 /tmp/phase6-heavy-2.lock -c 'cd .../work/streme/fuzz && forge test --fork-url https://mainnet.base.org --fork-block-number 76545008 -vv'
```

| Test | Result |
|---|---|
| `test_lineage_and_codehash_control` | PASS — factory V2 impl = `0x39eFc`, V2.5 impl = `0x87aDE`, clone bytecode = EIP-1167(`0x39eFc`), implementation code hashes differ |
| `test_exploit_stakeAndDelegate_drain_tf5` | PASS — `stakeAndDelegate(attacker, 1,970,935.0379 TF5)` mints 1,970,935.0379 stTF5; after `warp(lockDuration+1)` `unstake` returns full `1,970,935.037927800878032653 TF5` to attacker; contract residual 0.015845 TF5 (dust) |
| `test_free_mint_captures_reward_flow_tf5` | PASS — 18 free-mint calls yield 35,476,830 units vs 5,039,418,700 total units; after 30 days claimable = 2,893,095,422,396,678,851,200,000 TF5; `GDAv1Forwarder.claimAll` pays it; demonstrates reward-unit capture mechanics |
| `test_negative_control_direct_stake_reverts` | PASS — direct `stake(attacker, amount)` with zero attacker TF5 reverts (normal allowance path) |
| `test_vaultAdmin_initialize_takeover_dormant_lets` | PASS — before initialize `editAllocationAdmin` reverts; after `initialize(vault, attacker)` attacker has ADMIN_ROLE; `editAllocationAdmin(LETS, attacker)` succeeds; allocation total=claimed=27B; `amountAvailableToClaim=0`; `claim` reverts; after `updateMemberUnits(...,1e12)`, claimable=0, `claimAll` pays 0 LETS; pool balance 27.028B LETS not seizable |
| `testFuzz_stakeAndDelegate_mintsAndUnstakes(uint96)` | PASS — 1000 fuzz runs on the deployed clone at block 76545008; every amount in [1 TF5, contract balance] mints exact stTokens and unstakes exact TF5 after lock |

Evidence: `work/streme/evidence/streme_poc.log`, `vuln_staked_scan.json`, `vuln_staked_pools.json`, `vuln_staked_values_corrected.json`, `vuln_staked_reward_flows.json`, `vault_allocations.json`, `vault_admin_codesizes.json`, `blockscout_creators.json`.

## Economics and gates

- **Direct underlying drain:** verified total spot value across 180 funded unbricked clones ≈ **0.00000193 WETH** (~**$0.0027** at the $1,400/WETH reference), top clone TF5 ≈ **0.000001465 WETH** (~**$0.00205**). At Base gas price 6,059,760 wei and 6.06M/400k gas scale, a `stakeAndDelegate` + `unstake` pair costs roughly $0.002–$0.005; the top clone is at best marginal, most clones are below gas. No capital is needed, but lockDuration (2,592,000s for TF5; 86,400s for many) delays exit and a second tx is required.
- **Reward flow:** factory reward balances across 449 active vulnerable flows ≈ **0.00979 WETH** (~$13.7 at $1,400/WETH). To capture it an attacker must overcome `valveUnits` (TF5 5B units; `percentageToValve=100`); one free-mint call adds at most `balance/1e18` units (TF5 1.97M units = ~0.039% share per call). Direct unlock via `StremeStakingValve.openValve` is only callable for 2 of 449 vulnerable tokens at pin (reward values ~5.7e-5 WETH and 0), and for top pools the valve threshold requires reducing pool token balance below 8B tokens (a 0.05 WETH TF5 swap only moved pool TF5 from 15.88B to 15.40B, so economically unattractive). Reward capture is therefore real but not a material profit at current gas/price.
- **VaultAdmin takeover:** real unguarded initializer, but immediate net value **$0** (fully claimed LETS allocation, box empty, flow 0, no retroactive GDA claim). It would become valuable only if the allocation/flow is reactivated; treat as live secondary vulnerability.

## Falsifier / limits

- A fork test showing `stakeAndDelegate` does not mint `amount` stTokens / cannot unstake underlying on `0x24e9FC...` (or on the vulnerable impl `0x39eFc`), or showing the live CLI target lacks `0xcc1a97a1`-independent self-call behavior, would overturn the primary finding.
- A call to `initialize` on `0x06F14C...` reverting (initializer already locked) would overturn the admin-takeover finding; at block 76545008 it succeeds.
- Local heavy run used the documented flock fallback because the GitHub Actions dispatch returned HTTP 403 API rate limit; no mainnet transactions were broadcast.

## Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_51/work/streme/fuzz
flock -w 120 /tmp/phase6-heavy-2.lock -c \
 'forge test --fork-url https://mainnet.base.org --fork-block-number 76545008 -vv'
# 5 passed; see ../evidence/streme_poc.log
```
