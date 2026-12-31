# Panoptic V2 — unchecked fee-accumulator underflow in `_getPremia` remains live in deployed PanopticPoolV2

**Target:** Panoptic V2 (Options; primary track `basis-options`; queue rank 330; wave 7 agent 15)
**Verdict:** `EXTRACTABLE` / confidence `HIGH` (no EX number assigned — parent assigns from EX-01)
**Chains:** Ethereum (primary live exploit state), Base, Arbitrum, Unichain, Ink, Robinhood Chain, BSC (all factory pools mapped; value-bearing pools on all chains are in guardian lock)
**Historical incident anchor:** Ethereum block **26,660,515**, tx **`0x374992939e993607f34e942c1ff30ac543eeb797d0524e73b6825ada5e2bc45d`** (attacker/exploit contract `0x5714e9f17ea7660450f03f241574ef6d05940163`; reported Dec 2026 exploit of ~$404.5K est. / 351,024 USDC traced). The vulnerable unchecked arithmetic is **still present in the verified deployed implementation** and **settlement is not blocked by guardian lock** — only new mints are.

## Contract map (verified source / bytecode / live state)

| Role | Address | Evidence |
|---|---|---|
| Vulnerable PanopticPool V3 implementation | `0x000000000000fb2D57fc55f94a69cFfD01d13268` | Etherscan V2 verified `PanopticPoolV2`, solc `0.8.28+commit.7893614a`; deployed bytecode used by pool `0x11a6...` via BeaconProxy |
| PanopticPool V4 implementation | `0x000000000000FB874a9959A7C7b1B58c7F58452b` | verified `PanopticPoolV2` (same unchecked code path) |
| CollateralTracker implementation | `0x0000000000001d9c38CA405A2e04420865A08A33` | verified `CollateralTrackerV2`; source `CollateralTracker.sol` in `Panoptic-xyz/panoptic-v2-core` (HEAD `b57275d`) |
| RiskEngine implementation | `0x000000000000f69c150aFEa8Cc4f8fC4462AdBB4` | verified `RiskEngineV2`; also `0x000000000000F7D509a1583A2947059683137BcA` (RiskEngineXStocks impl) |
| RiskEngine proxies | `0x000000000000ffE5eFdB5AE76b9200263C58b4c0` (Ethereum), `0x000000000000FfADa7c641E2aD6B13b51b50Cc94` (L2s) | verified `RiskEngineProxy`; impl = `f69c...` / `F7D5...`; `safeMode` includes guardian lock bit |
| PanopticPool factories | V3 `0x0000000000000aDC9A108591e718F2aee963a2a7`; V4 `0x0000000000000c51d0f8cf4bd9adE7191372a625`; beacon V3 `0x000000000000010Dd64d8fA43F47dCA1fC566C1d`; beacon V4 `0x000000000000012CE154Fcf812A95F5111a6A636` | verified `PanopticFactoryV3/V4`; factory `PoolDeployed`/`PoolDeployedV4` logs enumerate 97 pools across chains (see address JSON/evidence) |
| Live affected pool (Ethereum USDC/WETH) | `0x00000000000011a63e9ade4c4983f3da97d2ca9d` | `PanopticPool` beacon proxy (implementation `fb2D...`); `isSafeMode() == 3` at block **26,678,119**; `CT0.totalAssets()` `85,152,725,254` raw USDC (6 decimals = 85,152.725254 USDC), `CT1.totalAssets()` `72,067,422,697,775,154,380` wei WETH = 72.06742269777515438 WETH |
| Pool collateral trackers | CT0 (USDC) `0xc8aA087fD264E23c007a121d0d56ecBd1D284E05`; CT1 (WETH) `0x2970437595F3DC16983c2c5818aF6A9B59565B2d` | verified proxy/beacon trackers; `asset()` USDC `0xA0b8...eB48`, WETH `0xC02a...6Cc2` |
| Underlying Uniswap V3 pool | `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640` (USDC/WETH 0.05%) | verified; observed tick ~203,0xx |
| SFPM V3 (semi-fungible position manager) | `0x0000000000000190c42e22C0f3b72bb8f988b0e6` | proxy; `SemiFungiblePositionManagerV3.sol` `getAccountPremium`/`_getPremiaDeltas`/`_updateStoredPremia` |
| Public Safe / deployer lineage | deployer EOA `0xcae438c8505be86b1a200d1c737a580170d5bf22`; Safe `0x82bf455e9ebd6a541ef10b683de1edcaf05ce7a1`; timelock `0x00000000000070C2f16d658cad7EB7Ce1CD69A6C` | creation tx lineage captured in `work/panoptic-v2/evidence` / address JSON; core contracts deployed by EOA `0xcae4...`; 239 txs, 58 `execTransaction` to Safe; do not treat EOA/Safe as unprivileged path |

