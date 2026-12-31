# Aevo Options — permissionless legacy Ribbon Gamma oracle/whitelist drain (live residual)

- **Campaign:** remaining-defi-categories, wave 33, agent 22; track `basis-options`.
- **Target:** `aevo-options` (queue rank 1642; DefiLlama category Options; chains Ethereum + Aevo L2 / chain 2999).
- **Verdict:** **EXTRACTABLE** (confidence **HIGH** for the live exploit path/PoC; economics marginal and gas-sensitive — see below). No EX number assigned.
- **Primary finding:** the legacy Ribbon/Aevo Gamma deployment on Ethereum still has an unprotected oracle / whitelist / option-factory configuration. An unprivileged address can register a new underlying with attacker-controlled pricer, create a brand-new option series, mint an oToken, set an arbitrary expiry price, and redeem it against the shared `MarginPool` at the expense of other users' stored collateral. This is the same primitive class as the December 2025 Ribbon/Aevo Gamma exploit (~$2.7M gross reported), and it is still live at Ethereum block 26725085 (28 Dec 2026). A prior external actor already used it on 9 Dec 2026 to remove 0.081179746259991769 WETH + 3906.864502106999616796 APE from the pool.
- **Current realisable extraction:** drain the residual stored USDC balance (0.847764 USDC) with a net **+0.847699 USDC** attacker delta before gas. At the pinned gas price (0.0463 gwei) and ETH $1,576.365, gas for the full harness flow is 2,217,357 gas = **$0.16175**, leaving **≈ $0.686 net**. Breakeven is **0.2425 gwei** (base fee above that makes this specific residual net-negative).
- **Larger latent residual (currently gated, not claimed as immediately extractable):** `MarginPool` also stores 0.00232316 WBTC (~$214.75), 0.0073518 wstETH (~$29.19), 2000 SAMB (~$5,052 nominal) and 300 SAMB (~$252.27 nominal), total ~$5,548 nominal. These need a *collateral* expiry price, and their current ManualPricers are not callable by the public; only WETH and APE have permissionless expiry-price pathways. If the ManualPricer bots (EOA `0x482b8cBaAfe5b9145Dc2F7841837d6D1DB0bfC7f` for WBTC/wstETH; 2/4 Safe `0x7fE58844D077ABfAa29Fcba41AC8e03C4896114c` for SAMB) publish any future expiry price, or the owner whitelists a new pricer that prices those assets, the same proof drains them.

## 1. Protocol and scope

Aevo Options has two distinct on-chain surfaces:

1. **Aevo L2 core (chain id 2999, RPC `https://rpc-aevo-mainnet-prod-0.t.conduit.xyz`, pinned block 11922320)** — UUPS proxies `Accounts` `0x05c1674269389be6760047c307c26a7beb8ba382` (impl `0xd486c32eda645d3ed2c1148a6b6e66302514f701`, fallback logic `0xcd1bee0975172735d7f8c184be548cec6a9a6907`), `Exchange` `0xaeC8A59eE7a1eE3258E08F21c0Ed27f37b99fFBF` (impl `0x4f35a3c79290fd0482464c598eec1e02de231e4f`), `Instruments` `0xFB73dFff0AE6AA94559b1B17421CF42E198B8D22` (impl `0x78b7a310451ab14ccf26a5334be3214eccf4af2a`), `Executor` `0xC043e8b1799F20d97EBA7150cA54689f3589F2f3` (impl `0xfee6d9acc00993916e13db6091147b673469a3e5`), `Withdraw` `0x4d44B9AbB13C80d2E376b7C5c982aa972239d845`, and the aeUSD vault `0xceB3d89ed0fBF2acEBFf36E2FB23DACb79BaF9e7` (impl `0xcfe65c1bbd74b3a173a50c821e75faff739d9e40`).
   - `Accounts` holds the core user collateral: 10,870,306.299416 USDC (`0x643aaB1618c600229785A5E06E4b2d13946F7a1A`), 608,008.086490 USDT (`0xE281ACD6947932E402B97c2b49E00F1847598a19`), 58.078520266194392157 WETH (`0xB9D571c1EC576300f01ddfA5A082D9c571E45e36`), 2.77366883 WBTC (`0xb49682E77D57Af214cd90310C7A02f1eDe855988`), 119.410809116670102042 weETH, 1,098,273.981942356660483759 sDAI (mislabeled on Aevo L2 as "Tether USD"/"USDT" at `0x05a5745b6276dfb85fd30c9ca66256db885835a9`), and 1,245,997.980359 aeUSD.
   - `aeUSD` reports totalAssets 1,400,040.414191 USDC, totalSupply 1,245,997.980359, pending withdrawals 27,677.642992, cap 40,000,000, not paused. `settle` is callable only by `Accounts`; `deposit`/`withdraw` are gated to Accounts/operators in empirical tests.
   - Empirical/decompiled gate review of the L2 core (proxy implementations are not published as verified source by Conduit; Heimdall decompilation + ABI/storage/eth_call probes used): `Instruments.setExpiryPrice` reverts with custom error `0x8ccd20bb` for an attacker and succeeds for keeper `0x0a888bb1cb72f2ba9279574a6d83744d052d95fd`; `Executor` setters are keeper-gated; `Accounts` credit/debit/deposit selectors are role/authority-gated; setters on all proxies are owner-gated. No unprivileged core-L2 drain was found. `Exchange` owner slot is the L1 USDC address `0xa0b8...` which has no code on Aevo L2, so its owner-only path is effectively locked. `Accounts`/`Instruments`/`Executor` owner is `0xaadc76c6e4abeeb52d764443357f6e75db28f0e1` (EOA, nonce 391).
   - Aevo L2 deployments are by `0x0a888bb1cb72f2ba9279574a6d83744d052d95fd` (keeper/deployer EOA, nonce 53,088; core proxies created at early blocks 323-369) and recent Accounts implementations by `0xf8368119bb1073cf01b841848725d81b542a4c19` (25 historical implementations; current impl block 11,267,643). This is the platform trust boundary and is not the exploited path.

