# EXTRACTABLE dossier — Crossbow Finance (`crossbow-finance`): performance-fee undercharge from dust-paid in-kind exits (`_collectFeeFromDust` double-counts the collected fee into `taxedUSD`)

- **Protocol:** Crossbow Finance (`crossbow-finance`, DefiLlama Liquidity Manager, farm-leverage track)
- **Chain:** Robinhood Chain, chain ID 4663
- **Wave / agent:** wave 18, agent 18 (queue rank 886)
- **Severity:** LOW (protocol fee-revenue leakage, up to 4% of realized vault profit; no third-party principal theft)
- **Verdict:** EXTRACTABLE — confidence MEDIUM (code bug and PoC are proven on deployed bytecode; magnitude is bounded and requires a profitable vault exit)

## Deployed addresses (verified)

- Vault implementation: `0xa04ba0cB6F3F85aaFc408bFdb0fe31C03A155De7` (`ManifoldCoreRH`, verified source, code size 78,334; factory generation 0 codehash `0x20724833ce29ab749e310e36796efe767367a195ef526b931246073c0bef98fc`)
- Factory: `0x27658bD271449cD7467Cdb0FD6E6C32F789E9eFB` (`ManifoldFactoryRH`, generationCount=1, perfFeeBps=2000 = 20%; owner `0x6ae09C8817C4AB39fBb15D875CC0b3Ce5B43cf43`)
- PoC target vault (live clone): `0xb3a6416e1d673547c8eBBeA4803B39078632cdf1` (owner `0x9a7246bf2E1D6C4ad00F4aE254019Be96d7AD5CD`; 2 Fables positions, 1 portfolio, USDG/cbBTC/TSLA dust)
- Engine used for the positions: `0xE2f09Aa7b322De30385581b38022815C9C4CBBa1` / family-7 & family-13 templates and lenses; external venues `0x67D86050d22D574Df046F3D90F722045F714e080` and `0x08E52564Bad99E05a694b4809F397edcA417A080`
- XBOW token: `0xa156048AA84d13b1DE40dFa8288D28B2593fc35c` (not involved in the bug).

## Bug

`ManifoldCoreRH._chargeInKind()` values an in-kind exit (position leaves intact) and computes the performance fee on `newProfit = _newProfit(afterW)`:

- `_chargeInKind` at `src/v7rh/ManifoldCoreRH.sol:1535`
- `_collectFeeFromDust` at `src/v7rh/ManifoldCoreRH.sol:1703`
- The fee paid from loose/dust balances is recorded in `_collectFeeFromDust`:

```solidity
// src/v7rh/ManifoldCoreRH.sol:1716-1717
withdrawnUSD += feeUSD;
taxedUSD += feeUSD;   // <-- BUG: collected fee is also added to the already-taxed profit accumulator
```

and then `_chargeInKind` adds the full `newProfit` a second time at line 1556:

```solidity
// src/v7rh/ManifoldCoreRH.sol:1556
if (newProfit > 0) taxedUSD += newProfit;
```

So for a profit slice `P` with fee rate `r = perfFeeBps / 10_000` (20% for generation 0) and collected fee `F = r·P`:

- `withdrawnUSD` increases by `V + F` (position value `V` plus the dust-paid fee outflow) — this part matches treating the fee payment as gross value out;
- `taxedUSD` increases by `P + F` instead of `P`.

`_newProfit(afterW) = max(0, afterW - contributedUSD) - taxedUSD`. The extra `F` in `taxedUSD` is a permanent fee shield equal to the collected fee: every later outbound transfer computes `newProfit` smaller by `F`, so the later fee is smaller by `r·F = r²·P`. With `r = 0.20`, the attacker retains up to **0.04 × P** (4% of realised profit) that the protocol's own formula in `_feeGate` (`taxedUSD += newProfit` only — line 1507) would have charged. The same `_feeGate` path includes the fee in the gross amount before charging, proving the intended gross-out semantics and that omitting the fee leg from tax in `_chargeInKind` is inconsistent.

Reachability path (no privileged role needed beyond being a vault owner, which is permissionless through the factory):

1. Deploy a vault via `ManifoldFactoryRH.deployVault` (or use an existing vault) and accept ownership; deposit a Uniswap-v3-family/Fables position (or any allowlisted venue position) and let the strategy realise positive PnL / have loose balances (dust) in the position’s token pair.
2. Call `withdrawInKind(tokenId, to)` (owner-only, `ManifoldCoreRH.sol:1176`) — or `emergencyWithdraw(tokenId, to)` with `bestEffort=true` — while the position has profit and the vault has ≥ `F` of loose balance. `withdrawInKind` calls `_chargeInKindFee` → `_chargeInKind(key, pool, false)`.
3. `_chargeInKind` computes `newProfit = P` and `feeUSD = F`; `_collectFeeFromDust` pays `F` in dust tokens and adds `F` to both `withdrawnUSD` and `taxedUSD`; `_chargeInKind` then adds `P` to `taxedUSD`. Net `taxedUSD` delta = `P + F`.
4. On the next outbound transfer (`pullTokens`, `sweep`, `withdraw`, `withdrawRewards`, or another in-kind exit), `_feeGate`/`_chargeInKind` computes `newProfit` with `F` already shielded; the protocol under-collects `r·F = r²·P`.

The bug is a coupled-state desync between the fee book accumulators `withdrawnUSD`, `taxedUSD`, and the `feeOwed`/dust balance: the fee outflow is counted in both `withdrawnUSD` and `taxedUSD` (as if it were already-taxed profit), while the actual profit `P` is also added to `taxedUSD` after the call. The state-inconsistency lens maps this exact gap.

