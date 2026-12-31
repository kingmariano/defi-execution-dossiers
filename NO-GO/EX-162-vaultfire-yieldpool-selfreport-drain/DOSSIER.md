# Vaultfire — AIAccountabilityBondsV2 self-reported metrics inflate bond value and drain yieldPool

**Protocol:** Vaultfire (AI agent trust infrastructure, AI Agents, track `privacy-ai`)
**Chains:** Polygon (primary live extraction), Arbitrum (top-up variant); Avalanche latent (same path, not net-positive after gas); Base latent but yieldPool=2 wei / below minimum
**Status:** EXTRACTABLE — confidence HIGH
**Queue rank:** 1153 (wave 24 agent 2)
**No EX number assigned** (parent assigns campaign EX IDs from EX-01).

## Contracts / addresses

All verified live runtime code; `AIAccountabilityBondsV2` has the same runtime code hash `6e1353cb6faedcbe...` on all 4 chains (Etherscan-verified source, solc 0.8.25).

| Chain | Chain ID | Contract | Address | Pinned block (state read) | Native balance | yieldPool | minimumYieldPoolBalance |
|---|---:|---|---|---:|---:|---:|---:|
| Polygon | 137 | AIAccountabilityBondsV2 | `0xdB54B8925664816187646174bdBb6Ac658A55a5F` | 99,566,404 | 13.101 POL | **10 POL** | 10 POL |
| Arbitrum | 42161 | AIAccountabilityBondsV2 | `0xef3A944f4d7bb376699C83A29d7Cb42C90D9B6F0` | 536,070,196 | 0.005223748465920540 ETH | 0.004285622698880810 ETH | 0.005 ETH |
| Avalanche | 43114 | AIAccountabilityBondsV2 | `0x376831fB2457E34559891c32bEb61c442053C066` | 103,914,819 | 0.1651 AVAX | 0.005 AVAX | 0.005 AVAX |
| Base | 8453 | AIAccountabilityBondsV2 | `0x6750D28865434344e04e1D0a6044394b726C3dfE` | 74,323,790 | 0.003149829150105756 ETH | 2 wei | 0.005 ETH |

Other Vaultfire contracts on these chains (AIPartnershipBondsV2, insurance pools, escrow, staking, etc.) were mapped (134 registry contracts) and found not to add an unprivileged value path; see `addresses/vaultfire.json` and `waves/wave_24/work/vaultfire/`. `AIPartnershipBondsV2` has `yieldPool=0` on all 4 chains, so its distribution path reverts in `_trackPendingDistribution` (no extraction). Legacy old builds of both bond contracts (8 addresses) also have `yieldPool=0`.

## Bug

`AIAccountabilityBondsV2` lets any external address create a bond and become its `aiCompany` with no registration/allowlist; the AI company is the **only** account allowed to submit its own "global human flourishing metrics" (`submitMetrics`), and `calculateBondValue` uses those self-reported scores directly without any oracle, human verification, or challenge input:

```
globalFlourishingScore = average(6 user-supplied scores 0..10000)   // max 10000
inclusionMultiplier    = 150 + (inclusionScore-7000)/60               // max 200 at 10000
timeMultiplier         = 100 for age < 1 year
calculateBondValue     = stakeAmount * flourishing * inclusion * time / 50_000_000
                       = stakeAmount * 10000 * 200 * 100 / 50_000_000 = 4 * stakeAmount
appreciation           = value - stakeAmount = 3 * stakeAmount
```

`shouldLockProfits` only locks profits when flourishing < 4000, declining trend, inclusion < 4000, or verification score < 3000; a self-created bond with all scores 10000 and no verifications/challenges has verification score 5000 and is **not locked**.

`requestDistribution` (onlyAICompany) snapshots appreciation; after the 7-day `DISTRIBUTION_TIMELOCK`, `distributeBond` (onlyAICompany) calls `_useYieldPool(bondId, 3*S)` and pays 50% to `humanTreasury` and 50% to the AI company. `_useYieldPool` performs its minimum-balance check **before** subtraction:

```
require(yieldPool >= amount);
if (yieldPoolEnforced) require(yieldPool >= minimumYieldPoolBalance); // pre-subtraction only
yieldPool -= amount;
```

It never checks `yieldPool - amount >= minimumYieldPoolBalance` afterwards. Thus when `yieldPool == minimumYieldPoolBalance` (Polygon 10 POL, Avalanche 0.005 AVAX, Arbitrum 0.005 ETH after a tiny top-up), a self-created bond can consume the entire yieldPool.

The `humanTreasury` fixed address is `0xa054f831b562e729f8d268291ebde1b2edcfb84f` (project EOA) on all chains; the attacker receives only its 50% `aiCompanyShare`, but that alone is enough for a positive net return because the attacker's own stake `S` is not returned to them, yet `aiCompanyShare = 1.5*S` while stake cost is `S` (profit `0.5*S`). The remaining `0.5*S` goes to `humanTreasury` and `S` remains stranded in the contract.

