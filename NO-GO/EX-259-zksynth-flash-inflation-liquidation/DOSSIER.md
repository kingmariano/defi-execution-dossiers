# ZKSynth — zero-fee ERC20X flash loan inflates pool debt, enabling cheap liquidation and residual collateral drain

- **Campaign:** remaining-defi-categories (Phase 6, Wave 34, Agent 18)
- **Target:** ZKSynth (`zksynth`, queue rank 1683, Synthetics / `basis-options`)
- **Verdict:** **EXTRACTABLE — HIGH** (deployed-code-confirmed Arbitrum One v1.1.0 residual drain)
- **Pinned block:** Arbitrum One `537290000` (Scroll comparison pin `37292592`)
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_34/work/zksynth/fuzz/test/ZKSynthArbPoC.t.sol`
- **CI evidence:** GitHub Actions run `52204548502` (`arb-poc`), artifacts under `research/campaigns/remaining-defi-categories/waves/wave_34/work/zksynth/ci-artifacts/run-52204548502/` — 3/3 tests PASS (`test_AttackPoolC`, `test_AttackPoolF`, `test_StateAndFlashFee`)

## 1. Deployment and discovery summary

DefiLlama lists ZKSynth on Scroll, but a full deployer-lineage sweep found **153 live deployer-created contracts** from the same deployer lineage: **36 Scroll v0.6.0** contracts and **117 legacy Arbitrum One v1.1.0** contracts. The legacy Arbitrum deployment is the live extractable surface; Scroll currently has no collateral or extractable balances.

Primary Arbitrum addresses at block `537290000`:

| Role | Address |
|---|---|
| Pool C | `0x8d6E834277E4f513BacF83B0A87524c913eF8691` |
| Pool F | `0x0546458d110Dff9D394C0F4621423Bc8f009A779` |
| Pool implementation | `0x2199...` (shared by Pool C/F) |
| SyntheX proxy / implementation | `0x7F7d...` / `0xd468...` |
| Vault | `0x16cd...` |
| cUSD synth (flash-loan lender) | `0x1F865DEAa119f67d480c1019DA71eD06Fab18cE4` |
| fUSD synth (flash-loan lender) | `0x8A9e7607635144e89Ca9424ff5B73390843217ab` |
| PriceOracle C / F | `0x42E67C879DE46086A175eC5C2760DaF78F75045D` / `0x584838dda7A0F6fa6aF680dfc4F58589C0A65E57` |
| Admin Safe | `0x46BD90fE...` (2-of-3, no modules) |

Full deployment map and code-hash clustering: `research/campaigns/remaining-defi-categories/addresses/zksynth.json`.

## 2. Root cause

Three deployed-code properties combine into an atomic extraction path:

1. **Zero-fee ERC20X flash loans mint supply.** Old Arbitrum `ERC20X.flashLoan` uses OpenZeppelin `ERC20FlashMint` with `flashLoanFee() == 0`; the lender mints the flash amount to the attacker during the transaction, temporarily inflating `synth.totalSupply()`.
2. **Pool debt is derived from instantaneous synth supply.** `PoolLogic.getTotalDebtUSD()` sums `synth.totalSupply() * price / 1e8`. `getUserDebtUSD(account) = debtShares[account] * totalDebtUSD / totalSupply()`. Flash-minted supply therefore inflates reported pool debt and borrower debt ratios, making previously healthy residual borrower positions appear liquidatable.
3. **Liquidation burns a negligible synth amount, and `PriceConvertor` ignores token decimals.** `Pool.liquidate(synthIn, account, amountIn, outAsset)` is permissionless (only `whenNotPaused` and account membership checks). Under inflated total debt, the synth burn `totalSupply * amountUSD / totalDebt` becomes tiny; separately, `PriceConvertor` assumes all collateral has 18 decimals with `1e8` precision, so 6-decimal USDC/USDT and 8-decimal WBTC collateral are priced at roughly `1e-12` / `1e-10` of true value in synth terms.

After liquidation seizes victim collateral, the attacker calls `Pool.mint(synthIn, shortfall + buffer, attacker)` while debt is still inflated, obtaining the synth needed to repay the flash loan for negligible debt shares, then calls `withdraw(asset, balance, unwrap)` to take the seized collateral. The flash loan burns the repayment at transaction end.

## 3. Exploit path (PoC)

1. Seed attacker contract with `0.005 WETH` per pool; approve pools.
2. Call `flashLoan(attacker, cUSD, 1e31, data)` (and analogously `fUSD` for Pool F). `fee == 0` is asserted.
3. In `onFlashLoan`:
   - Liquidate Pool C victims `0x10343A4bda3F4C1a064537eb020196105aeaEe5d` (WETH, ARB, USDC) and `0x54015c2F05417Af5f1F75AC75cE5a8B62eC7E972` (WBTC); or Pool F victims `0x92Ff028954F615c00aC555f2E852D0E1b85Eb5b3` (WETH) and `0x90f8477c2C34818a98C973E59e0Dc3` (USDC).
   - Mint the shortfall plus buffer from the pool while `totalDebtUSD` is inflated.
   - Approve the synth token to burn the flash amount.
4. Withdraw the seized collateral from each pool (`withdraw(asset, balance, true)`), recovering the seed plus victim collateral minus `1e7` wei WETH residual per pool.

## 4. Pinned state, economics, and gate

Residual borrower collateral extracted at block `537290000` (all positions healthy at normal prices, liquidatable only during flash inflation):

| Pool | Victim | Asset | Extracted |
|---|---|---|---:|
| C | `0x1034...Ee5d` | WETH | `220254909400487` wei (`0.000220254909400487`) |
| C | `0x1034...Ee5d` | ARB | `0.01 ARB` |
| C | `0x1034...Ee5d` | USDC.e | `1,000` units (`0.001 USDC`) |
| C | `0x54015c...E972` | WBTC | `2 sats` |
| F | `0x92Ff...Eb5b3` | WETH | `0.001 WETH` |
| F | `0x90f8...0Dc3` | USDC.e | `100,000` units (`0.1 USDC`) |

- **Net:** ~$2.02 residual collateral at pinned WETH ~$1,570 and WBTC ~$48.7k, with negligible Arbitrum gas; `0.005 WETH` seed per pool recovered. Flash fee is `0`.
- **Gates:** none for the Arbitrum legacy pools — no role, signature, oracle print, whitelist, or victim action. Only public gas/seed capital is needed. Existing residual positions are limited to the five listed borrowers; the path scales only with remaining collateral (prior 2026-09-06 liquidations at blocks `502327636`/`502340160` already removed most pool collateral).
- **Scroll:** at block `37292592`, all five Pool A collateral balances are zero, Pool ETH is zero, all synth/token custody balances are zero except `993507` wei ETH in PythOracle; Scroll synth supply is held by EOAs with no DEX liquidity; flash fee is max (`maxFlashLoan` disabled path). No extractable Scroll value is claimed.

## 5. Reproduction

CI job `arb-poc` (run `52204548502`) executed `fuzz/run_ci_arb.sh` against an archive fork at block `537290000`:

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_34/work/zksynth/fuzz
bash run_ci_arb.sh
# expects 3/3 PASS: test_AttackPoolC, test_AttackPoolF, test_StateAndFlashFee
```