## PoC (forked deployed code, Robinhood Chain block ~144882121)

Harness: `research/campaigns/remaining-defi-categories/waves/wave_18/work/crossbow-finance/fuzz/test/CrossbowFeePoC.t.sol`

- Test: `test_feeDustDoubleTaxUndercharge` (PASS)
- Command:
  `cd waves/wave_18/work/crossbow-finance/fuzz && forge test --match-test test_feeDustDoubleTaxUndercharge -vv`
- It forks `https://rpc.mainnet.chain.robinhood.com` at latest (the forge output recorded block 144881349 / 144882121 in runs), uses the real deployed vault `0xb3a6416e1d673547c8eBBeA4803B39078632cdf1`, the real Fables position key `45390070681907544705798634345584236663832922327846428769598871014996647829615` (family 13, USDG/cbBTC, measured oracle value `623700762027803618200` USD-1e18), and the real cbBTC feed `0x0009cD492adf8167f9eEBf1293556A673530a21a`.
- Model change (documented): `vm.store` sets the vault’s `contributedUSD` slot 28 to `withdrawnUSD + positionValue - 8e18`, placing the live vault in a state with exactly $8 of unrealised profit (the same state a profitable vault naturally reaches after the strategy earns profit; the live vault is currently underwater, so the storage override is only for deterministic PoC sizing; no role/key is supplied by the override).
- Observed state transition:
  - before: `withdrawnUSD = 1509173458426013250000` ($1509.17345842601325), `taxedUSD = 0`, contribution set to `2124874220453816868200`
  - `withdrawInKind` on the USDG/cbBTC position: `withdrawn_delta = 625300762027803618200` (= position `623.700762027803618200` + fee `1.6`), `taxed_delta = 9600000000000000000` (= `newProfit 8e18` + `fee 1.6e18`) — **`taxedUSD` inflated by the collected fee `1.6e18`**
  - fee actually transferred to treasury: 3,396 raw cbBTC = `1.5999982591337004` USD (target 1.6; 1-wei rounding)
  - next `pullTokens` of remaining 449 raw cbBTC dust (`0.2115427615874651` USD): fee `0.042402780719091` USD = 20% of dust only; the previously paid fee leg of $1.6 is absent from the profit base
  - resulting undercharge on that fee leg: `20% × 1.6 = 0.32` USD (logged `underchargeOnFeeLegUsd = 319999651826740080` wei = $0.31999965; `underchargeUsd = 320000000000000000` wei)
- Access-control fuzz on the same fork (`testFuzz_onlyOwnerAndOperatorGates`, 1000 runs) confirms all owner/operator entry points used in the path (`sweep`, `pullTokens`, `withdrawRewards`, `setOperator`, `injectTokens`, `fundFee`, `executeIntent`) revert for a random non-owner/non-operator and move zero tokens; so the exploit is an owner-role (permissionless) protocol-fee leakage, not third-party principal theft.

## Economics

- General: attacker gain = `r² × P` where `r = perfFeeBps/10000 = 0.20` and `P` is realised profit at the in-kind exit (for generation 0). For `P = $100`, fee due is `$20`; the bug shields `$1.6` of future fee (the PoC with `P=$8` demonstrates `$0.32`).
- Cost: no flash loan; gas on Robinhood Chain is sub-cent; the capital is the vault deposit and the position must actually be profitable (normal strategy PnL). The saved fee is retained by the vault owner at the protocol treasury’s expense. Net positive whenever `0.04 × P` exceeds gas (for any non-dust profit; e.g. P=$100 → +$4 minus cents).
- Gate: capital + time until the vault has realised profit (`P > 0`) and ≥ fee-worth of loose dust in the position’s token pair (or use `emergencyWithdraw` bestEffort + `feeOwed` where balance permits). No admin/insider key is needed; owner is permissionless via the factory. Live state at the pinned block: active vaults `b3a641...` ($676.05 value, contributed 2517.396, withdrawn 1509.173, underwater, dust $6.29), `7a676e...` ($277.74 planting, contributed 299.973), `46659a...` ($73.38 earning, contributed 99.98981) are currently underwater, so no immediate live extraction exists today; the exploit triggers once a vault turns profitable.

## Fix (minimal)

In `_collectFeeFromDust` keep `withdrawnUSD += feeUSD` (the dust paid to treasury is an outbound transfer) but **remove `taxedUSD += feeUSD`**; `_chargeInKind` already does `taxedUSD += newProfit` after collecting the fee. The same adjustment is needed in the `bestEffort` shortfall branch (the `newProfit` is still added once at line 1556). Verify `taxedUSD` delta equals `newProfit` exactly for in-kind exits; then future `_newProfit` equals `max(0, afterW - contributed) - priorTaxed` without the fee shield.

## Notes / risks

- The audit described here also applied `nemesis-auditor` (Feynman→State alternation), `state-inconsistency-auditor` (coupled `withdrawnUSD`/`taxedUSD`/`dust`/`feeOwed` map) and `feynman-auditor` (per-line review of `_feeGate`, `_chargeInKind`, `_collectFeeFromDust`, role gates, engine approvals). Only this fee-accounting finding is claimed as EXTRACTABLE; no third-party vault drain, factory takeover, initialization hijack, unapproved engine/position move, or cross-vault asset movement was found.
- Full address discovery / lineage: `addresses/crossbow-finance.json` (52 vault clones, factory, implementation, engine, token, 50 factory modules, 56 shared engine/lens templates; deployers `0x6ae09...`, `0x4fb4...`; token creator external UERC20Factory).