## Attack path (Polygon)

1. Attacker funds an EOA with ~3.34 POL + gas and calls `createBond("x", 0)` with `msg.value = S = yieldPool / 3 = 3.333333333333333333 POL` (new bondId = nextBondId). No registration/role required; `quarterlyRevenue=0` satisfies `msg.value >= 30%`.
2. Attacker calls `submitMetrics(bondId, 10000,10000,10000,10000,10000,10000)` (allowed: msg.sender == `bonds[bondId].aiCompany`). `calculateBondValue` = `4*S = 13.333333333333333332 POL`; appreciation = `3*S = 9.999999999999999999 POL`. `shouldLockProfits` = false.
3. Attacker calls `requestDistribution(bondId)`. `_trackPendingDistribution` requires `yieldPool >= totalPending + 3S`; `10 POL >= 9.999999999999999999 POL` passes. Snapshot stored, `distributionPending=true`.
4. Wait `DISTRIBUTION_TIMELOCK = 7 days`; call `distributeBond(bondId)`. `_useYieldPool` passes `yieldPool (10 POL) >= amount (9.999999999999999999 POL)` and `10 POL >= minimum (10 POL)` (pre-subtraction), then `yieldPool -> 1 wei`.
5. Payouts: `humanShare = (3S+1)/2 = 5 POL` to `humanTreasury`; `aiCompanyShare = 3S - humanShare = 4.999999999999999999 POL` to attacker. Bond marked inactive; `totalActiveBondValue` reduced by S; attacker's stake S stays in the contract (inactive bond stake is not reclaimed).

The same pattern was already used on Base and Arbitrum by the deployer's "Vaultfire Yield Pool Exit Bot" (inactive bonds 6/7 on Base, bond 4 on Arbitrum; Arbitrum yieldPool is now 0.0042856 ETH < minimum), confirming the path is live and intended by the team's own bots but remains callable by any unprivileged actor on Polygon (no exit bot bond yet, bnextBondId=6).

### Arbitrum variant (yieldPool < minimum)

At block 536,070,196, `yieldPool = 0.004285622698880810 ETH` < `minimumYieldPoolBalance = 0.005 ETH`; direct distribution reverts at the pre-subtraction minimum check. Attacker first calls `fundYieldPool{value: D = 0.000714377301119190 ETH}` (anyone may fund) bringing `yieldPool` to exactly 0.005 ETH, then applies the same path with `S = 0.005/3 = 1666666666666666 wei`; appreciation `4,999,999,999,999,998 wei`; AI share `2,499,999,999,999,999 wei`; human share `2,499,999,999,999,999 wei`. Attacker spends `S + D = 2,381,043,967,785,856 wei` and receives `2,499,999,999,999,999 wei` => net `118,956,032,214,143 wei = 0.000118956032214143 ETH`.

## Before / after state (Polygon, fork at block 99,567,719 / state read 99,566,404)

| State | Before | After |
|---|---:|---:|
| attacker native balance (from 100 POL test bankroll) | 100 POL (test `vm.deal`) | 101.666666666666666666 POL |
| net attacker profit (after stake) | — | **+1.666666666666666666 POL** |
| `humanTreasury` native balance gain | — | +5.000000000000000000 POL |
| `yieldPool` | 10,000,000,000,000,000,000 wei | **1 wei** |
| contract native balance | 13,101,000,000,000,000,000 wei | 6,434,333,333,333,333,334 wei |
| `humanTreasury` / ai shares | — | 5.000000000000000000 / 4.999999999999999999 POL |
| bond `active` / `distributionPending` | new bond active | false / false |
| `totalActiveBondValue` | 3,101,000,000,000,000,000 wei | reduced by S; bond inactive |

Note: the `humanTreasury` gain (5 POL) is not attacker-controlled, but the attacker's own AI-company share (5 POL) already exceeds their 3.333333333333333333 POL stake by +1.666666666666666666 POL. The attacker's stake is stranded in the contract, accounted for in the net figure. Contract balance falls by the gross payout minus new stake (10 POL - 3.333333333333333333 POL = 6.666666666666666667 POL from pre-existing value, of which 1.666666666666666666 POL goes to attacker and 5 POL to humanTreasury).

## Economics (net positive after gas)

Prices at 2026-12-23 from DefiLlama coins API: POL $0.05624665125, ETH $1515.57306, AVAX $5.756.

