# DIMO — TwapV3 observation-window fallback to spot enables oracle-manipulated DimoCredit (DCX) free mint (EXTRACTABLE)

- **Campaign:** remaining-defi-categories, wave 28, agent 12
- **Target:** DIMO (`dimo`, queue rank 1374, category `DePIN`, primary track `chain-infra`)
- **Verdict:** **EXTRACTABLE — confidence HIGH**
- **Bug classes:** `U-03` unprivileged public entry (DimoCredit.mint callable by anyone to arbitrary `to`), `U-06` oracle/price manipulation & stale/fallback handling, `CHN-04` oracle validation/staleness/push-pull, `U-02` unbacked liability/issuance accounting, `U-08` zero-rounding edge (`amountDimoTokens == 0` accepted)
- **Chains / addresses (Polygon, chainId 137, pinned block 99584868 / timestamp 1798082830):**

| Role | Address |
|---|---|
| DIMO/WMATIC Uniswap V3 pool (token0 WMATIC, token1 DIMO, fee 10000, tickSpacing 200) | `0x41e64a5Bc929fA8E6a9C8d7E3b81A13b21Ff3045` (observationCardinality = 125, observationCardinalityNext = 125; tick 17261 at pin) |
| WMATIC/USDC Uniswap V3 pool used for USD leg (cardinality 1000) | `0xB6e57ed85c4c9dbfEF2a68711e9d6f36c56e0FcB` |
| `TwapV3` DIMO price source (`getAmountUsdPerToken`) | `0x9F69397e4DA560A5189d8cEC1f2c0B6354d48c01` (deployed by DIMO deployer 0x1741.. block 58297985; owner/admin 0x1741..; intervals 1800s) |
| `NormalizedPriceProvider` (primary oracle source = TwapV3) | `0x5d6CF6603f74Dea0037A18456Db4b8093e3FE22c` (deployed by 0x1741.. block 60590953) |
| `DimoCredit` proxy (DCX, non-transferable credit token) | `0x7186F9aC35d24c9a4cf1E58a797c04DF1b334322` (impl `0x73028679c0461f10d870ac0134322523b12bac4f`, deployer 0x1741.. block 58297995) |
| DIMO token (ERC20Votes, 18 decimals) | `0xE261D618a959aFfFd53168Cd07D12E37B26761db` |
| DimoCredit receiver (DIMO proceeds) | `0x62b98e019e0d3e4A1Ad8C786202e09017Bd995e1` (Developer License Admin Safe) |
| WMATIC | `0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270` |

On-chain state at pin: `DimoCredit.dimoCreditRate() = 1000000000000000` (1e15 wei = $0.001 per 1e18 DCX units), `provider() = 0x5d6C...`, `receiver() = 0x62b9...`, `dimoToken() = 0xe261...`; TwapV3 initial `getAmountUsdPerToken() = 10022046749561539` wei USD per DIMO ($0.010022/DIMO); pool initial `observe([1800,0])` succeeds (oldest observation covers >= 1800s).

## Bug

`TwapV3` is the sole price source for `DimoCredit` minting. Its TWAP helper catches **any** failure of `IUniswapV3Pool.observe(secondsAgos)` and silently falls back to the pool's current spot price:

```solidity
// TwapV3.sol
function getSqrtTwapX96(address uniswapV3Pool, uint32 twapInterval) public view returns (uint160 sqrtPriceX96) {
    uint32[] memory secondsAgos = new uint32[](2);
    secondsAgos[0] = twapInterval; // 1800
    secondsAgos[1] = 0;
    try IUniswapV3Pool(uniswapV3Pool).observe(secondsAgos) returns (int56[] memory tickCumulatives_, uint160[] memory) {
        tickCumulatives = tickCumulatives_;
    } catch {
        // return the current price in the event of interval induced error
        (sqrtPriceX96,,,,,,) = IUniswapV3Pool(uniswapV3Pool).slot0();
        return sqrtPriceX96;
    }
    ...
}
```

The DIMO/WMATIC pool has `observationCardinality = 125`. Uniswap V3 only writes an observation when the swap **changes the tick** (`if (state.tick != slot0Start.tick) observations.write(...)` in the verified pool source), and at most once per block timestamp (`Observation.write` returns early if `last.blockTimestamp == blockTimestamp`). An attacker can therefore overwrite all 125 observation slots by executing 125+ **tick-moving** swaps across 125+ consecutive blocks. After that the oldest observation is newer than `block.timestamp - 1800`, so `observe([1800,0])` reverts `OLD`, and `TwapV3` silently returns `slot0()` spot price. The attacker then moves the spot price in the same transaction and calls `DimoCredit.mint`.

`DimoCredit.mint(address to, uint256 amountDimoCredits, bytes data)` is public and computes:

