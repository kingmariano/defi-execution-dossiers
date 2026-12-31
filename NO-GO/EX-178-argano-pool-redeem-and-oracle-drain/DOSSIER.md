# Argano — missing-decimals `redeem` drain + manipulable PairOracle TWAP drains three live pools

- **Protocol:** Argano (DefiLlama `Synthetics`, track `basis-options`, queue rank 1254, wave 26 agent 2)
- **Chain:** Polygon (`chain_id` 137); one deployment family, 606 contracts created by two deployer EOAs.
- **Pinned block:** **99,577,324** (Polygon; timestamp `1798071553` / 2026-12-24 UTC). All PoCs use this exact fork block.
- **Verdict:** **EXTRACTABLE — HIGH** (net-positive after gas on all three live pools; deterministic Foundry fork PoCs pass).
- **No EX number assigned** (parent assigns campaign EX IDs from EX-01).
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_26/work/argano/fuzz/test/Attack.t.sol`
- **PoC logs:** `research/campaigns/remaining-defi-categories/waves/wave_26/work/argano/evidence/attack_poc.log`
- **Address set / lineage:** `research/campaigns/remaining-defi-categories/addresses/argano.json`, `work/argano/lineage_clusters.json`
- **Related files:** `work/argano/fuzz/test/Probe.t.sol`, `Probe2.t.sol` (state/oracle probes), `addresses/argano.json` (all 606 contracts, 131 code-hash clusters)

## 1. Live value-holding family at the pinned block

The DefiLlama adapter (`projects/argano/index.js`) lists only `factory=0xdAc31E70c2C4Fea0629e85e7B67222127A8672d8`, `usdtPool=0x250EFcd45D9f83036f2D403223c7cCb2E1e9D00b` and `wbtcPool=0x610094adF401626D6B62df62bF6E67A7A6E22043`. Lineage sweep of the two deployers (`0x15feec5ebfcb2b6403f1de5b93c0d5933edf5be0`, 509 creations; `0x105d083b04dbc78bd75d999cd3af34890dba1c0d`, 97 creations; both EIP-7702 delegated EOAs at the block) found **606 contracts / 131 runtime code-hash clusters**: 33 `Pool`s, 32 UniswapV2Factory clones, 79 Treasuries, Dollar/Share tokens, AGOLiquidity, Foundry, SingleChef, oracle variants and Timelock. Value scan over all 606 contracts found the **missing live pools** below.

| Contract | Role / source | Asset at pin | Balance at pin (raw) | Status |
|---|---|---:|---:|---|
| `0xc477EB0071f9BB9cf17b6364d5d2b9EE4540e8F5` | Pool (cluster `0773d151b3cf4522`, 8,595 B, **buggy redeem**) | USDT `0xc2132D05D31c914a87C6611C10748AEb04B58e8F` | **344,749** (0.344749 USDT) | live, `migrated=false`, `mint_paused=false`, `redeem_paused=false`, oracle `0x02cFfcB9…` |
| `0x941256B916aDD1e0939C955c5c621768F83E5ed0` | Pool (cluster `820d9df8f8eac53c`, 8,619 B, normal formula) | USDT | **334,671** (0.334671 USDT) | live, same treasury `0x9ad9960C…`, oracle `0x02cf…` |
| `0x9341755A2DC178c1278B5cB701e8436187c1A881` | Pool (cluster `820d9df8f8eac53c`, 8,619 B) | WBTC `0x1BFD67037B42Cf73acF2047067bd4F2C47D9BfD6` | **1,037 sats** (0.00001037 WBTC) | live, treasury `0xABF0480D…`, oracle `0x7F8cAbCf…` |
| `0x250EFcd45D9f83036f2D403223c7cCb2E1e9D00b` | adapter-listed Pool, `migrated=true` | USDT | 104,040 = `unclaimed_pool_collateral` | liabilities only; `collectRedemption` pays original redeemers only |
| `0x610094adF401626D6B62df62bF6E67A7A6E22043` | adapter-listed Pool | WBTC | 313 sats | treasury `globalCollateralValue()` reverts, mint/redeem bricked |
| `0x9ad9960C788a5345ac37bE638a5593b8e00f8982` | old Treasury (2, 18841 B) for 0xc477/0x941256 | – | – | `collateral_ratio_paused=false`, `effective_collateral_ratio=668003`, `target_collateral_ratio=1000000`, fees 3000/4000 (1e6) |
| `0xABF0480DF2E9876C373CD6d6C963E95447BF750C` | old Treasury for 0x934175 | – | – | `collateral_ratio_paused=true`, `effective_collateral_ratio=1000000`, fees 3000/4000 |
| `0xdAc31E70c2C4Fea0629e85e7B67222127A8672d8` | adapter UniswapV2Factory (9 pairs) | WMATIC/WBTC/etc in pairs | ~18.45 WMATIC + 36 sats WBTC via reserves | standard V2 pairs; not the exploit path |

Dollar/share tokens for the live pools: `Dollar 0xb98084b918e0F5C769a2BfC1DC820b4515Dd696E` (totalSupply 2.991 AGOUSD), `Share 0xd56776cd7F9fBa8c8906A78B69f8d9E5CD7873EC` (5,000 CNUSD), `Dollar 0x8082E780047C0bde420DD730AD3C0D7659a58027` (totalSupply 0.0001097 AGOBTC), `Share 0x889885a037CaFdf4Df6a368D0A3CB3e27198e6c0` (50 CNBTC). 99.9% of dollar/share supply is held by team EOAs (token Transfer-log holders: 0xb980 held by 0xf8cfd… 1.991 AGOUSD and 0x0083… 0.999999999 AGOUSD; 0x8082 held by deployer 0x15feec… 0.0000997 AGOBTC and 0x0083… 0.0000099999 AGOBTC); no liquid external pair was found on QuickSwap/SushiSwap V2 for WMATIC/USDT/USDC/WETH quote assets at the pin.

## 2. Bug A — `Pool.redeem` misses the `10**missing_decimals` divisor on 8 pools (direct drain, no oracle work)

Clusters `0773d151b3cf4522` (2 pools, incl. `0xc477`) and `93c4b9aedd6837ec` (6 pools) use the 8,595-byte Pool source. Diff against the verified 8,619-byte Pool (`0x250` source, `contracts/argano/Pool.sol` in `work/argano/fuzz` / `epoch_src` reference) is one missing denominator:

```solidity
// buggy 8,595-byte Pool (0xc477, cluster 0773 / 93c4):
uint256 _collateral_output_value =
    _dollat_value_post_fee * _effective_collateral_ratio / PRICE_PRECISION;      // missing / (10**missing_decimals)