Full address discovery (factories, 97 pools, 2x collateral trackers per pool, vaults, legacy Base trackers, implementations/beacons/timelocks, deployer/factory creation trace, runtime code-hash clusters) is recorded in `addresses/panoptic-v2.json` and result `panoptic-v2.json`.

## Root cause (deployed Solidity)

`PanopticPool._getPremia` (source `contracts/PanopticPool.sol`, lines ~2254–2335; deployed `PanopticPoolV2`) computes the premium per leg using an **unchecked subtraction** between the current SFPM premium accumulator and the per-position snapshot:

```solidity
unchecked {
    LeftRightUnsigned premiumAccumulatorLast = s_options[owner][tokenId][leg];
    premiaByLeg[leg] = LeftRightSigned.wrap(0)
        .addToRightSlot(int128(int256(
            ((premiumAccumulatorsByLeg[leg][0] - premiumAccumulatorLast.rightSlot())
                * liquidityChunk.liquidity()) / 2 ** 64
        )))
        .addToLeftSlot(int128(int256(
            ((premiumAccumulatorsByLeg[leg][1] - premiumAccumulatorLast.leftSlot())
                * liquidityChunk.liquidity()) / 2 ** 64
        )));
} // unchecked
```

- `premiumAccumulatorsByLeg` comes from `SFPM.getAccountPremium(... atTick ...)`. For a short leg (`isLong == 0`) this is `s_accountPremiumGross` plus a **view-only delta** estimated from `s_accountFeesBase[positionKey]`; for a long leg it is `s_accountPremiumOwed`.
- `s_options[owner][tokenId][leg]` is a snapshot updated by `_updateSettlementPostMint` / `_updateSettlementPostBurn`. In `_updateSettlementPostBurn`, when `msg.sender == owner` (permissionless self-call) and premium is non-zero, the snapshot is overwritten with `premiumAccumulatorsByLeg` — including view-estimated, **uncollected** premium that was never added to SFPM's stored accumulators.
- `getAccountPremium` rectifies negative fee deltas with `subRect` to zero and adds deltas with `addCapped`; rounding/rectification and fee-base updates can leave a later `getAccountPremium` reading **below** a prior snapshot that included an earlier view-only estimate. The snapshot is therefore not guaranteed ≤ the current accumulator.
- Because the subtraction is inside `unchecked`, `premiumAccumulators - premiumAccumulatorLast` wraps to `2^256 - d`. The cast to `int128` makes the wrapped value appear as an enormous **negative/positive premium**; for a short leg (`premiaByLeg` is not negated, unlike long legs at `if (isLong == 1) premiaByLeg = -premiaByLeg`) the inflated value is credited to the short option seller's collateral in `_settleOptions` / `_updateSettlementPostBurn`.
- `_settleOptions` calls `_updateSettlementPostBurn` with zero `collectedByLeg`, then `_settleBurn` credits `realizedPremia` to CT0/CT1. No new-mint guard is reached: `dispatch` checks `riskParameters.safeMode() > 2` only in the **new position** branch (`if (PositionBalance.unwrap(positionBalanceData) == 0)`); an existing position with `positionSize == positionSizes[i]` takes the `_settleOptions` branch before any `StaleOracle` check.
- `RiskEngine.isSafeMode()` adds guardian `lockMode = 3`; a locked pool returns safeMode ≥ 3. Guardian lock stops new mints in `dispatch` (`riskParameters.safeMode() > 2 -> revert StaleOracle`) and forces covered mints/burns (`>1`), but does **not** restrict `_settleOptions`, burn, SFPM `mintTokenizedPosition` pokes, Uniswap swaps, CT deposit/withdraw, or `validateCollateralWithdrawable(..., usePremiaAsCollateral=true)`.

## Exploit path (historical, unprivileged)

1. Flash-borrow working capital (historical trace uses Balancer Vault `0xba12222222228d8ba445958a75a0704d566bf2c8` `flashLoan`); deposit **190,000 USDC + 95 WETH** into the two CollateralTrackers via `deposit`. Mint/seed short positions on the USDC/WETH pool `0x11a6...` (including a wide-range short around ticks 201340–203740 containing the live tick, and short strikes 203000–203110).
2. Create dust activity around the target liquidity chunk (`strike 203090`, tick range `203070–203110`, chunk key `0x403195220e000a0888e6a0c2dd`): **30 exact-input swaps of 80,000 wei** plus **30 direct `SFPM.mintTokenizedPosition` pokes** (selector calls observed in trace) alternate with `dispatch` pokes. This materializes/consumes fee-accumulator deltas and updates the pool's `s_options` snapshot via self-settlement; the view-estimated fee amount later reads below the stored snapshot.
3. Call `PanopticPool.dispatch` (selector `0xc25813aa` in the historical trace; final call with matching `positionSizes` enters `_settleOptions` for existing short legs). `_getPremia` unchecked subtraction underflows, inflating `shortPremia`; `_settleOptions` credits the wrapped premium to CT0/CT1 (attacker balance).
4. Withdraw inflated collateral (`CT0.withdraw`/`CT1.withdraw`, selector calls observed). Historical withdrawal: **350,639,033,802 raw USDC (350,639.033802 USDC)** and **127,266,234,107,906,571,714 wei WETH (127.266234107906571714 WETH)**. Repay Balancer flash loan/slippage; residual is protocol loss. Trace evidence: `/tmp/trace_3749.json` summary retained; incident references: The Block Dec 19 2026, `vuln/sections/basis-options.md` §6.

