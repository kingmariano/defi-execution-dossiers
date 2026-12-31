# Metropolis DLMM Vaults — spot-oracle deposit inflation (WBTC/USSD OracleRewardVault)

**Protocol:** Metropolis DLMM Vaults (Metropolis Maker Vaults, Sonic chain 146)
**Track / bug class:** farm-leverage / FARM-05, FARM-14, U-06 (share pricing via manipulable spot oracle)
**Verdict:** EXTRACTABLE (HIGH)
**Pinned block:** Sonic 84410925
**PoC:** `research/campaigns/remaining-defi-categories/waves/wave_8/work/metropolis-dlmm-vaults/fuzz/test/MetropolisExploit.t.sol`
**PoC output:** `research/campaigns/remaining-defi-categories/waves/wave_8/work/metropolis-dlmm-vaults/evidence/poc_exploit_output.log`

## Short summary

Metropolis Maker Vaults value deposits with `OracleHelper.getPrice()` = `DexLens.getTokenPriceNative(X) / DexLens.getTokenPriceNative(Y)`.
The deployed DexLens (`0x189F...` -> impl `0xe640...`) has **no Chainlink/API3 data feeds** for any of the vault pair tokens; it prices tokens from weighted averages of **spot** Liquidity Book active-bin reserves and Uniswap-V2 reserves across Metropolis V2.2/V1 pools of `token/wS` (`_getNativePriceAnyToken`). The only guard on share minting is a 5% deviation check against the depositing vault's own 120-second TWAP (`OracleHelper._checkPrice`, deviationThreshold=5). Because the price source can be a *different* pool than the vault's own pair (or even the same pair's spot activeId while the TWAP lags), an attacker can move the lens price by ~4.9% in one transaction, deposit the now-overvalued token, revert the pool price, and extract value from existing LPs.

The largest **unpaused** vault is `0xfE072C9cAA8C01FFD21eC4534E6d07F42c6c036B` (WBTC/USSD, `isDepositsPaused=false`, balances ~0.0294 WBTC + 220.19 USSD). Its oracle prices:
- WBTC in wS: 99.97% weight from LB pair `0xf7eC55273d2Af90aCf56083B60de257D17DF15Ac` (WBTC/wS binStep 20), activeId 8407357 at block 84410925.
- USSD in wS: 99.87% weight from pair `0x361F5533...` (USSD/wS).
- Vault price = lens WBTC / lens USSD; vault TWAP check uses pair `0xa045679245701B148563B6699035E000A8cBd420` (WBTC/USSD).

Selling **10,000 sats WBTC** (≈$4.5) on WBTC/wS pair `0xf7eC...` moves activeId 8407357→8407332 and lowers lens WBTC price by **4.87%** (to 95.13% of original), which passes the vault's 5% lower bound. Depositing 20,000 USSD while USSD is thus over-valued by 4.87% mints shares at the inflated USSD price; restoring the WBTC/wS price with the wS received costs only ~14 sats WBTC (<$0.01) in round-trip slippage/fees. After operator rebalance and queued withdrawal, the attacker receives 0.02746859 WBTC + 18,816.40 USSD for 20,000 USSD + 0.001 WBTC input: **net profit 57.66 USSD (≈$57.66)**.

## Addresses (Sonic, chain 146)

| Role | Address |
|---|---|
| Vulnerable vault (WBTC/USSD, impl current `0xe19B...`) | `0xfE072C9cAA8C01FFD21eC4534E6d07F42c6c036B` |
| Vault strategy | `0xA4bbA2e13b694b4001F9c27Fed821cad93B78194` |
| Vault LB pair | `0xa045679245701B148563B6699035E000A8cBd420` |
| Vault oracle helper | `0x504E0a7F328A3e89d76F4E41F6956Be4fC81f682` |
| Manipulated LB pair (WBTC/wS, binStep 20) | `0xf7eC55273d2Af90aCf56083B60de257D17DF15Ac` |
| DexLens price oracle (proxy/impl) | `0x189F3FAEE49F744b76dC0B2549a20146E836aa37` / `0xe640b1ad57fdadf8aa60d715a455b40eb374d90b` |
| OracleLensAggregator data feeds | `0x4d8aa26c2d90929e507fe9472cf2a4061e668b26` (WBTC), `0x35e59ca26d152215fbfed6fb20ea1f3c7b2cdd53` (USSD) |
| VaultFactory proxy / impl | `0x197d40B36677248E82939f96930bf4E7Fe8aD1c2` / `0x920b7adf83423283c2d1291cbf3d44dd56a80636` |
| Vault operator | `0x0F25e8280fB6a342c6bc54AF56d25c6e4ca0dAc0` (EOA; only used in PoC to simulate the next legitimate rebalance) |
| WBTC / USSD / wS | `0x0555E30da8f98308EdB960aa94C0Db47230d2B9c` / `0x000000000eCcFf26B795F73fb0A70d48da657fEf` / `0x039e2fB66102314Ce7b64Ce5Ce3E5183bc94aD38` |

## Vulnerability path (step-by-step)

1. **Pre-state (block 84410925):** vault strategy balances `X=2,940,232` sats WBTC, `Y=220,185,559,339,861,938,509` wei USSD; `totalSupply=2,424,887,813,020,743,269,638,453,852`; `isDepositsPaused=false`; oracle params `deviationThreshold=5, twapPriceCheckEnabled=true, twapInterval=120`.
2. **Price surface:** `OracleVault._previewShares` at `0xfe07...` calls `OracleHelper.getPrice()` (via `getOracleHelper`), which calls `OracleLensAggregator.latestRoundData()` on both feeds; each feed calls `DexLens.getTokenPriceNative(token)`. Because `DexLens.getDataFeeds(token)` is empty for WBTC and USSD, `DexLens._getNativePriceAnyToken` sums spot LB `activeId` prices weighted by active-bin reserves (`_getLbBinReserves`). Adding the 0.01% WBTC/wS pair `0xf7eC...` (100-ish sats per bin) dominates WBTC's price (99.97% weight).
3. **Manipulate:** transfer 10,000 sats WBTC to `0xf7eC...` and call `swap(true, attacker)` (sell WBTC for wS). ActiveId drops 8407357→8407332, lens WBTC price drops from 1,857,547,460,907,354,885,829,192 to 1,767,085,816,163,554,488,759,519 (95.13% = −4.87%). The vault's `checkPriceInDeviation()` compares this lens price against the 120s TWAP of the separate WBTC/USSD pair `0xa045...` (unchanged), so it passes (>=95%).
4. **Deposit overvalued token:** call `vault.deposit(0, 20_000e18, 0)`. `previewShares` returns 32,681,878,771,633,238,081,155,574,947 shares; `effectiveY=20,000e18` is transferred to the strategy. Because USSD is 4.87% overvalued in WBTC terms, the attacker receives ~4.87% excess share of the existing WBTC side.
5. **Restore price:** transfer the 179.933708311796394352 wS received back to `0xf7eC...` and call `swap(false, attacker)`; activeId returns to 8407356 and lens WBTC price to ~1.8538e24 (near original).
6. **Exit:** wait 600s cooldown, `queueWithdrawal(shares, attacker)`, then the operator's next normal `rebalance(0,0,0,0,0,0,"")` calls `executeQueuedWithdrawals()` (the PoC pranks the existing operator only to simulate that external rebalance; no operator privilege is required for the attack). `redeemQueuedWithdrawal(round, attacker)` pays `2,746,859` sats WBTC and `18,816,402,643,054,694,778,887` wei USSD (18,816.4026 USSD).
7. **Profit:** initial attacker value = 100,000 sats WBTC (0.001 WBTC) + 20,000 USSD = **20,045.1901 USSD** at pre-manipulation lens price (45,190.01 USSD/WBTC). Final value = 2,846,757 sats WBTC (0.02846757 WBTC) + 18,816.4026 USSD = **20,102.8546 USSD**. Net **+57.6645 USSD (≈$57.66)**. Round-trip manipulation cost (WBTC sold/bought back) is ~14 sats ≈ $0.006; Sonic gas negligible. The remaining ~$1420 of WBTC in the vault is reachable by using a smaller/larger deposit; with this single deposit the attacker captures ~93% of the existing vault shares.

## Economics

- Deposit size 20,000 USSD (capital lockup until next operator rebalance + 10-min cooldown); max theoretical extraction at 4.87% price error is ~4.63% of existing X-side value (1,331 USSD ≈ $61.7); observed net +57.66 USSD after manipulation round-trip.
- Because the vault's oracle has no deviation limit tighter than 5% and the lens price is spot-derivable from thin LB pairs, the same attack applies to every unpaused Maker Vault whose deposit token can be overvalued via its token/wS long-tail pool. At block 84410925 there were 41 unpaused vaults with ~$2,536 TVL in strategy balances; ~$1,553 in the WBTC/USSD vault alone; estimated aggregate max capture ~4.76% × larger side ≈ $99. Paused vaults (`isDepositsPaused=true`, including the four largest ~$150k) revert deposits via `depositsAllowed` and are not directly exploitable this way.
- Non-realizable secondary observations: public `DCAHubCompanion`/permit2 sweeper balances are dust; old vault implementation 579e/19d8/ee17 holders do not expose an unprivileged entry; no paused-vault bypass found.

## Risks / caveats

- Operator rebalance timing: queued withdrawal only settles on the next `rebalance` (or `setStrategy`/emergency); the PoC uses the existing operator EOA to simulate the next rebalance, not as a privilege. If no future rebalance occurs (operator abandoned), funds remain queued (recoverable via cancel/rebalance) and extraction requires waiting for rebalance. At the pinned block, the vault had `lastRebalance` recent and active operator `0x0F25...`.
- Price movement can be achieved with ~$4.5 of WBTC and ~$0.01 round-trip cost on the thin WBTC/wS LB pair; manipulating the larger USDC/WETH pairs is more expensive, so the WBTC/USSD vault is the cleanest target.
- Deviance from fair value uses the pre-manipulation lens price; if market price differs from lens price, attacker P&L shifts accordingly, but the manipulation gain from share inflation is structural.

## Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_8/work/metropolis-dlmm-vaults/fuzz
flock -w 240 /tmp/phase6-heavy-2.lock -c 'forge test --match-test test_oracleManipulationExtraction -vv'
```
Harness uses `vm.createSelectFork("https://rpc.soniclabs.com", 84410925)`; `deal` only supplies the attacker's starting WBTC/USSD capital (model capital, no state change to protocol logic). Key logs: manipulated price ratio `9513` bps, `previewShares` succeeds, `redeem` pays 2,746,859 sats WBTC + 18,816.4026 USSD, profit `57.6645 USSD`.