The PoC uses live deployed addresses and verified runtime bytecode; no bytecode substitution is used for the target contracts. Evidence files include `work/zksynth/ci-artifacts/run-52204548502/audit-ci-w34-zksynth-arb-poc/ci-output/arb-poc.log` and source snapshots under `work/zksynth/evidence/arb_src_*`.

## 6. Falsifier and notes

- **Falsifier:** a pinned observation that `flashLoan` has non-zero fee or is disabled, that `getTotalDebtUSD()` no longer counts flash-minted supply, that residual borrowers have no collateral, that `liquidate` reverts or does not pay attacker collateral exceeding the synth cost, or that runtime code at block `537290000` differs from the verified v1.1.0 source. All are false at the pin; PoC passes.
- **Prior on-chain exploit:** 2026-09-06 blocks `502327636` and `502340160` (txs `0x86405547...`, `0x2a01ef70...`, `0x53c54e96...`) already used the same mass-liquidation mechanism, draining most of the pool collateral and leaving the ~$2 residual at the current pin.
- **Fix:** pause/migrate the legacy Arbitrum pools; enforce non-zero flash fee/cap; exclude flash-minted supply from debt accounting (cached/indexed debt); apply per-asset decimals in `PriceConvertor`; add pre-flash/TWAP checks around liquidation.