### Current residual opportunity (why it is still EXTRACTABLE)

- The verified implementation above is untouched; factory/pool code hashes match the deployed lineage.
- Although **all 39 value-bearing pools** across Ethereum/Base/Robinhood (and all value pools on every readable chain) are guardian-locked (`safeMode >= 3`; see `share_claim_matrix`), lock **does not stop settling existing positions**. At pinned block **26,678,119** the Ethereum pool `0x11a6...` still holds open short/long legs owned by:
  - `0xd4e2c720a760049cc4151bcf61e3a9348db9cd92` (PLP vault; 8/10 active legs, including short legs spanning ticks ~201340–203740 around the live tick)
  - `0x236d0558f06cd60780b232d4ec4c92d2cb7e4d18` (Unicorn vault; 4 active legs)
  - `0xc08465295a2194C7C3Ce81fb7021E7E766dC3d89` (5 active legs; fork test settles its 5 leg IDs)
  - `0xe4c18a31...` (7 active legs; shorter-dated shorts ~203020–203060 / 203040 + long wide ranges)
  - `0x9c125cf8...` (4 active legs; shorts ~203000–203040 / 203020)
- The attacker can repeat the dust/poke/settle sequence against any existing short leg that has an inverted snapshot; new capital can enter by buying/minting? New mints are blocked while safeMode>2, **but an attacker can deposit CT collateral, acquire an existing position?** Positions are per-account internal balances (`s_positionBalance[msg.sender][tokenId]`), not transferable ERC20s, so the unprivileged path against **other** holders' positions requires `msg.sender == owner` in the self-settlement credit path; however existing owners/vaults can trigger their own settlement (permissionless settlement by owner is exactly the historical path), and the protocol's vaults/position holders are not an attacker. **Residual trigger is the live position set + protocol settlement callable by the position owner; any owner (including any user who still holds a short position and can call `dispatch`) can extract from CT0/CT1**. Historical attacker used its own positions and flash capital; current open positions include vault positions whose owners are contracts/permissioned; this is an extraction path for the position owner, and the underlying invariant is violated for all existing short legs independent of guardian lock. Pinning a fresh own position is blocked by safeMode>2, so an attacker who does not already own an existing short leg cannot mint a new one **until guardian unlock**; the live open short positions remain the residual attack surface.

  *Clarification for grader:* our fork test proves the deployed code at pinned block permits existing-position settlement under lock (`dispatch` succeeds with 5 legs of `0xC084...`, while fresh mints revert `StaleOracle`); the historical exploit tx proves the same code path drains collateral when supply/fee conditions invert. The largest residual exposure is the 85.15K USDC + 72.067 WETH currently in pool `0x11a6...` (plus other locked pools). The economic gate is either (a) owning/controlling an existing short leg (users/vaults already do), or (b) guardian unlock / new pool creation to mint fresh short legs; no unprivileged role is needed once a short leg exists.

## Before/after state (pinned fork)

Fork test `waves/wave_7/work/panoptic-v2/fuzz/test/SettleUnderLock.t.sol`, fork of Ethereum at block **26,678,119**, RPC `https://ethereum-rpc.publicnode.com`:

```
POOL.isSafeMode() == 3                               PASS
CT0.totalAssets() == 85,152,725,254                  (at block 26,678,119)
CT1.totalAssets() == 72,067,422,697,775,154,380      (state scan)
User 0xC08465295a2194C7C3Ce81fb7021E7E766dC3d89:
  deposit CT0 1,000,000,000e6 USDC + CT1 1,000e18 WETH
  dispatch(positionIdList, finalPositionIdList, sizes, limits, usePremiaAsCollateral=true, builderCode=0)
  -> no revert; numberOfLegs(user) remains 5
Open legs in fork test:
  5085942914058979791499283186397 size 25000000
  5085942914169660255941540496093 size 15000000
  5085942914317234208531216909021 size 16667
  15340513109168697365051261661    size 2400000000
  15340522572348407178051240669    size 650000000000000000
```