- **Polygon:** gross attacker profit = 1.666666666666666666 POL = **$0.09374**. Gas: Polygon `eth_gasPrice` 0x41314cf000 = 280 gwei; the 4-tx exploit uses ~1.08M gas total in the fork test (conservative upper bound including test overhead) => 0.3024 POL (~$0.0170); actual 4 protocol calls ~500k gas => ~0.14 POL (~$0.0079). Net after gas **~$0.077–$0.086**. Capital lockup = 3.333333333333333333 POL (~$0.19) for 7 days; no flash loan needed; gas small.
- **Arbitrum:** gross profit = 0.000118956032214143 ETH = **$0.18029**; gas price 0.020016 gwei * ~1.08M gas = 0.0000216 ETH (~$0.033) plus small L1 data fee (~$0.01-0.03 for 4 short txs); net after gas **~$0.12–$0.14**. Capital lockup = 0.002381043967785856 ETH (~$3.61) for 7 days + top-up D (which stays in protocol). No flash loan needed.
- **Avalanche:** gross profit = `0.005 AVAX / 6 = 0.000833333333333333 AVAX` = $0.0048; gas at 25 nAVAX * ~1.08M gas = 0.027 AVAX (~$0.155) => net negative; latent, not counted as EX. (Even ~500k gas = 0.0125 AVAX ~$0.072 > $0.0048.)
- **Base:** `yieldPool=2 wei`; top-up to 0.005 ETH costs 0.004999999999999998 ETH while max AI share is 0.0025 ETH => net negative; latent only.

Capital/timing gate: the attack requires a new bond created and a `requestDistribution` tx, then **7-day timelock** before `distributeBond`; trigger is `yieldPool >= minimumYieldPoolBalance` (true on Polygon now; true on Arbitrum after top-up). No privileged role is required at any step. `humanTreasury` EOA cannot block the attack (no pause; owner only could pause but is not attacker).

## PoC / reproduction

- Polygon fork test: `waves/wave_24/work/vaultfire/fuzz/test/ExploitPolygon.t.sol`
  - `test_exploit_drains_yield_pool()`: full 4-step exploit, asserts `calculateBondValue == 4*S`, `appreciation == 3*S`, net attacker profit > 0, `yieldPool <= 2`, contract balance delta matches; logs `stake S`, `aiShare`, `humanShare`, `net profit`, `yieldPool before/after`, `contract balance before/after`.
  - `testFuzz_profitScalesWithStake(uint256 S)`: `S = bound(S,2,yieldPool/3)`, 1000 runs, asserts attacker balance strictly increases for every S.
  - `test_control_noMetricsNoDistribution()`: without metrics, `calculateAppreciation==0` and `requestDistribution` reverts `"No appreciation to distribute"`.
- Arbitrum fork test: `waves/wave_24/work/vaultfire/fuzz/test/ExploitArbitrum.t.sol` — funds to minimum, then same path; passed with topup D = 714,377,301,119,190 wei, stake S = 1,666,666,666,666,666 wei, net attacker profit 118,956,032,214,143 wei, humanTreasury gain 2,499,999,999,999,999 wei, yieldPool after 2 wei; logs in `work/vaultfire/evidence/poc_arbitrum.log`.
- Run: `cd waves/wave_24/work/vaultfire/fuzz && flock /tmp/phase6-heavy-1.lock -c 'forge test --match-contract ExploitPolygonTest -vv'` (and `ExploitArbitrumTest`).
- Logs: `waves/wave_24/work/vaultfire/evidence/poc_polygon.log`, `poc_arbitrum.log`.
- Contract source: `work/vaultfire/source/base/AIAccountabilityBondsV2_files.sol` (verified Etherscan V2 source; same runtime code hash across all 4 chains).
- Pinned blocks: Polygon fork block 99,567,719 (state reads at 99,566,404); Arbitrum state read at 536,070,196 and fork test passed on Arbitrum One latest (log block field 26,695,437).

## Risks / notes

- Unprivileged actor; no admin key, no signature, no role. `createBond` is permissionless; `submitMetrics`, `requestDistribution`, `distributeBond` are `onlyAICompany` where the attacker is the creator of the new bond.
- Scope of damage per bond is bounded by `3*S <= yieldPool`; attacker profit = `0.5*S` = `yieldPool/6` at max S. Other yieldPool value goes to the fixed `humanTreasury` EOA (`0xa054f831...`) and the attacker's stake S stays locked. On Polygon current max attacker net is 10 POL/6 = 1.666666666666666666 POL.
- `humanTreasury` and contract `owner` (`0xfa15Ee28939B222B0448261A22156070f0A7813C`) are EOAs; Base owner is an EIP-7702 delegated EOA to Coinbase EIP7702Proxy (implementation slot set; setImplementation is EOA-signature gated; no public takeover path found). This is a separate centralization risk, not the EX path.
- The same pattern already drained yield pools on Base and Arbitrum via team "Yield Pool Exit Bot" bonds (Base bonds 6/7 inactive, Arbitrum bond 4 inactive); on Polygon `nextBondId=6` and yieldPool=10 POL = minimum remains available to any caller.
- No fix attempted (read-only); recommended fix: enforce `yieldPool - amount >= minimumYieldPoolBalance`, require independent oracle/challenge verification of metrics before counting them in `calculateBondValue`, and disallow self-created bond immediate max self-reported scores / cap appreciation to independently verified or pre-funded terms.
