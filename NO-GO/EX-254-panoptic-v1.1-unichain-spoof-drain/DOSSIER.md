# Panoptic V1.1 — TokenId XOR spoofing drains tracked Unichain collateral across 3 pools ($3.17 gross)

## Protocol
- **Target:** Panoptic V1.1 (queue rank 1664, wave 34 agent 08)
- **Category / track:** Options / `basis-options`
- **Chains:** Unichain (exploit), Base, Ethereum (full 3-chain discovery)
- **Exploit chain:** Unichain (chain ID 130)
- **Core contracts (all 3 chains):** Factory `0x0000000000000CF008e9bf9D01f8306029724c80`; SemiFungiblePositionManager `0x0000000000000aAbbcfCA8100a9ee78124E97B33`; PanopticMath `0x000000000002a1aeE756F088F0ab4a98A9866F55`; PanopticPool impl `0x0000000000035D9945Bf4d24393828e920376bAe`; CollateralTracker impl `0x00000000000308eA65EdD5142b8189A17D2DEcFA`; Uniswap v4 PoolManager `0x1F98400000000000000000000000000000000004`; Pyth `0x2880aB155794e7179c9eE2e38200202908C17B43` (Unichain).
- **Pinned state:** Unichain block **67669830**; Ethereum scan 26725286; Base scan 76139068. Unichain gas price `1,500,000 wei` (0.0015 gwei). V1.1 is legacy (`deadFrom 2026-11-01` on DefiLlama) after the Aug-2025 whitehat rescue.
- **Exploit pools (Unichain):**

| Pool | CT0 (asset) | CT1 (asset) | Tracked `s_poolAssets` at pin |
|---|---|---|---|
| `0x0000ed265c5edaa58c3eaf503f8bfe2ccab1c0ad` | `0x6F1bB1226B7dA982194444Ffae8418c7a9EF1DE9` (native ETH) | `0xFF95846A7c70a4525Ffa95FAD0b7ce010b3cA56f` (USD₮0 `0x9151434b16b9763660705744891fA906F660EcC5`) | 1,006,513,046,490,307 wei ETH + 6,964 raw USD₮0 |
| `0x0000cc48ddbde5b520b5fd1130884c13192ab6aa` | `0x43B13eFb1Dc2eb5268B6C741255425644164abfA` (USDC `0x078D782b760474a361dDA0AF3839290b0EF57AD6`) | `0xCc70877861950A069F700030CB9DF2e30eB8Ea65` (WBTC `0x927B51f251480a681271180da4de28d44ec4afB8`) | 22,118 raw USDC + 2,384 sats WBTC |
| `0x00006d1224c7b77d89ce39ca9eb161d9dd6a759f` | `0x3281055789036D518EC148BCAAa35586Cbc8e6A6` (USD₮0) | `0xB8b4709Ae6012f76E63B2989B55125D7C0f04aAC` (WBTC) | 17,788 raw USD₮0 + 869 sats WBTC |
| `0x000003493cb99a8c1e4f103d2b6333e4d195df7d` | `0xb3DeeEE00B28b27845E410D8e8e141F0A0A7d87F` (native ETH) | `0xf40BaA5F85e8CeD1a1dd2d92055C06469965469E` (USDC) | 1 wei ETH + 109,726 raw USDC; **not exploited** (1 wei positionSize → ZeroLiquidity) |

Pools are 310-byte ClonesWithImmutableArgs clones to the verified PanopticPool implementation; CTs are 141-byte clones with immutable args to the verified CollateralTracker.

## Bug
`PanopticPool._validatePositionList` (V1.1 source lines 1386–1412) validates only an **XOR fingerprint + leg count**:
- `fingerprintIncomingList = PanopticMath.updatePositionsHash(fingerprintIncomingList, positionIdList[i], ADD)`;
- `updatePositionsHash` = `uint248(existingHash) ^ (uint248(keccak256(abi.encode(tokenId))))` with `uint8(tokenId.countLegs())` in the top 8 bits;
- reverts only if the final fingerprint != `s_positionsHash[account]`. No tokenId ownership, existence, leg, or poolId check is performed.

The 5-arg `CollateralTracker.withdraw(assets, receiver, owner, positionIdList, usePremiaAsCollateral)` (lines 599–633) burns shares, performs checked `s_poolAssets -= uint128(assets)` (line 618), then calls `_panopticPool().validateCollateralWithdrawable(owner, positionIdList, usePremiaAsCollateral)`, which ultimately accepts the forged list. The attacker can therefore withdraw collateral while open short option positions remain, bypassing the collateral lock for the pool's tracked idle balance (`s_poolAssets`).

