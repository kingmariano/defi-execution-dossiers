# Quantum Pools — keeper `executeKeeperAction(action=2)` rebalance sandwiched via spot-based range placement on Base Aero vault

**Campaign verdict:** EXTRACTABLE (confidence MEDIUM — requires observing/ordering around a keeper action; fork-reproduced on live historical keeper state)  
**Protocol:** Quantum Pools (`quantum-pools`, queue rank 618, `farm-leverage` / Liquidity Manager track)  
**Chain:** Base (chain id 8453), primary fork pin **block 71273410**; live state cross-check at block **73465193**  
**Finding target:** Base gauge-enabled Aero/Slipstream vault `0xeBdfa133432bC0321ed1073Fe776F4701956E0e7` (not the DefiLlama-listed `0x9597...`/`0x0e8a...` vaults; discovered by deployer lineage sweep)  
**PoC:** `research/campaigns/remaining-defi-categories/waves/wave_13/work/quantum-pools/fuzz/test/SandwichAero.t.sol`  
**Evidence log:** `research/campaigns/remaining-defi-categories/waves/wave_13/work/quantum-pools/evidence/aero_sandwich_poc.log`

## Addresses

| Role | Address |
|---|---|
| Exploit target vault (Base Aero/Slipstream gauge vault, `QuantumVaultV2` + `GaugeModule`) | `0xeBdfa133432bC0321ed1073Fe776F4701956E0e7` |
| Historical keeper tx / block | tx `0xe3a9dd59e87f26a19349955f70ef535b29ef496b9b9bd23eabefc714dcc07125`, Base block **71273411** (keeper `0xe57422bD9f16354D59d27270635a6C775D14C7e4`) |
| Historical position rebalanced | tokenId `8410768` (old range `[-61200, -60200]`, old liquidity `366,340,862`) |
| Keeper-minted successor position in PoC | tokenId `8476368` (`rangeWidth=1000`, `delay=18000`, one-sided placement at manipulated spot) |
| Active Base Aero position at block 73465193 | tokenId `8476370`, owner `0x74b9e69DE61A707c2bE5f2Fc9C855ef26f7Eef7B`, position `poolId 0x31dedd9d1dd4bca844333ec8b320aa37bf722d58fc2452c9bd3b3e30835a1814`, strategy `(rangeWidth=1000, delay=18000, outOfRangeSince=0, autoSnuggle=true, autoCompound=true, feeMode=2/SPLIT, compoundBps=5000, armed=false, feeModeSet=true)` |
| Aero pool (EURC / cbBTC, Slipstream) | `0xCc8C6092fB6Aeddad8D55B95655A91c6c4CDC90C` (`token0=EURC 0x60a3E35C... 6dp`, `token1=cbBTC 0xcbB7C000... 8dp`, tickSpacing/fee units ~299) |
| Gauge / reward token | gauge `0x8808ACeF598Dd44905B5Cc34f068804b2FA7660d`, reward AERO `0x3f5bf3...`; pending emissions ~19.18 AERO at read; `deferredHeld=0` |
| Vault owner / treasury / keeper | owner Timelock `0xE0db1d799dB2FF5aC539B95C3299c8AF060B4088` (2-day timelock; proposer/executor/canceller 2-of-2 Safe `0x00B3DCd95dDb5D1454dcbbfA6805e17f82244Ac1`); treasury Safe `0x00B3DCd95dDb5D1454dcbbfA6805e17f82244Ac1`; authorized keepers `0x9606c0315c55bf94df0fd48419323c2fc45bd24f` (primary) and `0xe57422bD9f16354D59d27270635a6C775D14C7e4` (backup, historical tx sender) |
| Vault code hash / size | Base `0xeBdfa...` runtime **24,416 bytes**, keccak `0x03851f6b526438d055ca62fbddfb4b772d3af40800fec14fe795635b5d038a9c`, sha256 `bee0bad5936f30c0464583491632c30e7ce6b4b64fd1df9580f7a3aa99b40f8e`; Blockscout verified source matches the verified RH Aero vault `0x4308D5e1d14DADFeA99057dE65D93f39bED8F0A3` logic |

