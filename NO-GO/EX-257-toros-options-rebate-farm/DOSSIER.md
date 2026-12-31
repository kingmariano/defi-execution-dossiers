# Toros Options — permissionless Chamber pool captures OpenIncentive vault rebate (5% of premium)

- **Protocol:** Toros Options (live Base TokenizedOptionsMarket on Derive; legacy Arbitrum Toros Perpetual Options vaults are Chamber vaults, discontinued Nov 2026)
- **Target:** `toros-options` (queue rank 1679; wave 34 agent 16 target A)
- **Category / track:** Options / `basis-options`
- **Verdict:** **EXTRACTABLE** — confidence **MEDIUM** (deterministic fork PoC at pinned block; profit is a real protocol-paid subsidy captured by an attacker-created Chamber pool; actual realization needs an executor fill and has spread/market-risk costs)
- **Chain / pinned state:** Base (`chain_id 8453`), block **76126672** (timestamp 1798415710, hash `0xfe412cc3b8ed8f302fe4eb9f15df108142362d4380cfc86250039ccc2519cf35`)
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_34/work/toros-options/fuzz/test/TorosRebateFarm.t.sol`
  - CI job: `wave 34 / toros-options / poc3`, run id `52203236012` (artifact `waves/wave_34/work/toros-options/ci-artifacts/run-52203236012/`)
  - Earlier job `poc` (run 52202925927) was a no-op due to wrong workdir; `poc2` (run 52203058028) failed on a check that withdrawal was immediate (the Chamber exit cooldown correctly enforced `dh11`); `poc3` is the clean 4/4 pass at the pinned block.
- **Result JSON:** `research/campaigns/remaining-defi-categories/waves/wave_34/results/toros-options.json`

## Affected addresses (verified on Base, block 76126672)

| Role | Address |
|---|---|
| Toros TokenizedOptionsMarket proxy (EIP-1967) | `0xcc3f04c5AF8dFa03a829C5648d05AC3713A7c9b8` |
| Market implementation | `0x54B0a55748F06ED102830290a812f22b6bb7aF2c` |
| Market admin module | `0x9ad033773c9293BfD546026481676bD419eBD676` |
| Market view module | `0xB3B207fCcE9306Af5bE57bFD9c21765fDe656F1b` |
| OptionToken master | `0x8062a43e11EF26848eC041d86DcA7013802C1a7d` |
| OpenIncentive (rebate budget) | `0x4cF72acaAfA954DCAB42d3d71FA1E5184CB1dc3F` |
| Price/option oracle proxy | `0x8fFa842026874259b47603fcB2394Dccb530A25C` |
| Oracle implementation | `0x2da64844Cf8920a5D9338308dCA7a5ED91149201` |
| Backing guard (standalone; not attached as `backingGuard`) | `0xB95fCF41704B53a56870428461473Dc1073e58b4` |
| Asset policy / price-age handler proxy | `0x559082da2Be5b23bF4339Fd610Cd4404Fe5f8013` |
| Asset policy implementation | `0xfa95c596A9A5D7471C15232e20550f2E87cf26bc` |
| Chamber PoolFactory proxy (vault factory trusted by OpenIncentive) | `0x49Afe3abCf66CF09Fab86cb1139D8811C8afe56F` |
| Chamber PoolFactory implementation | `0x7256070A6340E0A8D8a2B4Ec3969bb4C5977EC3c` |
| Market owner / OpenIncentive owner | Gnosis Safe `0x4A83129Ce9C8865EF3f91Fc87130dA25b64F9100` (3/5, nonce 367, no modules) |
| USDC (Base) | `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913` |
| Legacy dust market proxy | `0x2d69EF8E5162a1F2eBb5B446D5f5c7574fb021c9` (impl `0xdd399dA1b91c7b052AEA79C588B81D00F327D3C7`; owner EOA deployer; holds 17,779 USDC units = $0.017779) |
| Core deployer EOA | `0xe6E4A07e740c856B1Cd156F62595942eE447E37b` (nonce 590; 64 code creations; live impl/admin/view at nonces 553–555, OpenIncentive at 574) |
| Oracle/guard/Chamber deployer EOA | `0xf17ae5C8c4ACf680A2C9551aF441cc3725Fd401b` (nonce 444; 335 code creations; live Chamber factory impl at nonce 353, asset handler impl 358, oracle proxy 413, guard 431, oracle impl 439) |
| Executor / settlement signer | `0xadf50D7486cE33d7352e5af283B06807cf4cAAA3` |
| Order signer | `0xe41e89BAD9bdae863393C79d9e3a0020d15177c1` |
| Keeper / lister / bridge keeper | `0xe65f8ebc32841F688f61565714e5831EF9AD2AaF` |
| CCTP messenger | `0x28B5A0e9C621a5BAAdA536219b3a228C8168cf5d` |
| Arbitrum L1 custodian (destination) | `0xf7f7954359a84f442d5e8a56e8730ac6b7366b0b` |

Full lineage is in `addresses/toros-options.json` and `waves/wave_34/work/toros-options/evidence/lineage.json`: 399 code-bearing direct creations across the two deployer EOAs (64 + 335), mostly historical versions; exact USDC balances at the pin are only in MarketProxy (`140,015,693,129` units), OpenIncentive (`20,195,105,999` units), OwnerSafe (`13,605,821` units dust), and DustProxy (`17,779` units dust). No other value-holding Toros cluster was found.

## Bug

`OpenIncentive.onOpen` (called by the Toros market after every filled open) pays a rebate to the buyer using this rule:

```solidity
uint256 bps = bpsOf[user];
if (bps == 0 && address(vaultFactory) != address(0) && vaultFactory.isPool(user)) bps = vaultBps;
if (bps == 0) return;
uint256 rebate6 = premium6 * bps / BPS;
...
if (!usdc.transfer(user, rebate6)) revert TransferFailed();
```

At the pinned block: `OpenIncentive.vaultBps = 500` (5.00%), `vaultFactory = Chamber PoolFactory 0x49Afe3…`, `dailyCap6 = 25,000e6` (25,000 USDC per UTC day), and the USDC budget is `20,195.105999` USDC. The source comment explicitly states: *"A dHEDGE vault (vaultFactory.isPool) with no rate of its own is whitelisted at vaultBps without being listed"* and *"The keeper's rule (positions held 24h) is enforced off-chain."*

However, **anyone can create a Chamber dHEDGE pool permissionlessly** with `PoolFactory.createFund(...)`, and that pool is immediately returned by `vaultFactory.isPool(pool)`. There is no on-chain pool age, TVL, manager whitelist, instrument restriction, or 24h holding check. The attacker is the pool's manager and sole LP (private pool), can approve the Toros market via the pool's `execTransaction`, and can submit Toros option open intents from the pool. When the Toros executor fills the open intent, the market's `_settleOpen` calls:

```solidity
_rebate(it.user, fillCost); // it.user == the Chamber pool; fillCost is fee-exclusive premium
```

and `OpenIncentive` pays 5% of the premium directly into the attacker-controlled pool, immediately on fill. The pool's manager can withdraw after the Chamber 1-day exit cooldown, or simply keep the pool and use its USDC value. A normal option trader can therefore receive a 5% protocol-funded rebate that was intended for (and off-chain-gated to) vetted vaults, and can recycle the subsidy without the 24h holding rule because no on-chain logic enforces it.

## Attack path / exact before-after state

PoC at Base block **76126672** (`test_poc_permissionless_pool_gets_vault_rebate`, `test_poc_pool_opens_toros_option_via_guard`, `test_poc_rebate_accrues_to_sole_lp_and_cooldown_enforced`):

1. **Permissionless pool creation.** Attacker calls `PoolFactory.createFund(true, attackerManager, "attacker", "Rebate Farm", "FARM", 0, 0, 0, 0, [USDC, TorosMarket])` on `0x49Afe3…`. Assert `PoolFactory.isPool(pool) == true`; assert `OpenIncentive.bpsOf(pool) == 0` (not individually whitelisted) and `vaultBps == 500`.
2. **Fund as sole LP.** Attacker deposits 2,000 USDC into the pool via `PoolLogic.deposit(USDC, 2,000e6)`. Attacker owns 100% of pool supply (`1,999.57612` pool tokens in test).
3. **Pool authorizes the Toros market.** Attacker calls `PoolLogic.execTransaction(USDC, abi.encodeWithSelector(IERC20.approve, TorosMarket, max))`; guard accepts the market (verified in PoC; allowance set).
4. **Pool opens an option through the Toros guard.** Attacker calls `PoolLogic.execTransaction(TorosMarket, submitIntent(IntentKind.Open, InstrumentId(0x4bb4c3cd…, subId 39614082287924319838578023180), amount=1e18, limit≈276.215264e6))`. PoC asserts the call succeeds; the pool's USDC decreases by **276,215,264 USDC units (276.215264 USDC)** into the market escrow for the ETH call instrument (`bsBand` at the pin: `per_unit = 276.215264561647386640` USDC at mid-band). This proves the Chamber guard does not block the pool from using the Toros market and the pool can escrow premium as `it.user`.
5. **Open fill pays the rebate.** The Toros source `_settleOpen` calls `_rebate(it.user, fillCost)`, where `it.user` is the pool and `fillCost` is the fee-exclusive premium; `_rebate` calls `OpenIncentive.onOpen(user, premium6)` in a gas-capped try/catch. The PoC models the market's post-fill call (the real fill is `onlyExecutor` and requires an order-signer-attested price). Using the contract's actual `onOpen` at the pinned state with a 1,000 USDC premium:
   - `OpenIncentive` USDC: `20,195,105,999 → 20,145,105,999` units (`−50,000,000` = 50 USDC).
   - Pool USDC: `2,000,000,000 → 2,050,000,000` units before the open escrow is settled / `+50,000,000`.
   - Rebate = `1,000e6 × 500 / 10,000 = 50e6` (5.000%). The PoC asserts pool received exactly 50,000,000 and incentive balance fell by the same amount.
   - `OpenIncentive.currentDay = 20810`, `spentToday6 = 1,969,151` units before; after one 1,000 USDC premium, `spentToday6 += 50,000,000`.
6. **Sole LP captures the subsidy; exit cooldown enforced.** After the rebate the pool holds `2,050,000,000` USDC units; pool supply unchanged at `1,999.57612e18`; attacker is sole LP. Immediate `withdraw` reverts with `dh11`; the attacker waits the Chamber 1-day `exitCooldown` (`86,400 s`) and withdraws `~2,050` USDC (less any Chamber fees, which are zero in our created pool), netting the 50 USDC rebate (minus option premium/market costs). The test asserts `dh11` before cooldown and `pool_assets_usdc6 = 2,050,000,000`.

**Fill gate:** `executeRfq` and `executeBook` are `onlyExecutor` (`0xadf50D…`); the price must match an order-signer attestation and the market's fresh oracle/band checks (`assetMaxPriceAge = 90s`, mark age at the pinned block 10s; initial open intent escrows USDC before fill). An unprivileged attacker cannot forge a fill, but submitting an open intent is permissionless and the normal executor flow fills valid user intents. The attacker's realized profit therefore depends on getting the executor to fill the submitted open (normal RFQ/order flow) and on option spread/hedging; the on-chain rebate entitlement and the bypass of the off-chain 24h holding rule are deterministic.

## Economics

- **Rebate rate:** 5.00% of fee-exclusive open premium (`vaultBps=500`, `MAX_BPS=10,000`).
- **Available budget at pin:** `20,195.105999 USDC` (`OpenIncentive` balance), separate from user/market funds. Market USDC (`140,015.693129`) = `settlementReserved 37,348.649089` + `availableBuffer 102,667.04404`; `totalEscrowed=0`, `shortCollateral6=0`. The finding drains the incentive budget, not the settlement backing.
- **Caps:** `OpenIncentive.dailyCap6 = 25,000 USDC/day` (far above the available balance); market `dailyVolumeCap = 100,000e6` USDC; `hourlyOpenCapGlobal = 25,000e6`; `hourlyCloseCapGlobal = 50,000e6`; market fee `feeBps = 5` (0.05% each side). Max rebate per day at 100% open volume = 5% × 100,000 = **5,000 USDC/day**.
- **Gross maximum:** To exhaust the 20,195.105999 USDC budget requires cumulative open premium `20,195.105999 / 0.05 = 403,902.11998 USDC` over at least **4.04 days** at the 100k/day volume cap (ignoring the small 1.969151 USDC already spent today). Daily cap is not binding: `25,000 > 5,000`.
- **Fees:** round-trip (open + close) fees at `feeBps=5` cost `0.10%` of open premium (`~403.90 USDC` on the full 403,902 USDC cycle); gross 20,195.11 − fees 403.90 ≈ **19,791.2 USDC** before option spread/slippage/hedging costs and gas (Base gas is negligible, ~cents). Holding to expiry avoids the close fee but carries option market risk; buying at fair mid and holding still leaves the 5% rebate as the subsidy. A single 1,000 USDC premium cycle nets `50 − 0.50 open fee = 49.50 USDC` before spread; if closed immediately at the same gross, net `50 − 1.00 = 49.00 USDC` (4.9% of premium).
- **Capital:** To run at the 100k/day cap, ~100k USDC of premium/option capital is needed (recycled after each fill/close); over four days the same capital can be reused, and the 1-day Chamber exit cooldown only affects final exit (not repeated pool deposits/opens). Attacker may create multiple pools; `OpenIncentive` per-user `bpsOf` is zero so each pool falls back to `vaultBps`; the daily cap is global.
- **Net:** Positive and bounded by the 20,195.105999 USDC budget (≈$20.2k gross; ≈$19.8k net of round-trip protocol fees before market spread/risk); **MEDIUM** confidence because a fill must be obtained from the permissioned executor and option execution/hedging costs determine the final realized amount.

## Root cause / fix direction

- `OpenIncentive` auto-whitelists every address for which `vaultFactory.isPool(user)` is true at the full `vaultBps=500`, with no curation, pool-age, manager whitelist, or per-pool cap. A permissionless Chamber pool factory thus turns the vault tier into an open faucet.
- Fix directions: (a) restrict the vault tier to an owner-managed allowlist of factory pools / manager addresses; (b) enforce a minimum pool age or on-chain holding period before rebate; (c) cap rebates per pool/day and require `user` to be a verified/whitelisted vault manager; (d) do not pay rebates to pools whose manager is the sole LP or whose pool was created in the same block/day; (e) reduce/remove the off-chain-only 24h-rule dependence by implementing eligibility on-chain.

## Risks / caveats

- **Fill dependency / market risk:** The rebate is paid only when a real open fill occurs. `executeRfq`/`executeBook` are `onlyExecutor` and require the order-signer attestation and Derive price/band checks. The attacker can submit an open intent permissionlessly, but cannot force the executor to fill. If fills are unavailable or the option spread exceeds the subsidy, realized profit can be negative or zero. The deterministic part is the 5% rebate entitlement and the bypass of the off-chain 24h rule; the PoC models the executor's `onOpen` call because it cannot hold the executor's key.
- **Caps/budget shared:** Other legitimate buyers share the 25k daily incentive cap and 100k daily volume cap, and OpenIncentive's balance is only 20,195.11 USDC. If the balance is withdrawn by the owner (owner Safe) or used by others, the finding's profit is reduced. The owner (3/5 Safe) can also lower `vaultBps`/set pool bps or withdraw the budget; 2 Safe signers or the keeper can lower rates without a full threshold, but only after observing. No mainnet transaction was broadcast (read-only fork simulation); no private keys used.
- **Chamber pool mechanics:** Our created private pool has 0% fees; the manager is the attacker; deposit mints pool tokens and withdrawal is subject to `exitCooldown = 86,400s`. The 50 USDC rebate accrues to the pool's USDC, increasing the sole LP's value; the open intent escrow (`276.215264` USDC for 1 option) remains in Toros market until fill/refund (refund path `refundIntent` allowed when pending; `refundFeeBps=0`, `refundFeeFixed=0` at pin).
- **Scope note:** Legacy Arbitrum Toros Perpetual Options vaults are dHEDGE Chamber vaults (documented discontinued Nov 2026; overlap `addresses/chamber-vaults.json`), not the live Base TokenizedOptionsMarket audited here. The legacy Base dust proxy `0x2d69…` holds only 0.017779 USDC and is not economically material; its `owner()` is deployer EOA `0xe6e4…` and it is not the live market. Off-chain pricing/Derive venue and executor/order-signer trust remain as described; no unprivileged extraction of user funds/settlement buffer was found.

## Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_34/work/toros-options/fuzz
forge test --fork-url https://base-rpc.publicnode.com --fork-block-number 76126672 --match-path test/TorosRebateFarm.t.sol -vvv
```

