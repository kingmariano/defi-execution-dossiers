# SuperBoring — permissionless TOREX `moveLiquidity` sweeps stranded outToken (ETHx) to any caller (Base)

- **Campaign:** remaining-defi-categories (DEX Aggregator / `aggregators`), Wave 32 Agent 22 (SuperBoring).
- **Verdict:** `EXTRACTABLE` — confidence **HIGH** (deployed-code Fork PoC + 1,000-run fuzz in GitHub Actions CI, pinned Base block 76090000).
- **Protocol:** SuperBoring (streaming DEX built on Superfluid; `app.superboring.xyz`).
- **Chain:** Base (chain id 8453); OP Mainnet and Arbitrum deployments live but hold no stranded outToken.
- **Vulnerable contract:** TOREX `0xfDF3e44Ca7fE2006C3b5c20CF8fcf5C556dC19be` (SUP/ETHx market).
- **Out-token:** Super ETH `ETHx` `0x46fd5cfB4c12D87acD3a13e92BAa53240C661D93`; **out-token distribution pool:** `0x818fFED19191CB7d0514601E8293E7839B165B61`.
- **In-token:** SUP `0xa69f80524381275A7fFdb3AE01c54150644c8792`.
- **Lineage:** Base deployer EOA `0x4ee5D45eB79aEa04C02961a2e543bbAf5cec81B3` (nonce 1355, 51 created contracts / five TOREX factory generations; 42 TOREX markets); implementation `0x64f2f2cad8011840556fccad147c25b1eeacb0a7` (Sourcify full_match); controller `0x37D607BD9dfFf80acf37184c1F27E88388914262`.
- **Pinned block:** **76090000** (Base), timestamp 1798408375; base fee 0.005 gwei.
- **No admin/privileged role is involved.**

## Summary

`TorexCore._moveLiquidity()` transfers the TOREX's in-token liquidity to `msg.sender`, calls `msg.sender.moveLiquidityCallback(...)`, and then measures the mover's payment as **the contract's entire out-token balance**:

```solidity
// TorexCore.sol:141-173 (verified Base implementation)
result = getLiquidityEstimations();               // inAmount, minOutAmount, ...
if (result.durationSinceLastLME == 0) revert LIQUIDITY_MOVER_NO_SAME_BLOCK();
_inToken.transfer(msg.sender, result.inAmount);
assert(ILiquidityMover(msg.sender).moveLiquidityCallback(_inToken, _outToken, result.inAmount, result.minOutAmount, moverData));
result.outAmount = _outToken.balanceOf(address(this));   // <-- entire balance, not callback delta
if (result.outAmount < result.minOutAmount) revert LIQUIDITY_MOVER_SENT_INSUFFICIENT_OUT_TOKENS();
_observer.createCheckpoint(block.timestamp);
result.actualOutAmount = _outToken.estimateDistributionActualAmount(address(this), _outTokenDistributionPool, result.outAmount);
_outToken.distribute(address(this), _outTokenDistributionPool, result.actualOutAmount);
```

Any address can be a liquidity mover (there is no allowlist; it only needs to implement a callback returning `true`). The TOREX's SUP/ETHx market currently holds **15,387,547,075,034,900 wei ETHx (0.0153875470750349 ETHx)** that no trader can claim because its `outTokenDistributionPool` has **totalUnits = 0**:

- `getTotalUnits()` on `0x818f...` at block 76090000 = `0`.
- `getLiquidityEstimations()` on TOREX at block 76090000 = `(inAmount=0, minOutAmount=0, durationSinceLastLME=315811, twapSinceLastLME=0)`. Because `inAmount = 0`, `minOutAmount = 0` regardless of the oracle/discount path.

The attacker can create **one wei/sec** SUP flow to the TOREX. TOREX's `_onInFlowChanged` (`Torex.sol:252-296`) calls `_updateOutTokenDistributionPoolUnits` (`TorexCore.sol:125-132`), setting `outTokenDistributionPool` member units to `flowRate * outTokenDistributionPoolScaler` = `1 * 1e11 = 100,000,000,000` units. The attacker then calls `moveLiquidity("")` as the mover, returns `true` from `moveLiquidityCallback` without transferring any outToken, and passes the `minOutAmount = 0` check. TOREX measures `outAmount = _outToken.balanceOf(this) = 15,387,547,075,034,900` (the pre-existing stranded balance), estimates the GDA-distributable amount with 1e11 total units, and distributes it to the pool. Because GDA rounds to a multiple of total units:

