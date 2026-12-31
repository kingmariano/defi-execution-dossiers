# Prynt — pre-seeded Uniswap V2 pair captures the graduation raise via Migrator ratio donation

- **Protocol:** Prynt (prynt.fun), Launchpad on Robinhood Chain (chain id 4663)
- **Primary track:** prediction-launchpad (Launchpad)
- **Verdict:** EXTRACTABLE — HIGH confidence
- **Discovery:** `research/campaigns/remaining-defi-categories/waves/wave_50/results/prynt.json`
- **Workdir:** `research/campaigns/remaining-defi-categories/waves/wave_50/work/prynt/`
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_50/work/prynt/poc/test/PryntExploit.t.sol`
- **CI run:** GitHub Actions run `52391779511` (success, `machine=github-actions`, pinned fork block `148630240`)
- **Artifacts/logs:** `.../work/prynt/ci-artifacts/run-52391779511/audit-ci-w50-prynt-poc2/ci-run-poc2.log`

## 1. Summary

`BondingCurve.migrate()` calls the shared `Migrator.migrate{value: ethForLp}(token, creator, tokensForLp)`
(`0xdA642b73787aEAe0EE539f4eaae46748E7cADeAE`). The Migrator creates/loads the canonical
`token/WETH` Uniswap V2 pair, calls `pair.skim(treasury)`, and then, if the pair already has
LP supply, calls `router.addLiquidityETH(token, tokensForLp, 0, 0, address(this), deadline)`
with `minBase=0`, `minEth=0`. Any unused token/ETH is swept to the treasury after the call.
Crucially, the Migrator trusts the **existing pair reserve ratio** and has no requirement that
the pair be unseeded or that new liquidity be added at the curve's final price.

An attacker can pre-create the canonical `token/WETH` pair and seed it with a small amount
of **token and an ETH-heavy** amount of WETH (e.g. `1 token : 4.25 ETH`, easily owned because
`oldLP = sqrt(1e18 * 4.25e18)`). At graduation, `router.addLiquidityETH` sees the skewed ratio,
uses only a tiny fraction of the curve's `tokensForLp` (≈1 token) and the full unlocked ETH
raise, refunding the remaining ~206.9M tokens to the Migrator (which sweeps them to Treasury),
while minting new LP to the Migrator which is then sent to `0xdead`. The attacker's old LP
gets ~50% of the resulting pool; burning it returns the attacker's 4.25 ETH seed plus ~50% of
the tiny deposited token side, and the attacker then sells a cheaply acquired token inventory
into the remaining dead-LP pool to realize the **entire ~4.25 ETH curve raise**.

The PoC at the pinned block shows attacker net profit **4.243850394136865120 ETH** on the
`VITALIK` curve (`token=0xA8ff...`, `curve=0xc0c5...`) after an ordinary 10 ETH buy from a
separate account completed the curve (victim spent `4.242924097241591125 ETH`).

## 2. Deployments / addresses (Robinhood Chain, chain id 4663)

| Role | Address | Evidence |
|---|---|---|
| LaunchpadFactory v1 | `0x5c0cdFA92C6645b6ee83e686598DbC29260F885d` | verified source, constructor args, 9 TokenCreated |
| LaunchpadFactory v1b (unused) | `0xd182517c4C966aA380537276F30Ff48146c09dA6` | verified, tokenCount=0 |
| LaunchpadFactory v2 | `0x61Aac3231b772f3C4aD63beDBdD45A0Ba9879dCc` | verified, tokenCount=4 |
| BondingCurve impl v1 | `0xf5E047f67437e2368bFdc5235B4b09958Fd52aB9` | factory `CURVE_IMPL`, verified source attached |
| BondingCurve impl v1b | `0xAe478E8599B5E1e5Ad6eACeb923d98Cb3369d127` | verified |
| BondingCurve impl v2 | `0x23874D0ffa094939dfdFF0FaceCEA80C91146814` | verified |
| LaunchToken impl v1 | `0x179e0a8f8DFF93eA421D21BC9c2CA777AfeAC68a` | factory `TOKEN_IMPL` |
| LaunchToken impl v1b/v2 | `0x06e20E2D75c062144AeAE0062429ECc915791115` | verified |
| FeeManager v1 | `0x181e56B1d5BBf2A17089e4aAa576EAeCEeE1Ee40` | deployed, unverified bytecode |
| FeeManager v2 | `0xa849B0083a1De360241f49fcE9203018FD1be8A4` | verified |
| Migrator (all versions) | `0xdA642b73787aEAe0EE539f4eaae46748E7cADeAE` | verified factory immutable / decompiled |
| LaunchpadRegistry | `0xBf1EA74866A28aCB1ccC169383cC3c1A7bd2a1FC` | verified |
| Treasury | `0xCE1d15eC90738F9cd60fE4f8239a10eFb056eEa1` | verified source |
| Uniswap V2 Router | `0x89e5db8b5aa49aa85ac63f691524311aeb649eba` | verified `UniswapV2Router02` |
| Uniswap V2 Factory | `0x8bceaa40b9acdfaedf85adf4ff01f5ad6517937f` | router `factory()`, Migrator immutable |
| Tested VITALIK token | `0xA8ffc8eF61c43569166C877fc6A385c0e82c38f5` | TokenCreated blk 6378110 |
| VITALIK curve | `0xc0c5f6D32B9841b76B63FC10d0Ea82DBf84f8225` | TokenCreated blk 6378110 |
| VITALIK pre-seeded pair | `0xea09A6CFECBA6499e098C699f94c96B65B3aFa95` | created in PoC by Uniswap V2 factory |

Full lineage (18 launches across v0/v1/v1b/v2, deployers `0x6aBE...` and `0x2924...`) is in
`address_discovery.lineage` of `results/prynt.json` and `addresses/prynt.json`.

## 3. Bug and path

1. **Before graduation**, an unprivileged attacker buys a small amount of the coin on the curve
   (`buy`) and pre-creates the canonical `token/WETH` pair with `UniswapV2Factory.createPair`.
   Attacker adds ETH-heavy liquidity (1 token + 4.25 ETH) and receives `oldLP = sqrt(1e18 * 4.25e18) - 1000`.
2. A normal user buys the remaining curve tokens (`complete = true`) and pays ≈4.25 ETH into
   `BondingCurve.realEthReserve`.
3. Anyone calls `BondingCurve.migrate()`. `Migrator` sees `pair.totalSupply() != 0` (pre-seeded),
   calls `router.addLiquidityETH(token, 206,900,000e18, 4.25 ETH, 0, 0, Migrator, now)`.
   At the pre-seeded 1 token : 4.25 ETH ratio, Uniswap's `addLiquidity` uses only ~1.000263
   token with all 4.25 ETH; the ≈206.9M token remainder is refunded to the Migrator and swept
   to Treasury. The Migrator receives new LP ≈`oldLP` (because the ETH ratio is the limiting
   side) and sends it to `0xdead`.
4. Attacker burns `oldLP` via `router.removeLiquidity`: receives their 4.25 ETH seed back plus
   ≈1 token (50% of the now-tiny live token reserve). The dead LP retains the other ≈1 token
   and the 4.25 ETH raise.
5. Attacker swaps the cheap pre-bought token balance (≈663 tokens in the PoC) into the
   dead-LP pool; because the pool token reserve is only ~1 token, the swap returns almost all
   of the remaining 4.25 ETH. Net attacker profit ≈4.24 ETH.

**Root cause:** `Migrator.migrate` does not enforce that the pair has no existing LP supply
or bind the accepted pool price to the curve's final price / a TWAP; it treats any existing
pair's `totalSupply` and reserve ratio as legitimate and uses `minAmount=0`. `pair.skim` only
removes *excess* balances above reserves and cannot detect a seeded LP position.

## 4. Before / after state (pinned fork block 148630240)

| Quantity | Before PoC | After migration / attack |
|---|---:|---:|
| VITALIK curve real ETH reserve | 0.049772106571124903 ETH | 0 (graduated, migrated) |
| VITALIK curve real token reserve | 757,976,791,791,585,549,796,714,763 | 0 (complete) |
| Seed pair reserves | 1 token / 4.25 WETH (pre-seeded by attacker) | post-migration `8.500267952840300116 WETH / 2.000063047727129439 token` |
| Attacker old LP | `2,061,552,812,808,829,274` | burned on removeLiquidity |
| Victim ETH spent | — | `4.242924097241591125 ETH` |
| Attacker net profit | — | **`4.243850394136865120 ETH`** |

CI trace/evidence: `testExploit()` passes with:
```
attacker_tokens_bought: 663422533004694524279
attacker_old_lp: 2061552812808829274
victim_eth_spent: 4242924097241591125
post_migration_reserve0: 8500267952840300116
post_migration_reserve1: 2000063047727129439
tokens_captured_from_pair: 663422533004694523794
attacker_profit_wei: 4243850394136865120
```

## 5. Economics / gate

- **Capital:** attacker locks 4.25 ETH as the ETH-heavy seed for the interval between
  seeding and the victim completing the curve; the 4.25 ETH is returned on `removeLiquidity`
  in the same attack sweep. Only ~0.000001 ETH is spent to buy the pre-position token
  inventory. With a flash loan or same-block seeding after `complete`, the seed capital is
  temporary. Gas on Robinhood Chain is ETH-denominated and small relative to 4.24 ETH.
- **Profit:** ≈4.24 ETH per graduated coin (≈$6.6k at the observed chain exchange rate
  1555.97 USD/ETH), bounded only by the raise and the attacker's ability to acquire enough
  tokens cheaply on the curve before graduation. The attacker extracts the curve raise and
  leaves the dead LP with near-zero ETH.
- **Timing gate:** the attack requires the curve to become complete (by organic buyers or
  after the attacker's seed is in place) and `migrate()` to be called. `migrate()` is
  permissionless, and all live Prynt v1/v2 curves currently have <0.05 ETH raised at block
  148630240; the trigger is any coin reaching completion. The PoC demonstrates the path
  with a normal buyer completing the curve.

## 6. Fix guidance

Bind migration to a fresh/empty pair or to the curve's final token/ETH ratio and reject
non-trivial pre-existing LP (e.g., require `pair.totalSupply() == 0` before liquidity add, or
add liquidity via a mint that does not honour existing reserve ratios / use a protocol-owned
pool factory). At minimum compute and enforce `amountTokenMin`/`amountETHMin` against the
expected ratio and do not accept an attacker-owned pre-existing LP supply.

## 7. Reproduction

```bash
# Local or CI (CI uses the public Robinhood RPC exposed as ROBINHOOD_RPC)
forge test --root research/campaigns/remaining-defi-categories/waves/wave_50/work/prynt/poc \
  --fork-url https://rpc.mainnet.chain.robinhood.com \
  --fork-block-number 148630240 \
  --match-test testExploit -vvv
```

The source and ABI evidence for the deployed contracts is in
`work/prynt/source/` and `work/prynt/raw/`; the CI log is in the artifact path above.