// normal 8,619-byte Pool (0x941256, 0x934175):
uint256 _collateral_output_value =
    _dollat_value_post_fee * _effective_collateral_ratio / (PRICE_PRECISION * (10**missing_decimals));
```

With USDT (`decimals=6`, `missing_decimals=12`) this inflates the USDT collateral payout by **1e12×** before the balance cap. `Pool.redeem` checks only `_collateral_output_amount <= collateral.balanceOf(this) - unclaimed_pool_collateral`, so a dust burn drains the whole pool balance:

- `d=516` raw wei of AGOUSD (5.16e-16 tokens) burned at pinned state (`D=998,899,999`, `P=998,900`, `e=668,003`) yields `343,352` raw USDT (`0.343352` USDT).
- To obtain `d=516` wei AGOUSD, `mint(1,0,0)` with **1 raw USDT (0.000001 USDT)** collateral mints `997,000,000` raw wei AGOUSD (test log). Cost 1 raw USDT; payout 343,352 raw USDT.

**PoC result (fork block 99,577,324):** `test_usdt_p1_missing_decimals_bug()` — attacker USDT `1,000,000 → 1,343,351` raw (`profit = 343,351` raw = **0.343351 USDT**), pool USDT `344,749 → 1,398` raw. Gas used `1,681,681` (at 280 gwei = 0.472 POL ≈ $0.0265 at POL $0.0562). Net ≈ **+$0.316**.

Same-code pools in `0773`/`93c4` with zero collateral at pin: `0xfb9c41ab…` and other 8,595-byte cluster pools; only `0xc477` held collateral.

## 3. Bug B — public `PairOracle.update()` + 10-minute TWAP on dust Uniswap pairs drains `0x941256` and `0x934175`

`Treasury.updateOracles()` is public and `CustomTokenOracle.consult()` reads `PairOracle.consult(customToken, 1e6) * Chainlink collateral/USD`. Each PairOracle is a Uniswap V2 cumulative-price TWAP with `PERIOD=600s` over a dust pair, with `PairOracle.updateRequiered()` true at the pin (last updates 2026-02-08 / 2022-01-03). The pair reserves are dust (`1e9` AGOUSD vs `1` USDT wei; `1` WBTC sat vs `1e8` AGOBTC wei). Four facts make the TWAP fully manipulable by an unprivileged actor:

1. `PairOracle.updateIfRequiered()` and `Treasury.updateOracles()` are permissionless; `Pool.mint` / `Pool.redeem` call `updateOracles()` at entry, so any attacker call updates the oracle to the attacker-manipulated reserve ratio.
2. Reserves can be changed by simply `transfer`ing the synthetic dollar to the pair + calling public `pair.sync()` (no LP tokens required).
3. A new oracle average can be set every 600s: (i) trigger baseline update at t0, transfer synthetic dollar to pair + `sync` in the same block; (ii) wait 601s and invoke any pool action -> oracle = new low ratio; (iii) donate the collateral token to pair + `sync`; (iv) wait 601s -> oracle = high ratio.
4. `Pool.redeem` still uses the **stored** `effective_collateral_ratio` from Treasury (`668,003` for the USDT pools, `1,000,000` for WBTC) — no need to call `refreshCollateralRatio`; `mint` uses `target_collateral_ratio = 1,000,000`.

Oracle values at pinned block and after first public update (probe logs `Probe.t.sol`, `Probe2.t.sol`):
- USDT treasury `0x9ad9960C…`: `D stale = 124,256,418`; after `updateOracles()` `D = 998,899,999` (~$998.9/AGOUSD), `P = 998,900`, `e = 668,003`; pair 0x29D241… reserves `(1e9, 1)`.
- WBTC treasury `0xABF0480D…`: `D stale = 46,989,640,838`; after `updateOracles()` `D = 1,336,278,128,659` (~28.4× WBTC price), `P = 46,989,687,828`, `e = 1,000,000`; pair 0x35195c… reserves `(1, 1e8)`.

### 3a. USDT pool `0x941256` PoC (fork 99,577,324)

1. Baseline `updateOracles()`; mint seed at `D=998,899,999` using `cSeed=1,003` raw USDT -> `dSeedMinted=999,991,001,001` raw AGOUSD.
2. Transfer seed AGOUSD to pair `0x29D241…` + `sync()` -> reserves `(1,000,991,001,001, 1)`; warp `+601s`, call `updateOracles()` -> `D low = 997,910` (~$1).
3. Mint main at low price: `cMain=1,009` raw USDT -> `1,006,971,009,088,094` raw AGOUSD.
4. Transfer `999` raw USDT to pair + `sync()` -> reserves `(1,000,991,001,001, 1000)`; warp `+601s`, call `updateOracles()` -> `D high = 997,911,069` (~$998.9).
5. Redeem `505,035,340,745,807` raw AGOUSD; wait `collect_redemption_delay` and call `collectRedemption()`.
6. **Result (test log):** attacker USDT `1,000,000,000 → 1,000,332,671` raw; **profit = 332,671 raw = 0.332671 USDT**; pool USDT `334,671 → 1,001` raw. Gas `2,943,716` ≈ 0.825 POL ≈ $0.0464; net ≈ **+$0.286**. Two 10-minute waits, capital <0.01 USDT.

### 3b. WBTC pool `0x934175` PoC (fork 99,577,324)

1. Baseline `updateOracles()` (`D=1,336,278,128,659`, `P=46,989,687,828`); mint `cSeed=29` sats WBTC of seed AGOBTC (`dSeedMinted=10,167,141,218` raw).
2. Transfer seed AGOBTC to pair `0x35195c…` + `sync()` -> reserves `(1, 10,267,141,218)`; warp `+601s`, update -> `D low = 45,767,016,150` (~0.974× WBTC price).
3. Mint `cMain=209` sats WBTC at low price -> `2,138,557,421,866` raw AGOBTC.
4. Donate `9` sats WBTC to pair + `sync()` -> reserves `(10, 10,267,141,218)`; warp `+601s`, update -> `D high = 457,670,584,414` (~9.74× WBTC price).
5. Redeem `1,313,287,011,957` raw AGOBTC; after delay `collectRedemption()`.
6. **Result (test log):** attacker WBTC `10,000,000 → 10,001,026` sats; **profit = 1,026 sats = 0.00001026 WBTC**; pool WBTC `1,037 → 2` sats. Gas `2,611,268` ≈ 0.732 POL ≈ $0.0411; WBTC value at pin $46,979.74 → profit $0.482; net ≈ **+$0.441**. Two 10-minute waits, capital ~250 sats ($0.12).

## 4. Before / after state summary (pinned block 99,577,324)

| Target | State before | State after exploit | Attacker raw gain | Attacker start→end |
|---|---:|---:|---:|---:|
| Pool `0xc477` (Bug A) | USDT 344,749 | USDT 1,398 | 343,351 USDT raw | 1,000,000 → 1,343,351 |
| Pool `0x941256` (Bug B) | USDT 334,671 | USDT 1,001 | 332,671 USDT raw | 1,000,000,000 → 1,000,332,671 |
| Pool `0x934175` (Bug B) | WBTC 1,037 sats | WBTC 2 sats | 1,026 sats | 10,000,000 → 10,001,026 |
| Treasury oracle USDT | stored D 124.256e6, e 668003 | Dlow 997,910 / Dhigh 997,911,069 | – | – |
| Treasury oracle WBTC | stored D 46.99e9, e 1,000,000 | Dlow 45,767,016,150 / Dhigh 457,670,584,414 | – | – |

Total unprivileged extraction at the pin: **~0.676 USDT + 0.00001026 WBTC ≈ $1.158**, gross gas (separate simple txs/tests, upper bound ~7.24M gas) **~2.03 POL ≈ $0.114** at 280 gwei / POL $0.0562, **net ≈ +$1.04**. A 256-run Foundry fuzz test (`testFuzz_bugA_anyCollateralExtracts`, c=1..200,000 raw USDT) also passes on fork: attacker net gain stays 343,749 raw USDT regardless of c. Each individual exploit is independently profitable; Bug A is one mint+redeem+collect (no 600s waits). Profits may vary with USDT/WBTC price; WBTC leg remains positive while WBTC > ~$9,000/BTC; USDT legs remain positive while gas/POL stays below ~$4–5 per POL.

## 5. Exploit path summary

**Bug A (single transaction pair, no authorization):**
1. `attacker.approve(USDT, pool 0xc477, 1)`; `pool.mint(1, 0, 0)` -> `d = 997,000,000` raw AGOUSD.
2. `dRedeem = (collateralBalance - margin) * 1e9 * P / (996 * D * e) = 516` raw wei AGOUSD.
3. `pool.redeem(516, 0, 0)` -> credits `343,352` raw USDT (buggy formula; balance check passes).
4. `vm.roll(+2); pool.collectRedemption()` -> attacker receives `343,352` raw USDT.

**Bug B (TWAP manipulation, no authorization):**
1. Same-block: `treasury.updateOracles()` (public) then `pool.mint(cSeed,0,0)` to obtain seed synthetic dollar; transfer seed to the dust Uniswap pair and `pair.sync()`.
2. Warp >600s; `treasury.updateOracles()` (or first `pool.mint` updates) -> low oracle; mint cheap synthetic dollar at low `D` (target CR=100%).
3. Same block: transfer collateral token to pair and `sync()`; warp >600s; `updateOracles()` -> high oracle; `redeem(mintedDollar)` at high `D` and stored `effective_collateral_ratio`; after `collect_redemption_delay` call `collectRedemption()`.

## 6. Risks / caveats

- Tiny absolute value (sub-$2 total across three pools) on mainnet; the material fact is the live, unprivileged drain of **100% of the pools' collateral**; also `Argano` has other dormant Pool/Treasury clones that could be funded later with the same bug (8 pools in buggy clusters).
- Oracle legs require two 600-second waits and `pair.sync()`; a third party calling `updateOracles()` at the wrong moment or moving pair reserves can alter the TWAP. An attacker should use private orderflow/atomic helper and re-check `D` after update; fork tests use exact timestamps (`+601s`) at fixed block.
- Pool `0x941256` and `0x934175` share the treasury/pool registration; drains are independent.
- Admin/governance paths (owner/strategist/timelock = EOAs `0x998347…`, `0xed7c5f…`, `0x15feec…`) are excluded from the verdict; only public `Pool.mint/redeem/collectRedemption`, public `Treasury.updateOracles`, and public pair `sync/transfer` are used.
- The `effective_collateral_ratio` is stale (`668,003` vs live `calcEffectiveCollateralRatio()`=1,826 before update and 227 after update at the pinned oracle price) — this stale high ratio is what makes the USDT Bug B profitable; if someone calls public `refreshCollateralRatio()` before the attack, USDT Bug B becomes unprofitable (but Bug A still drains `0xc477` and WBTC Bug B still uses e=1e6).

## 7. Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_26/work/argano/fuzz
POLY_RPC=<Polygon archive RPC> forge test --match-path test/Attack.t.sol -vv
# Fork target: Polygon block 99577324 (archive RPC); tests fork in setUp
```
Tests: `test_usdt_p1_missing_decimals_bug` (Bug A), `test_usdt_exploit_p2` (Bug B USDT), `test_wbtc_exploit` (Bug B WBTC). All three pass; logs in `../evidence/attack_poc.log`. No mainnet broadcasts, no private keys were used.