```solidity
(uint256 amountUsdPerDimoTokenWei,) = provider.getAmountUsdPerToken(data); // -> TwapV3 (spot after fallback)
uint256 usdAmountInWei = amountDimoCredits * dimoCreditRate;             // rate 1e15
uint256 amountDimoTokens = usdAmountInWei / amountUsdPerDimoTokenWei;    // tiny when price pumped
_mint(to, amountDimoTokens, amountDimoCredits);                          // transferFrom ignored return; credits added to arbitrary `to`
```

With the manipulated price, `amountDimoTokens` is a small fraction of the real cost, and `DimoCredit._mint` accepts `amountDimoTokens == 0` (no minimum/freshness/positive-amount check, `_dimo.transferFrom` return value ignored). The attacker receives `amountDimoCredits` DCX at arbitrary `to` for near-zero DIMO paid to the receiver.

## Path (all calls unprivileged)

1. Fund a test/attacker EOA with a small amount of WMATIC/DIMO and approve the DIMO pool (or use a contract implementing `uniswapV3SwapCallback`).
2. Across 125+ distinct blocks (Polygon ~2s blocks, ~4–5 minutes), perform tick-moving swaps on pool `0x41e6...` alternating directions with amounts sufficient to move at least one tick (test uses 80 DIMO and 15 WMATIC alternating; 140 swaps). Each swap writes an observation at a new block timestamp and advances/overwrites the 125-slot ring buffer. At the pin, `observationIndex` 47 → 63 after the rotation and the earliest observation is recent.
3. Call `pool.observe([1800,0])` — it reverts (`OLD`, 100-byte Error); `TwapV3.getSqrtTwapX96` catches it and returns `slot0` current price. In the PoC, `TwapV3.getAmountUsdPerToken()` returns `10125259291957296` (spot at that moment) instead of the 30-minute TWAP.
4. In the trigger transaction, buy DIMO with a large WMATIC swap on the same pool to push spot price up. Test uses 300,000 WMATIC (flash-swappable on Polygon; test uses `vm.deal` to model flash capital) → tick moves from 17176 to -37977; `TwapV3.getAmountUsdPerToken()` returns **`2515067540728204634`** wei ($2.515/DIMO), **250x** the initial oracle price.
5. Approve DIMO to DimoCredit and call `DimoCredit.mint(attacker, 1_000_000e18, "")`. `_mint` transfers **`397603636405908681670` wei DIMO (397.603636405908681670 DIMO)** to the receiver and mints **`1000000000000000000000000` DCX units (1,000,000 DCX)** to the attacker.
6. Reverse the pump swap by selling the DIMO received back to WMATIC to repay flash liquidity. Measured test balance changes: WMATIC start (before pump) `500944925872200706095986` → end `498082121091797618520333` (**−2,862.804780403087575653 WMATIC**), DIMO start `5732123992654921396319` → end `0` (includes the 397.6 DIMO paid + DIMO converted back). At implied snapshot prices (DIMO $0.010022, WMATIC $0.056306) the full pump+reverse+mint cost is ≈ **$218.64** (including ≈$3.98 DIMO paid to receiver and ≈$215 pool round-trip fee/slippage at the pump size used). Rotation swaps add ~$1–3 fees/gas; 140 separate Polygon txs cost a few cents at normal gas.
7. Scale the same trigger: minting 10,000,000 DCX (10x) with the same pump costs an extra 3,578.43 DIMO (≈$35.86 at real price), total cost ≈ **$254.5**, vs 10M DCX at on-chain rate $0.001/DCX = **$10,000** face (or $1,000 at the $0.0001 reference in DIMO's filing). The attacker can mint directly to any buyer-controlled `to` address because `to` is a public parameter.

## Before / after state (fork of Polygon deployed code, block 99584868)

| Field | Before | After rotation (140 tick-moving swaps) | After pump (300k WMATIC) | After DimoCredit.mint |
|---|---:|---:|---:|---:|
| Pool tick | `17261` | `17176` | `-37977` | `-37977` |
| Pool `observationCardinality` / index | `125` / `47` | `125` / `63` | `125` / `63` | `125` / `63` |
| `observe([1800,0])` | succeeds | **reverts `OLD`** (Error length 100) | reverts | reverts |
| `TwapV3.getAmountUsdPerToken()` | `10022046749561539` ($0.010022) | `10125259291957296` ($0.010125, spot fallback) | **`2515067540728204634` ($2.515, 250x)** | `2515067540728204634` |
| `DimoCredit.totalSupply` / attacker DCX | 1,654,072.120244745504281897 / 0 | unchanged | unchanged | **+1,000,000 DCX** to attacker (`1,000,000e18` units) |
| Receiver DIMO balance | — | — | — | **+397.603636405908681670 DIMO** (`397603636405908681670` wei) |
| Attacker WMATIC / DIMO after reverse | 500,944.9258722 / 5,732.1239927 | 500,944.9258722 / 5,732.1239927 | — | 498,082.1210918 WMATIC / 0 DIMO |

Initial normal cost of 1,000,000 DCX at the unmanipulated oracle price is `1e24 * 1e15 / 10022046749561539 = 99780.017` DIMO (≈$1,000). The attacker paid only 397.60 DIMO (≈$3.98) for the same 1,000,000 DCX: an unbacked issuance discount of ~250x.

## Economics and realization

- **Direct accounting:** the attacker pays 397.60 DIMO (real value ≈$3.98) instead of 99,780 DIMO (≈$1,000) for 1,000,000 DCX. The protocol loses the DIMO sale value and creates 1,000,000 DCX against a near-zero payment.
- **Measured attack cost (PoC, 1M DCX):** ≈$218.64 including pump/reverse pool fees/slippage and DIMO paid (at block prices); net face-value gain ≈ **$781** at the contract's on-chain DCX rate ($0.001/DCX). At the DIMO filing's stated $0.0001/DCX the 1M tier alone is below the pump cost (~$100 vs $219); scaling to 10M DCX in the same pumped state gives ≈$254 cost vs $1,000 (at $0.0001) / $10,000 (at on-chain rate), so the profit condition is simply enough DCX demand or own service use.
- **Realization caveat (honest):** DCX is non-transferable (`transfer` only TRANSFERER_ROLE; `approve`/`transferFrom` revert). Value is realized by (a) calling `mint(to, …)` directly with `to` = a paying buyer/partner who needs DCX for DIMO data access/services, (b) burning DCX via DIMO identity `ChargingInternal._chargeDcx` for operations (e.g., `MINT_AD_OPERATION` costs 4,000 DCX per aftermarket-device mint, currently 0 for vehicle mint), or (c) selling access/credits off-chain. This is an unbacked protocol-credit issuance / revenue-bypass bug; the on-chain unbacked mint and the 250x price manipulation are proven. No on-chain redemption of DCX to DIMO/cash exists, so realized USD depends on off-chain demand/service usage; the exploit does not require any privileged role.
- **Why the gate is oracle:** trigger requires (1) 125+ blocks of tick-moving swaps (time ~4–5 min; cheap gas) and (2) a spot-moving swap at mint time. No timelock/governance action; capital can be flash-borrowed (e.g., WMATIC via Aave/Balancer) because test reverses the pump swap in the same transaction.

## Reproduction / PoC

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_28/work/dimo/fuzz/test/OracleManipulation.t.sol` (contract `OracleManipulationTest.test_oracleFallbackAfterRotation`)
- Pinned fork block: `99584868` (Polygon); executed against deployed runtime via `forge test --match-test test_oracleFallbackAfterRotation --fork-url https://polygon.gateway.tenderly.co --fork-block-number 99584868 -vv`
- Output log: `work/dimo/evidence/poc.log` (PASS, 1 test; 140 swaps, observe revert 100 bytes, Twap 2,515,067,540,728,204,634 wei; 397,603,636,405,908,681,670 wei DIMO paid; 1,000,000e18 DCX minted; WMATIC loss 2,862.804780403087575653).
- Supporting 2,000-run deployed-token fuzz: `work/dimo/fuzz/test/DimoTokenFuzz.t.sol` (`evidence/dimo_fuzz.log`; transfer conservation + allowance PASS).
- Root-causes to fix: (1) `TwapV3.getSqrtTwapX96` must revert on `observe` failure, never fall back to `slot0`; (2) `DimoCredit._mint` should require `amountDimoTokens > 0`, verify DIMO transfer return/balance delta and enforce fresh oracle data; (3) increase DIMO/WMATIC oracle cardinality and/or enforce minimum observation coverage; (4) cap/guard `mint` oracle deviation.

## Other DIMO value-holding contracts checked (not part of this finding)

Complete lineage in `addresses/dimo.json`: DIMO token proxy/impl on Polygon/Ethereum/Base; DIMO Staking proxy `0xB4538A8D6AFab2849Ef78D08D49Dc1cc5AC2eD83` + 6,776 StakingBeacon contracts holding 14,470,500 DIMO at pin (per-staker beacons; stake/withdraw/transfer accounting; deleted-data `upgradeStake` rounding quirk only self-funded); 6 legacy DIMOVesting contracts (owner 0xCcFa7c808F5b77822e4935a7230F46681c99F4Bc; ~4.39M DIMO; release only beneficiary/owner, revoke/withdraw onlyOwner, committed=balance); legacy Stake `0xaa32...` 300k DIMO (admin-only unstake/mint/revoke); Foundation/treasury Safes (threshold 3/5 etc); DimoCredit DCX; DimoForwarder 10 USDC; AccessControlBetaV1 0x5eaa... stuck 1,039.787 DIMO (no transfer function). No other value-holding family found in 247 deployer creations / 214 code-hash clusters.