Full deployment/lineage table: `addresses/quantum-pools.json`; code hashes: `waves/wave_13/work/quantum-pools/evidence/code_hashes.json`.

## Bug

`executeKeeperAction(tokenId, 2, rp)` (`_rebalanceAuto` → `_recenter`) is permissioned to authorized keepers, but the keeper's rebalance trade composition/range placement is exploitable by an unprivileged MEV actor who can order a swap before and after the keeper transaction:

1. Out-of-range decisions use the oracle tick (`twapInterval` when configured), **but the new range placement uses spot** (`_rebalanceAuto`: `int24 spot = VaultMath.oracleTick(pool, 0);`, comment: “PLACEMENT USES SPOT, not the oracle … composition follows spot and nothing else”). The range is a single-sided directional range placed relative to that manipulated spot.
2. The only guard is `twapInterval > 0 && maxTwapDeviationTicks > 0` checked in `_validateRange` via `VaultMath.twapDeviation`. At this pool/config the allowed deviation band lets a ~937-tick (≈9.4%) spot move through, reverting only at ~0.17 cbBTC with `TwapDeviation()` (`0x64a78d82`).
3. The keeper's transaction (`RebalanceParams(0,0,0,0,deadline)`, min amounts zero) exits the old position and mints the new single-sided range at the manipulated spot. It does not swap against the attacker directly during `_recenter`, but the newly placed range makes the vault the counterparty to the attacker's back-run swap. The attacker buys EURC with cbBTC (pushing tick up), lets the keeper re-center at the high spot, then sells all EURC back to cbBTC (pushing tick back down and taking the vault's mispriced inventory/price improvement). The vault/position owner loses value vs. an unmanipulated rebalance; the attacker captures it.

No privileged role is needed for the attacker: only public `pool.swap(...)` calls on the Slipstream pool and ordering in the same block/adjacent to the keeper's `executeKeeperAction`. The keeper call itself remains authorized.

## Path (atomic sandwich around the keeper transaction)

Using the real historical state at Base block 71273410 and the real historical keeper transaction at block 71273411 (`tokenId=8410768`, `action=2`, keeper `0xe574...`, `rp=(0,0,0,0,1797445650)`):

1. Attacker starts with `16,500,000` raw cbBTC (`0.165 cbBTC`).
2. **Front-run:** swap all `0.165 cbBTC` → EURC (`zeroForOne=false` on `pool 0xCc8C...`). Spot tick moves from `-59893` to `-58956` (+937 ticks).
3. **Keeper action:** `executeKeeperAction(8410768, 2, RebalanceParams(0,0,0,0,1797445650))` succeeds (pranked as keeper `0xe574...` in the fork PoC). It exits old tokenId `8410768` and mints new tokenId `8476368` with one-sided range of width `1000` placed at the manipulated spot.
4. **Back-run:** sell all EURC received in step 2 back into cbBTC (`zeroForOne=true`). Tick returns from `-58956` to `-59872`. Attacker cbBTC balance becomes `16,518,647` raw → **profit `+18,647` raw cbBTC**.
5. Control (same fork/block, identical `0.16 cbBTC` front-/back-run but **without** the keeper action): tick returns to `-59893`, attacker ends with `15,985,496` raw from `16,000,000` input → **loss `-14,504` raw cbBTC** purely from swap fees/slippage. The profit is caused by the keeper re-placement, not by the round-trip itself.

PoC results across sizes (all at block 71273410, `test_aero_*`):

| Front-leg cbBTC (raw) | With keeper action 2: ending cbBTC (raw) | Profit raw cbBTC | Notes |
|---:|---:|---:|---|
| 15,000,000 (0.15) | 15,001,399 | +1,399 | positive |
| 16,000,000 (0.16) | 16,012,106 | +12,106 | positive |
| **16,500,000 (0.165)** | **16,518,647** | **+18,647** | best tested |
| 17,000,000 (0.17) | — | — | keeper call reverts `TwapDeviation()` (`0x64a78d82`) |
| 16,000,000 control (no keeper) | 15,985,496 | **−14,504** | negative control |

At current Base block 73465193 the vault still has one active position `8476370` with `autoSnuggle=true`, `rangeWidth=1000`, `delay=18000`, `armed=false`, staked in the gauge (`GaugeModule`), so future keeper action 2 calls are expected whenever the position exits its range and the delay elapses.

## Before / after state (Base block 71273410 fork, 0.165 cbBTC)

**Before:**

- Pool tick: `-59893`; position `8410768` old range `[-61200, -60200]` (price above range, single-sided), old liquidity `366,340,862`; pool liquidity `13,646,514,864` (position ~2.68% of pool).
- Vault active position `8410768` in Base Aero vault `0xeBdfa...`; vault code 24,416 bytes, hash matched to pinned bytecode.
- Attacker cbBTC: `16,500,000` raw (0.165 cbBTC; set by test capital `deal`).
- Keeper `0xe574...` authorized; tx `0xe3a9...` at block 71273411 on-chain used `action=2` and `deadline=1797445650` with zero min amounts.

**After the sequence:**

- After front-run tick: `-58956`; after keeper: still `-58956`, new position tokenId `8476368` with rangeWidth `1000` and delay `18000`; after back-run tick: `-59872`.
- Attacker cbBTC: `16,518,647` raw → **net +18,647 raw cbBTC** (≈ +$7.93 at cbBTC $42,545.83 on the block date; 0.113% return on 0.165 cbBTC ≈ $7,020.06).
- Attacker EURC: `0` after back-run (all sold).
- Vault/position value transfers to the attacker via the mispriced single-sided range; the vault's new position is left at the manipulated placement and its owner bears the adverse fill/IL. (PoC logs the exact balances/tick/range; full state before/after is reproducible from fork.)

## Economics

- **Gross profit:** `18,647` raw cbBTC (`0.00018647 cbBTC`) at $42,545.83/cbBTC = **≈ $7.93** at 16,500,000 raw cbBTC capital (`0.165 cbBTC`, ≈ **$7,020.06**). The measured profit already includes the Slipstream swap fee/slippage on both attacker legs.
- **Control:** without keeper, the identical 0.16 cbBTC round-trip loses `14,504` raw cbBTC (≈ −$6.17). Thus the positive delta is attributable to the keeper action, not to price movement.
- **Gas:** Base base fee at the fork is ~5,000,000 wei (0.005 gwei). PoC test gas for all actions is ~3.2M gas; even at 3.2M × 5–10M wei = 1.6–3.2e13 wei = ~0.000016–0.000032 ETH, **< $0.05**. Keeper gas is paid by keeper, not attacker.
- **Flash-loan route:** if the attacker borrows `0.165 cbBTC` for one atomic tx at a 0.05% fee, cost ≈ `$3.51`; net **≈ +$4.38** after flash fee/gas (own capital keeps ≈ **$7.9** net after gas). Either way positive.
- **Upper bound / size:** at 0.17 cbBTC the rebalance reverts `TwapDeviation()`, so the tested profitable size window is ~0.15–0.165 cbBTC and profit is tens of dollars per rebalance at this pool state. The bound depends on the vault's `twapInterval`/`maxTwapDeviationTicks` config and pool depth/position share (~2.7% here); no claim is made that $7.93 scales linearly. This is a real but small-value extraction at this pinned state; repeated keeper actions or larger/different vaults could yield more.
- **Trigger / capital / timing:** requires the attacker to (a) hold or flash-borrow cbBTC for one atomic transaction (capital gate), and (b) get a transaction ordered before/after a keeper action 2 transaction in the same/adjacent block (MEV/ordering gate; Base sequencer ordering/mempool). It does not require a victim user to sign anything; the victim is the vault/position owner via the permissioned keeper call. Because the keeper action is an external trigger, this is a conditional (not immediately triggerless) finding; confidence is **MEDIUM**, not HIGH.
- **Repeatability:** every eligible `executeKeeperAction(action=2)` on this vault/position (out-of-range + delay satisfied, TWAP deviation within configured band) has the same exposure; the current live position `8476370` retains `autoSnuggle=true`, `width=1000`, `delay=18000`.

## Secondary code observation (not promoted to a separate EX)

`_finishRecenter` calls `_mintInto` (which sets the new position's `armed`/`armedAbove` flags for one-sided armed entries) and then overwrites `strategies[newTokenId] = s` using the pre-exit strategy snapshot. This resets the newly minted position's `armed` flag to the old value (`false` after a normally armed/tracked position), making a just-recentered one-sided position immediately eligible for keeper action 1 tracking. There is no direct unprivileged caller path by itself (it still requires an authorized keeper action 1/2); it is recorded as a state-inconsistency observation under FARM-02/FARM-15 and noted as potential amplifier for repeated keeper snuggles, not as an independent extractable finding.

## PoC and reproduction

Harness: `research/campaigns/remaining-defi-categories/waves/wave_13/work/quantum-pools/fuzz/`

- `test/SandwichAero.t.sol`: `test_aero_15m`, `test_aero_16m`, `test_aero_165m`, `test_aero_16m_control_no_keeper`, `test_aero_17m_revertsTwapDeviation`.
- `test/SandwichBase.t.sol`: older Base V2 vault comparison at block 73178089; round-trip was negative (~−2%) due 1% pool fee, kept as a control that not every vault/pool is profitable.
- `foundry.toml`: solc 0.8.28, optimizer 200, cancun, forge-std under `lib/forge-std`.

Reproduce:

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_13/work/quantum-pools/fuzz
forge test --match-path test/SandwichAero.t.sol \
  --fork-url https://base-rpc.publicnode.com \
  --fork-block-number 71273410 -vv
```

Expected (saved at `waves/wave_13/work/quantum-pools/evidence/aero_sandwich_poc.log`):

```
Ran 5 tests for test/SandwichAero.t.sol:SandwichAeroTest
[PASS] test_aero_15m() ... profit cb 1399
[PASS] test_aero_165m() ... profit cb 18647
[PASS] test_aero_16m() ... profit cb 12106
[PASS] test_aero_16m_control_no_keeper() ... profit cb -14504
[PASS] test_aero_17m_revertsTwapDeviation()
Suite result: ok. 5 passed; 0 failed; 0 skipped
```

Note: the fork test invokes the historical keeper action by `vm.prank(KEEPER)` on the historical state; it is a faithful execution of the verified deployed vault code at block 71273410 (bytecode hash asserted separately in `evidence/base_aero_current_state.json` and Blockscout verification). No mainnet transactions were broadcast.

## Risks / caveats

- **Ordering assumption:** real-world extraction requires sequencing around a keeper's action 2 (builder/sequencer MEV, private relay or public mempool). If Quantum Pools submits keeper txs privately/out of band with no observable ordering window, the practical path is reduced; the bug remains a real accounting/placement flaw (spot placement) exploitable by any actor who can order a swap adjacent to the keeper tx.
- **Keeper may change config:** owner/timelock can lower `maxTwapDeviationTicks`, set `twapInterval=0`, change ranges, widen/narrow pools, or pause; current position `8476370` may already be in-range or rebalanced before an attacker acts.
- **Small absolute profit:** at the pinned historical state, best tested profit is ~$7.93 per rebalance with ~$7,020 capital; flash-loan net ~$4.4. Not a high-severity drain, but positive-net and unprivileged apart from trigger/ordering.
- **Scope:** external MaxFi/SnuggleVault manager contracts (`0x1195c...` RH, `0x7d27...` Base, `0x413ca...` ARB) are third-party integrations, not Quantum Pools protocol deployments; excluded from the primary audit.
- **No multi-kind/round-trip DEX rule applies:** this is a concentrated-liquidity vault, not a bin/kind order-book DEX; the control test is the no-keeper round trip (negative).