2. **Legacy Ribbon/Aevo Gamma on Ethereum** (the exploited surface; all addresses below verified with source on Etherscan and reads at pinned Ethereum block **26725085**):
   - `AddressBook` `0x25fc3BB16Cf37Ad7F4e0c039bff1284F70CB6bCb`
   - `Controller` proxy `0x4bec71A4Ac41eE9761440F6921DD17bA1C1213B1` (impl `0x80e7f451744fbb7e01b1a4f2ecdf5cfb559c4c43`; `systemFullyPaused=false`, `systemPartiallyPaused=false`, `callRestricted=true`, settleFee/redeemFee 0, feeAddress zero, fullPauser/partialPauser zero)
   - `MarginPool` `0x3c212A044760DE5a529B3Ba59363ddeCcc2210bE` (source verified; owner Safe `0x43a43D3404eaC5fA1ec4F4BB0879495D500e390b`; farmer zero)
   - `Oracle` `0xb5711dAeC960c9487d95bA327c570a7cCE4982c0` (source `Oracle.sol` verified; owner Safe `0x43a43D...`; disputer zero)
   - `Whitelist` `0x9eb12e23d85760a478Ab7F51AbF1d62A80410b7b` (source verified; owner Safe `0x43a43D...`)
   - `OtokenFactory` `0x4114b7C04bBbA682130cae2bA26FC5d2473B4Ddc` (source verified)
   - `MarginCalculator` `0x206a8CEa50aeAbC116564d1B8277499BBBd7Cb46` (source verified)
   - All were created by EOA `0xa80163e183af5e7530d708dbc9080d90cefc60c7` at blocks 14,416,593-14,417,690 (Controller's `contractFactory` field shows AddressBook `0x25fc3b...`). The owner Safe `0x43a43D...` is also the owner of Oracle/Whitelist/MarginPool; another Safe `0x7fE5...` is the SAMB pricer bot. Neither Safe is exploited.

## 2. Bug

Three missing access-control / trust-boundary checks combine in the legacy Gamma contracts:

1. **`Oracle.setAssetPricer(address _asset, address _pricer)` has no `onlyOwner` for a new asset.** The function only blocks stable assets (`stablePrice[_asset] == 0`). If `assetPricer[_asset] == address(0)`, there is no validation of the pricer at all. Anyone can register an arbitrary contract as the price source for any asset that has no existing pricer. (If a pricer already exists, the new pricer must be whitelisted and return a positive price; this is the only owner-shaped branch.)
2. **`Whitelist.whitelistCollateral(address)` and `Whitelist.whitelistProduct(address,address,address,bool)` are permissionless.**
   - `whitelistCollateral` only requires `oracle.getPrice(_collateral) > 0`.
   - `whitelistProduct` only requires the collateral to be whitelisted and `oracle.getPrice(_underlying) > 0` and `oracle.getPrice(_strike) > 0`.
   - With (1), an attacker creates an underlying with positive attacker-controlled price and can whitelist any product against USDC (already a whitelisted stable collateral with `stablePrice=1e8`), no owner action required.
3. **`OtokenFactory.createOtoken` is permissionless** for a whitelisted product: it only requires `expiry > now`, expiry aligned to 08:00 UTC, product whitelisted, and that the series does not exist. It deploys the canonical oToken and automatically whitelists it. The new oToken inherits the attacker-chosen underlying and the attacker's pricer source through the shared `Oracle`.

Settlement then trusts the attacker-controlled oracle:
- `Controller._redeem` checks `oracle.isDisputePeriodOver(underlying, expiry)`, `isDisputePeriodOver(strike, expiry)`, `isDisputePeriodOver(collateral, expiry)`.
- For a non-stable asset, `isDisputePeriodOver` becomes true once a `storedPrice[asset][expiry]` exists and `block.timestamp > storedTimestamp + pricerDisputePeriod[pricer]`.
- A newly registered pricer has `pricerDisputePeriod == 0` and `pricerLockingPeriod == 0` (unless set by owner). `Oracle.setExpiryPrice` only requires `msg.sender == assetPricer[asset]`, `isLockingPeriodOver` (true once `now > expiry`), and no prior stored price. Thus the attacker's pricer sets an arbitrary expiry price, and after the next block (`now > storedTimestamp`) the option is redeemable.
- `MarginCalculator.getExpiredPayoutRate` converts the expiry cash value into collateral units; the Controller pays from `MarginPool` with `pool.transferToUser(collateral, receiver, payout)` against the shared per-asset `assetBalance` mapping (not segregated per series/user). Any payout up to the stored balance of the collateral asset is paid, even if the attacker never deposited that collateral.

This is the BAS-03/BAS-09/BAS-11/BAS-12 oracle-authority / permissionless asset-creation / legacy-path failure pattern in the Basis/Options track.

## 3. Live state before/after (Ethereum block 26725085)

`MarginPool` per-asset stored vs actual balances:

| Asset | Address | Stored (`getStoredBalance`) | Actual ERC20 balance | Nominal USD at Oracle price | Reachable now? |
|---|---|---:|---:|---:|---|
| USDC (6) | `0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48` | 847,764 units (0.847764) | 847,864 units (0.847864) | $0.85 | **Yes** (stablePrice=1e8, no expiry price needed) |
| WETH (18) | `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2` | 1,841,620 wei (1.84162e-12) | same | <$0.00000001 | Yes (permissionless Chainlink expiry setter) but dust |
| APE (18) | `0x4d224452801ACEd8B2F0aebE155379bb5D594381` | 138,208,633,789 wei (1.382e-7 APE) | same | <$0.00000001 | Yes (permissionless Uniswap expiry setter) but dust |
| WBTC (8) | `0x2260FAC5E5542a773Aa44fBCfeDf7C193bc2C599` | 232,316 sats (0.00232316 WBTC) | same | $214.75 | Gated: collateral expiry price absent; ManualPricer bot EOA |
| wstETH (18) | `0x7f39C581F595B53c5cb19bD0b3f8dA6c935E2Ca0` | 7,351,799,290,237,699 wei (0.0073518 wstETH) | same | $29.19 | Gated: same ManualPricer bot EOA |
| SAMB #1 (18) | `0x278a8c33Ef2A7D7C682f458C85E9447ce3645188` | 2,000.e18 | same | $5,052.00 | Gated: ManualPricer bot is 2/4 Safe |
| SAMB #2 (18) | `0x683aae5cD37AC94943D05C19E9109D5876113562` | 300.000000000046140334e18 | same | $252.27 | Gated: same Safe bot |

- `Controller` is **not paused**; `systemFullyPaused=false` and `systemPartiallyPaused=false`.
- Current whitelisted pricers (from `PricerWhitelisted` events, current `isWhitelistedPricer`): `0x4A355AEcB08A381281cfFb801799faAF025a7EfB` (ChainlinkPricer; only WETH aggregator configured — `getPrice(WBTC/wstETH/APE/LINK/AAVE)` reverts) and `0x3e7dff38e9d216607e9b5a3c7c35e3e431276e75` (UniswapPricer; only APE pool `0xF79fC43494ce8a4613Cb0b2a67A1b1207fD05D27` configured, 1800s TWAP). `0xe7d636580d0ef5c776505ee186c65d6cc4cf8d00` and `0x65769fac629c1128c1461661f29f7e598746dbca` were blacklisted (blocks 14417531 and 14633445).
- WBTC/wstETH `ManualPricer` contracts `0xFC988789fC586B8f1d5E03825a9F3614309FB0B7` / `0x00E81211cE0Fa2A46A2838d6B4861b5Bdb5cc87F`: bot `0x482b8cBaAfe5b9145Dc2F7841837d6D1DB0bfC7f` is an EOA (code 0x), last expiry 1,765,526,400 (12 Dec 2025). SAMB ManualPricers `0xa1b7E5D06ad511a84c014cD503101f50186559Bb` / `0x32bCcc996b090604CAEC52E231DA3aF8E55DcecD`: bot `0x7fE58844D077ABfAa29Fcba41AC8e03C4896114c` is a GnosisSafe proxy (threshold 2, 4 EOA owners, nonce 50 at latest check). No public function can make either bot call `setExpiryPriceInOracle`.

## 4. Prior external exploitation (same primitive, Dec 2026)

EOA `0x051ed64a49bb0cfcb90dd82b3051563f68e2fcae` executed the same sequence at Ethereum blocks 26591173-26591364:

- 26591173 `Oracle.setAssetPricer(UNI, 0xa42464fce836bbc9306f3437a57e9e658e98c7f1)` (tx `0x4eef44918c25...`).
- 26591178 / 26591179 `Whitelist.whitelistProduct(UNI, USDC, WETH, false)` and `(UNI, USDC, APE, false)`.
- 26591180 / 26591182 `OtokenFactory.createOtoken(...)` producing `0x02c32ff6ad582239cc3e29339766bcc60c1fe043` (collateral WETH) and `0x16984ef454e15471d7eb281a891162e94925608a` (collateral APE).
- 26591362 redeem tx `0x5e83496320105865f19f3b8318654aec7df8f689d3ba086de766ccd86a42fefc`: `Redeem` log shows collateral WETH, payout `81,179,746,259,991,769` wei = **0.081179746259991769 WETH**.
- 26591364 redeem tx `0x69f369a1bda2e3b1fb...`: `Redeem` log shows collateral APE, payout `3,906,864,502,106,999,616,796` wei = **3,906.864502106999616796 APE**.

Those redemptions consumed the WETH and APE stored balances that then existed in `MarginPool`. What remains today is the USDC residual plus the expiry-gated WBTC/wstETH/SAMB residuals above.

## 5. Proof of concept (our run)

- **Harness:** `research/campaigns/remaining-defi-categories/waves/wave_33/work/aevo-options/fuzz/test/AevoOracleExploit.t.sol` (Foundry 0.8.26, `via_ir = true`).
- **Fork:** Ethereum mainnet via `$BLOCKPI_RPC_URL`, block **26725085**.
- **Command used:** `forge test --fork-url "$BLOCKPI_RPC_URL" --fork-block-number 26725085 --match-test test_exploit_drains_margin_pool_usdc -vv`
- **Result log:** `work/aevo-options/poc_run.log` — `[PASS] test_exploit_drains_margin_pool_usdc() (gas: 2217357)`, logs `pool_net_drained_usdc_units: 847699`, `attacker_net_usdc_units: 847699`.
- **Flow in the test:**
  1. Fund attacker with 10 micro-USDC (0.000010 USDC) from the Uniswap V3 USDC/WETH pool (local fork funding only).
  2. Deploy `MockAsset` (ERC20) and `MaliciousPricer` (returns configurable positive `getPrice`; calls `Oracle.setExpiryPrice` for its asset).
  3. `Oracle.setAssetPricer(MockAsset, MaliciousPricer)` as attacker — succeeds with no owner rights.
  4. `Whitelist.whitelistProduct(MockAsset, USDC, USDC, false)` as attacker — succeeds.
  5. `OtokenFactory.createOtoken(MockAsset, USDC, USDC, strike=1, expiry=next 08:00 UTC, false)` as attacker — deploys canonical oToken and whitelists it.
  6. `Controller.operate([OpenVault(vaultType 0), DepositCollateral(1 micro-USDC), MintShortOption(1e8 otoken units)])` as attacker. Margin required at the low live price is 1 micro-USDC.
  7. Warp past expiry. `MaliciousPricer.setExpiry(expiry, highPrice)` calls `Oracle.setExpiryPrice(asset, expiry, highPrice)`; then warp one more second so `isDisputePeriodOver` is true (dispute period for the new pricer is 0).
  8. `Controller.operate([Redeem(otoken, 1e8, receiver=attacker)])`. `MarginCalculator` computes payout 847,700 USDC units; `MarginPool.transferToUser` transfers 847,700 units from the shared pool to attacker (stored USDC 847,764 → 65 after accounting for the 1-unit deposit; attacker net +847,699 units).
- **Before → after state (USDC units, 1e-6 USDC):** pool stored 847,764 → 65; pool actual 847,864 → 164; attacker 10 → 847,709 before gas. The test does not rely on the attacker's USDC balance for margin beyond 1 micro-USDC and does not use any privileged role.

## 6. Economics

| Quantity | Value |
|---|---:|
| Gross attacker USDC gain | 0.847699 USDC |
| Margin cost already netted in gain | 0.000001 USDC |
| Gas used by harness flow | 2,217,357 gas |
| Pinned base fee / gas price (block 26725085-26725377) | 46,276,264 wei = 0.046276264 gwei |
| ETH/USD at pinned block (Chainlink WETH pricer) | $1,576.365 |
| Gas cost | 0.000102610997914248 ETH = $0.161752 |
| **Net after gas** | **+$0.685947** |
| Breakeven gas price | **0.2425209529 gwei** |

At the observed post-upgrade base fee (~0.05 gwei), the residual extraction is marginally but genuinely positive. It is gas-sensitive: at base fee > ~0.243 gwei this residual alone is net-negative. The larger $5.5k nominal residual becomes the meaningful prize only if the WBTC/wstETH/SAMB expiry-price gate opens (bot publishes an expiry price or owner whitelists a new pricer). There is also no flash-loan or capital-lockup requirement (capital at risk is 1 micro-USDC plus gas); the only lockup is expiry wait (next weekly 08:00 UTC; max 7 days) plus one block for dispute finality.

## 7. Risks / caveats

- **Gas sensitivity** as above; extraction is only profitable while base fee stays under ~0.243 gwei. The same constraints apply to a real mainnet transaction and to any copycat/front-runner.
- **Pool illiquidity:** the other large depositor claims in legacy Ribbon vaults (e.g. ETH call vault `0x2575...` holds 375.294 WETH and reports locked 323.761 WETH) are not recoverable by this path: settling those vaults requires the pool to return their locked collateral, which the pool no longer holds (`closeRound` reverts on subtraction overflow). This dossier does not claim those vault balances are extractable.
- **Residual token nominal values are oracle-based.** SAMB ("Synthetic Amber", `BridgeERC20` / `BridgeERC20_Fix`) nominal USD comes from its ManualPricer historical price; its external market liquidity was not established. WBTC/wstETH have real market value but are currently expiry-gated.
- **Permissionless competition:** any actor can replicate the setup. The USDC stored balance is small and first-come-first-served. The owner Safe can pause (`setSystemFullyPaused`) or blacklist the attacker-created oToken; currently both pause flags are false and pausers are unset, so the exploit is live.
- **Aevo L2 core not exploited.** Closed-source proxy implementations were reviewed via decompilation and gated eth_call/fork probes only; no unprivileged path was found on Accounts/Exchange/Instruments/Executor/aeUSD. This is not a formal proof for the closed-source L2 system; the EXTRACTABLE verdict rests on the proven Ethereum Gamma path.
- **Regulatory/ethical:** do not execute on mainnet; this is a read-only audit with fork tests only.

## 8. Reproduction

```bash
cd [local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_33/work/aevo-options/fuzz
set -a; . [local-workspace]/.env; set +a
forge test --fork-url "$BLOCKPI_RPC_URL" --fork-block-number 26725085 \
  --match-test test_exploit_drains_margin_pool_usdc -vv
```

Key evidence snapshots: `work/aevo-options/evidence/ethereum_gamma_snapshot.json`, `work/aevo-options/evidence/aevo_l2_snapshot.json`, `work/aevo-options/poc_run.log`.

## 9. Falsifier

The path would be invalidated if: (a) `Oracle.setAssetPricer` reverted for a no-pricer asset, or `Whitelist.whitelistProduct` reverted for a collateral/underlying not vetted by the owner; (b) `OtokenFactory.createOtoken` reverted for a product not owner-whitelisted; (c) `Controller` were fully paused or `MarginPool.transferToUser` could not pay from shared stored collateral; or (d) the gas price at execution exceeded ~0.243 gwei making the residual net-negative. None of (a)-(d) holds at pin except gas variability; the PoC at block 26725085 demonstrates (a)-(c) are false and the observed gas price is below the breakeven.