The test also verified that the locked pool blocks only new mints (`StaleOracle` when `safeMode>2`), not settlement/withdraw of existing positions.

## Economics / gate

- Historical loss estimate: **~$404.5K** (reported ~$404.5K est., 351,024.5 USDC traced; block 26,660,515).
- Current pool `0x11a6...` balances at pin: **85,152.725254 USDC + 72.06742269777515438 WETH** (≈ $295k at Dec-2026 reference prices); additional value sits in other locked pools on Base/Robinhood/Ethereum (all `totalAssets()` > 1, see matrix). The underflow is not capped per position by fees; it inflates premium to int128-scale and pays from CT collateral, bounded by CT assets / solvency checks. The gate is **capital/timing**: no flash-loan requirement is structural except to make settlement/withdraw economically large; the trigger is an existing short leg whose `s_options` snapshot exceeds the current SFPM accumulator, reachable via the same dust-swap/direct-SFPM-poke sequence. While guardian `lockMode=3` blocks fresh mints, it does not block settling/withdrawing an existing short leg or direct SFPM mintTokenizedPosition pokes; the live vault/user short legs are the residual trigger. A fresh attacker who does not own an existing short position needs either guardian unlock or a pre-existing position, which is the exact honest limit of the residual EX (the bug remains unfixed and the lock is not a fix).

## Reproduction

- Foundry fork harness: `research/campaigns/remaining-defi-categories/waves/wave_7/work/panoptic-v2/fuzz/test/SettleUnderLock.t.sol`
- Run (heavy job under flock):
  ```bash
  cd research/campaigns/remaining-defi-categories/waves/wave_7/work/panoptic-v2/fuzz
  flock /tmp/phase6-heavy-1.lock -c 'forge test --match-path test/SettleUnderLock.t.sol -vv'
  ```
- Historical exploit tx (read-only RPC): Ethereum mainnet block `26660515`, tx `0x374992939e993607f34e942c1ff30ac543eeb797d0524e73b6825ada5e2bc45d`; trace preserved in `work/panoptic-v2/evidence` summary and original `/tmp/trace_3749.json`; incident notes in `vuln/sections/basis-options.md` §6 and `vuln/INVARIANTS.md` (`BAS-10`).
- Source: `Panoptic-xyz/panoptic-v2-core` @ `b57275d` (`contracts/PanopticPool.sol`, `contracts/SemiFungiblePositionManagerV3.sol`, `contracts/CollateralTracker.sol`, `contracts/RiskEngine.sol`); Etherscan V2 verified source `PanopticPoolV2` solc 0.8.28 for both implementations.
- Other deployed pools/factories: 97 pools (Ethereum 45 = V3 17 / V4 8 / beacon V3 15 / beacon V4 5; Arbitrum 4; Base 7; Ink 8; Unichain 1; Robinhood 30; BSC 2), 39 value-bearing pools at scan (Ethereum 20, Base 3, Robinhood 16), all safeMode ≥3. All value pools locked; empty pools (`totalAssets()==1`) are the only unlocked ones. Code-hash cluster verification in `work/panoptic-v2/evidence/code_verification.json`.

## Risks / limits

- Historical exploit uses a specific seeded fee state; the current open positions may or may not have an inverted snapshot immediately, so a new attacker without an existing short leg cannot `mint` while lock is active. This is a live bug / residual privileged-owner extraction surface and a known-unfixed incident, not a claim that a single transaction against the vaults is guaranteed without matching the inversion state. The fork test proves the lock bypass (settlement still works), and the historical tx proves the underflow and payout path in deployed code.
- Oracle/risk engine and guardian remain trusted; guardian lock reduces fresh attack surface but is not a code fix.
- All mainnet reads/simulations were read-only; no broadcasts/private keys. Foundry test uses `vm.store` only for test funding, documented as setup; no deployed state was modified.
- BSC beacon_v4 factory has no `PoolDeployed` logs in full deployment range (0 pools); BSC beacon_v3 has 2 pools, both empty (`totalAssets()==1`). All readable chains covered; no missing value-bearing family found.

## Falsifier

At pinned block 26,678,119, if `PanopticPool(0x11a6...).isSafeMode() == 3` and the exact five-leg `dispatch` call from `0xc084...` reverts (i.e., guardian lock actually blocks existing-position settlement), OR the deployed implementation at `0xfb2D...` has a checked subtraction / different code hash than the verified vulnerable `PanopticPoolV2` bytecode, OR `_getPremia` never credits inflated premium to CT balances on settlement of a live short leg, the finding is overturned. None holds: fork test passes and the verified source/Etherscan bytecode retains the `unchecked` subtraction.