```
actualOutAmount = floor(15,387,547,075,034,900 / 100,000,000,000) * 100,000,000,000
                = 15,387,500,000,000,000 wei ETHx
```

The attacker then calls `claimAll(attacker)` on the pool and receives **15,387,500,000,000,000 wei ETHx** (0.0153875 ETHx), which can be redeemed to native ETH via `ETHx.downgradeToETH`. Only 47,075,034,900 wei ETHx dust remains in the TOREX (below one unit).

The root cause is the combination of (a) `outAmount` being the contract's full balance after the callback rather than the delta the mover supplied, and (b) `minOutAmount = 0` when there is no in-token liquidity, so the arbitrary callback can supply zero outToken. The `outTokenDistributionPool` having zero units is what made the 0.0153875 ETHx balance stranded; any address can create a tiny flow to acquire the only units and claim it.

## Bug / path (Base block 76090000)

1. **Fund SUP (or already hold it).** Attacker contract buys SUP with 0.0001 WETH from the live Uniswap V3 SUP/WETH pool `0xc4838FbEef72Ba0719A4C4F1eFEec68991b74A20` (PoC receives 110,372,373,165,444,082,353 wei SUP; the SUP is retained by the attacker, so this is a recoverable swap, not a cost).
2. **Approve TOREX and create a 1 wei/sec SUP flow.** `estimateApprovalRequired(1)` = 315,811 wei SUP. `CFAv1Forwarder.createFlow(SUP, attacker, TOREX, 1, "")` succeeds. TOREX `onFlowCreated` -> `_onInFlowChanged`: `newFeeFlowRate = 1 * 30000 / 1e6 = 0`, back-adjustment `duration*1 = 315,811` wei SUP, and `outTokenDistributionPool.updateMemberUnits(attacker, 1e11)`. Pool `getTotalUnits()` becomes 100,000,000,000.
3. **Call `moveLiquidity("")` as an arbitrary liquidity mover.** No allowlist/role check. TOREX sees `durationSinceLastLME = 315,811` (nonzero), `inAmount = 0`, `minOutAmount = 0`.
4. **Callback supplies zero outToken and returns `true`.** Attacker's `moveLiquidityCallback` does nothing and returns `true`.
5. **TOREX sweeps its own balance.** `outAmount = ETHx.balanceOf(TOREX) = 15,387,547,075,034,900`; `minOutAmount = 0`; GDA estimate = `15,387,500,000,000,000`; `distribute` credits the attacker's 1e11 units.
6. **Claim and redeem.** `pool.claimAll(attacker)` sends `15,387,500,000,000,000` wei ETHx to attacker. `ETHx.downgradeToETH(...)` converts to native ETH. Optional `deleteFlow` returns the ~315k wei SUP buffer and zeroes units.

No user approvals, victim signatures, flash loans, oracle manipulation, or privileged roles are required.

## Before / after state (pinned block 76090000)