The checked subtraction caps the loss to tracked `s_poolAssets`: `s_inAMM` and wallet/PoolManager surplus above tracked balance cannot be moved. That is why Unichain's tracked balances (ed26/cc48/6d12) are extractable while Base's large untracked idle balances (e.g., `0x36a3…` 0.189 ETH +548 USDC) and Unichain 00349 surplus remain stuck.

## Path / reproduction
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_34/work/panoptic-v1.1/fuzz/test/ExploitAllUnichain.t.sol` (contracts `Exploit_ed26`, `Exploit_cc48`, `Exploit_6d12`, `Exploit_00349`; `test_exploit` and `testFuzz_profit`).
- **Fresh-price variant:** `fresh` test `Fresh.t.sol` (same contracts with current market price mocks: ETH `156090000000` / BTC `4879670000000` expo -8); `run_fresh.log`.
- **Run (CI preferred; local short test also passes):**
  ```bash
  # CI run 52204216884 (poc) and 52204399017 (fuzz) — github-actions
  cd research/campaigns/remaining-defi-categories/waves/wave_34/work/panoptic-v1.1/fuzz
  export FORK="https://lb.drpc.org/ogrpc?network=unichain&dkey=$DRPC_API_KEY"
  forge test --fork-url "$FORK" --fork-block-number 67669830 \
    --match-contract "Exploit_(ed26|cc48|6d12)" -vv
  forge test --fork-url "$FORK" --fork-block-number 67669830 \
    --match-contract Exploit_ed26 --match-test testFuzz_profit --fuzz-runs 1000 -vv
  ```
- **Observed CI results:** `Exploit_ed26.test_exploit` PASS gas 6,963,099 profit `996524486356510` wei native + `6798` raw USD₮0; `Exploit_ed26.testFuzz_profit` PASS 256 runs (CI poc) and PASS 1,000 runs (CI fuzz run 52204399017); `Exploit_cc48.test_exploit` PASS gas 6,793,730, `pm0_before=22120 → pm0_after=223`, profit `19513` raw USDC + `2358` sats WBTC; `Exploit_6d12.test_exploit` PASS gas 6,649,008, `pm0_before=17789 → pm0_after=179`, profit `16741` raw USD₮0 + `858` sats WBTC.
- **Attack sequence (deployed code; attacker `0xBEEF…`, no roles):**
  1. **Fresh Pyth prices (gate):** Unichain V1.1 pools use `PythToV3Oracle` (`0xc4d0e75EfDbF39509858cB00809d7A59Bf667a71` for ETH/USD feed `0xff61491a931112ddf1bd8147cd1b641375f79f5825126d665480874634fd0ace`; `0x79B9f997752D2371790A7CF48d51b3E97a115e4F` for BTC/USD feed `0xe62df6c8b4a85fe1a67db44dc12de5db330f7ac66b72dc658afedf0f4a415b43`). `slot0` calls `Pyth.getPriceNoOlderThan(feed, 7200)` and reverts `StalePrice` for the stale on-chain feeds (ETH publishTime `1782979802`, BTC `1756817007`). A fresh signed Pyth VAA must be submitted permissionlessly via `updatePriceFeeds` (verified `singleUpdateFeeInWei() = 0`). Tests mock `getPriceNoOlderThan(feed,7200)` to return the feed's price/expo with `publishTime = block.timestamp`; both stored prices (`ExploitAllUnichain`) and current market prices (`Fresh.t.sol`: ETH $1560.90, BTC $48,796.70) pass with identical profits. Pyth Hermes returned 401 in this environment, so live VAA fetching was not tested.
  2. **Per-pool prepare:** Deposit 4× `s_poolAssets` per CT (using native `CT0.deposit{value:X0}` for native pools and `CT1.deposit(X1)` after `approve` for ERC20s; tests fund attacker via `vm.store` for simplicity). For ed26: X0=4,026,052,185,961,228 wei ETH, X1=27,856 raw USD₮0.
  3. **Mint real short legs:** Build two tokenIds with SFPM `poolId` in low 64 bits, matching tickSpacing, width 2, ratio 1, `isLong=0`, `tokenType=0/1` and far-OTM strikes:
     - ed26/00349: `t1=3780284441603810380260233792278` (asset0, tokenType0, strike -300000), `t2=3795396023812172954757060971286` (asset1, tokenType1, strike -100000) (ts 10)
     - cc48: `t1=3787841739133690335104714234660` (strike -199980), `t2=2535301209956548989818369825572` (strike 0) (ts 60)
     - 6d12: `t1=3787840227976401851648874962794` (strike -200000), `t2=2535301209956535024648998936426` (strike 0) (ts 10)
     Call `mintOptions([t1], S0, 0, -887272, 887272, false)` then `mintOptions([t1,t2], S1, 0, -887272, 887272, false)` where `S0/S1` = tracked `s_poolAssets` values. Mint succeeds even with `isSafeMode()==true` at pin because the covered/no-swap path with wide tick limits is allowed.
  4. **Mine spoof list:** GF(2) Gaussian elimination over the low 248 bits of keccak(tokenId) reproduces the `[t1,t2]` fingerprint with total leg count 2. Lists: ed26 121 entries, cc48 132, 6d12 112, 00349 132 (2 real-shaped/filler legs + zero-leg random fillers); stored in `evidence/exploit_unichain.json`. A spoof list verifies `updatePositionsHash(list) == s_positionsHash[attacker]`.
  5. **Spoofed 5-arg withdraw:** `a0 = min(CT0.convertToAssets(CT0.balanceOf(attacker)), CT0.getPoolData().poolAssets)` etc.; call `CT0.withdraw(a0, attacker, attacker, spoof, false)` and `CT1.withdraw(a1, attacker, attacker, spoof, false)`. The checked subtraction accepts `assets ≤ s_poolAssets`, `validateCollateralWithdrawable` accepts the colliding list despite open short legs, and `_settleCurrencyDelta` signs a payout from PoolManager. Profits are net of deposits; PM balances drop to ~2 wei dust.

## Before/after state

| Pool | Token | PM / pool balance before | After (CY PoC) | Attacker net profit | USD at 2026-12-28 prices |
|---|---|---:|---:|---:|---:|
| ed26 `0x0000ed26…` | native ETH | s_poolAssets 1,006,513,046,490,307 wei (PM idle 1,006,513,046,490,311) | drained to dust (~1e13 wei) | 996,524,486,356,510 wei | $1.5555 |
| ed26 | USD₮0 | 6,964 raw | dust | 6,798 raw | $0.0068 |
| cc48 `0x0000cc48…` | USDC | 22,118 raw (PM 22,120) | PM 223 raw | 19,513 raw | $0.0195 |
| cc48 | WBTC | 2,384 sats (PM 2,386) | dust | 2,358 sats | $1.1506 |
| 6d12 `0x00006d12…` | USD₮0 | 17,788 raw (PM 17,789) | PM 179 raw | 16,741 raw | $0.0167 |
| 6d12 | WBTC | 869 sats (PM 870) | dust | 858 sats | $0.4187 |
| **Total** | | | | | **$3.1678 gross** |

- USD conversion: DefiLlama 2026-12-28: ETH $1,560.90, WBTC $48,796.70, USDC $0.999785, USD₮0 $0.999416. Profit per pool: ed26 $1.5623, cc48 $1.1701, 6d12 $0.4354.
- Pyth stale state at pin: ETH feed stored price `161834500000` expo -8, conf `57759400`, publishTime `1782979802`; BTC feed price `10875139000000`, conf `6898704959`, publishTime `1756817007`; both older than maxAge 7200 at block 67669830. `isSafeMode()` true for all 4 pools due slow/fast divergence but PoC still succeeds.
- 00349: `s_poolAssets` 1 wei ETH + 109,726 raw USDC; `test_00349` with S0=1 wei reverts `ZeroLiquidity`; its ~$27.5 idle balance is mostly untracked (PM actual 0.005441337 ETH + 19.0238 USDC) and cannot be withdrawn past `s_poolAssets`.

## Economics (net after gas, fees, slippage)
- **Gross:** 2 pools token profits = **$3.167811** at current DefiLlama prices.
- **Gas:** Unichain gas price at scan = `1,500,000 wei`; CI test gas per pool: ed26 6,963,099 + cc48 6,793,730 + 6d12 6,649,008 = **20,405,837 gas**; total gas cost `20,405,837 × 1,500,000 = 30,608,755,500,000 wei = 0.0000306088 ETH = $0.04778` at ETH $1,560.90. Pyth update fee = 0.
- **Net:** **$3.167811 − $0.04778 = $3.1200**. Capital needed: ~4x tracked s_poolAssets across the 3 pools (≈$12.8 total: ed26 0.004026 ETH +27,856 raw USD₮0; cc48 88,472 raw USDC +9,536 sats WBTC; 6d12 71,152 raw USD₮0 +3,476 sats WBTC) — recoverable in the same tx, no flash loan needed; capital lockup negligible (single block atomic tx or 3 tx sequence). No bridging, no external flash fee (if flashing Unichain liquidity, fee would still be tiny vs $3.12).
- **Trigger/gate:** Requires a fresh Pyth VAA for both feeds (publishTime within 7200s; permissionless `updatePriceFeeds` with zero fee) before `mintOptions`/`withdraw` because `slot0` reverts `StalePrice`. Once fresh prices exist, tick moves do not affect profit (Fresh.t.sol with current prices passes identically); Unichain gas at 0.0015 gwei keeps net positive with ~66x margin over gas. Stakeholder can execute atomically; residual pools are permissionless and non-pausable.

## PoC / evidence files
- `waves/wave_34/work/panoptic-v1.1/fuzz/test/ExploitAllUnichain.t.sol` — CI-verified exploit + fuzz (1000 runs).
- `waves/wave_34/work/panoptic-v1.1/fuzz/test/Fresh.t.sol` — fresh market-price variant (`run_fresh.log`).
- `waves/wave_34/work/panoptic-v1.1/fuzz/test/SpoofDrainUnichain.t.sol`, `Ticks.t.sol`.
- `waves/wave_34/work/panoptic-v1.1/evidence/` — `exploit_unichain.json`, `pools.json`, `state_*.json`, `pool_assets_*.json`, `balances_priced.json`, `code_verification.json`, `deployment_code_scan.json`, `eth_unichain_pooldeployed_raw.json`.
- CI artifacts: `waves/wave_34/work/panoptic-v1.1/ci-artifacts/run-52204216884/audit-ci-w34-panoptic-v1.1-poc/ci-output/poc.log` (poc) and `run-52204399017/audit-ci-w34-panoptic-v1.1-fuzz/ci-output/fuzz.log` (1000-run fuzz).
- `addresses/panoptic-v1.1.json` — 83-row complete map + lineage.
- Result JSON: `waves/wave_34/results/panoptic-v1.1.json` (`EXTRACTABLE`, confidence `MEDIUM`).

## Risks / caveats
- **Pyth freshness gate (main risk):** at pin both Pyth feeds are stale and Hermes returned HTTP 401 in this environment, so actual VAA retrieval/submission is untested. The on-chain path is permissionless with zero fee, and both stored-price and current-market-price mock cases reproduce the same profit; if no fresh VAA is available, `getPriceNoOlderThan` reverts `StalePrice` and the exploit cannot execute.
- **Oracle price movement:** tested stored ($1618/$108751) and current ($1561/$48797) prices; same profit, mint covers/no-swap path with wide tick limits; if fresh price moves beyond tested/strike ranges, re-run PoC; strikes far OTM and pool liquidity at strikes could theoretically change tokenId liquidity (recheck before executing).
- **`isSafeMode()==true`** at pin; tested covered mint succeeds; if protocol changes safe-mode conditions or upgrades (no admin/upgrade found in V1.1) could block.
- **Tracked-only cap:** only `s_poolAssets` is extractable ($3.3179 across Unichain); `s_inAMM` and untracked Base/ETH/00349 surplus (~$1075) are locked. 00349 1 wei `s_poolAssets` gives ZeroLiquidity, not profitable.
- **MEV/race:** permissionless; residual pools could be drained by any actor; profit small but atomic and front-runnable only by someone with the same spoof list/VAA.

## Suggested fix
- Replace order-independent XOR fingerprint validation with a canonical position registry check: verify every tokenId in the list exists, is owned by the account, and each leg belongs to the position; reject duplicates/collisions; store or derive canonical sorted hash.
- Enforce solvency/collateral validation against actual on-chain position storage rather than a caller-supplied list; make `validateCollateralWithdrawable` operate on registered positions.
- Add regression tests with colliding filler lists (the exact 121/132/112-entry lists in `exploit_unichain.json`) ensuring `InputListFail` reverts on withdraw with open positions.