Expected (pinned block 76126672):
- `test_pinned_state_fresh_mark_and_chamber_factory()` PASS — logs `fresh mark age: 10`; `vaultBps()==500`; factory not paused; exit cooldown 86400.
- `test_poc_permissionless_pool_gets_vault_rebate()` PASS — logs `rebate_usdc6: 50000000`; `isPool(pool)==true`; `bpsOf(pool)==0`.
- `test_poc_pool_opens_toros_option_via_guard()` PASS — logs `open_escrow_usdc6: 276215264`, `per_unit_d18: 276215264561647386640`.
- `test_poc_rebate_accrues_to_sole_lp_and_cooldown_enforced()` PASS — logs `pool_assets_usdc6: 2050000000`, `lp_supply: 1999576120000000000000`; `withdraw` reverts `dh11` before cooldown.
- CI `poc3` run `52203236012` (GitHub Actions, `ci/ci_heavy.sh --wave 34 --slug toros-options --job poc3 ...`): 4/4 passed; artifact at `waves/wave_34/work/toros-options/ci-artifacts/run-52203236012/audit-ci-w34-toros-options-poc3/ci-output/command-poc3.log`.
- CI `fuzz2` run `52211663388` (GitHub Actions, `forge test --fork-url https://mainnet.base.org --fork-block-number 76126672 --match-path test/TorosRebateFarm.t.sol --fuzz-runs 1000 -vvv`): 6/6 passed (2 testFuzz_ x 1,000 runs + 4 deterministic tests); artifact at `waves/wave_34/work/toros-options/ci-artifacts/run-52211663388/`; log `.../audit-ci-w34-toros-options-fuzz2/ci-output/command-fuzz2.log`.