| State | Before | After |
|---|---|---|
| TOREX `0xfDF3...` ETHx balance | `15,387,547,075,034,900` wei | `47,075,034,900` wei (dust below unit multiple) |
| outTokenDistributionPool `0x818f...` totalUnits | `0` | `100,000,000,000` then `0` after `deleteFlow` |
| TOREX `getLiquidityEstimations()` | `inAmount=0, minOut=0, duration=315811, twap=0` | `inAmount=0, minOut=0`, observer checkpoint refreshed |
| Attacker ETHx balance | `0` | `+15,387,500,000,000,000` wei, then redeemed to ETH |
| Attacker native ETH balance | `0.001 ETH` test funding | `0.0162875 ETH` test output (`0.0153875` net after 0.0001 WETH swap) |
| Attacker outgoing outToken supplied to TOREX | `0` | `0` (the only outToken was the TOREX's pre-existing balance) |

## Economics (net positive)

- **Gross captured:** `15,387,500,000,000,000` wei ETHx = **0.0153875 ETHx** (redeems 1:1 to ETH).
- **Funding cost:** 0.0001 WETH spent to buy 110.372 SUP; the attacker keeps ~110.37 SUP (worth ~$0.158 at $0.001427/SUP), so net swap cost is only pool fee/slippage (~negligible) and the SUP can be sold/reused. The 315,811 wei SUP flow buffer is refunded on delete/flow end.
- **USD value:** ETH/WETH on Base was **$1,570.99** at 2026-12-27T23:18Z (DefiLlama); 0.0153875 ETH = **$24.17**.
- **Gas:** PoC gas 5,736,963 at block base fee 0.005 gwei ≈ **0.0000287 ETH (~$0.045)** plus small L1 data fee; net after gas **≈ $24.12**.
- No flash loan, slippage lock, bridging, or capital lockup (SUP purchase is liquid and retained). Trigger is one permissionless call sequence; no timing/oracle gate beyond `durationSinceLastLME != 0` (315,811 at pin).

## PoC / reproduction

- Foundry harness: `research/campaigns/remaining-defi-categories/waves/wave_32/work/superboring/fuzz/test/SuperBoringExploit.t.sol`
  - `test_exploit_strandedOutTokenCapture()` — deterministic Base fork at block **76090000**; asserts pool units == 0, creates 1 wei/s SUP flow, calls `moveLiquidity("")` with zero outToken callback, asserts `actualOutAmount == 15,387,500,000,000,000`, `claimAll`, `downgradeToETH`, and ETH gain.
- Foundry fuzz harness: `.../fuzz/test/SuperBoringFuzz.t.sol`
  - `testFuzz_flowRateRoundsToPoolUnitsAndDrains(uint96 rate)` — 1,000 runs, rate bound `1..100000` wei/sec; asserts units == rate*1e11, zero-outToken callback still sweeps the full pre-existing balance, `actualOutAmount == floor(outBal/(rate*1e11))*(rate*1e11)`, and `claimAll` pays attacker exactly that.
- CI runs (GitHub Actions, machine `github-actions`):
  - PoC **run 52186525116** (job `poc`) — PASS; artifact `work/superboring/ci-artifacts/run-52186525116/`.
  - Fuzz **run 52186808726** (job `fuzz`) — PASS (`runs: 1000`); artifact `work/superboring/ci-artifacts/run-52186808726/`.
- Read-only `cast` check at block 76090000:
  - `cast call 0xfDF3... "outTokenDistributionPool()(address)" --block 76090000` → `0x818f...`
  - `cast call 0x818f... "getTotalUnits()(uint128)" --block 76090000` → `0`
  - `cast call 0xfDF3... "getLiquidityEstimations()(uint256,uint256,uint256,uint256)" --block 76090000` → `0 0 315811 0`
  - `cast call 0x46fd... "balanceOf(address)(uint256)" 0xfDF3... --block 76090000` → `15387547075034900`
- Deployed source verified via Sourcify exact match (Base implementation `0x64f2...`) and extracted under `work/superboring/src/base_impl/` (`src/TorexCore.sol:141-173`, `src/Torex.sol:155-260`); Superfluid GDA/SuperToken rounding at `work/superboring/src/base_impl/lib/.../gda` or downloaded `SemanticMoney.sol` / `SuperfluidPool.sol`.

## Risks / notes

- **Scope of loss:** the extracted 0.0153875 ETHx is a pre-existing stranded balance held by the TOREX contract, not user deposits or approvals. Only Base TOREX `0xfDF3...` has this balance with zero units; other Base TOREXes' out-token balances are dust/non-distributable, and OP/Arb TOREXes have no stranded out-token balances (all 42 Base / 4 OP / 10 Arb TOREXes enumerated in `addresses/superboring.json`).
- **Separate latent issue reviewed (not EXTRACTABLE):** Base deployer-created `OneInchSwapper` `0x6357e7fD5aba690742CBA69D031bf212070226a7` has an arbitrary-router/safeApprove ERC20 path, but its valuable 0.010643566641293754 ETH is owner-only (`withdraw` selector `0xd9caed12` reverts `Ownable: caller is not the owner` for an attacker), and ERC20 residue is <$0.002 — not economically realizable. Its 0.01064 ETH is not attacker-extractable.
- **Fix direction:** measure out-token delta across the callback (`balanceBefore` vs `balanceAfter`), or require `outAmount - balanceBefore >= minOutAmount` and reject zero-inAmount moves with pre-existing outToken; alternatively require positive `minOutAmount` / a registered mover or an outToken balance sweep that does not mint distribution units to an arbitrary mover.
- Skills: nemesis/state-inconsistency/feynman loop identified the `outAmount = balanceOf(this)` vs callback delta assumption, the zero-units/zero-minOut coupling, and validated GDA rounding with 1,000 fuzz runs.
- Read-only audit; no mainnet broadcasts or transactions moving funds.
