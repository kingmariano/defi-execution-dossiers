# Mimboku Aggregator — public router trusts attacker-controlled route `routerAddress` and unverified `amountOut`, draining `MimbokuExecutor` residual token balance

- **Campaign:** `remaining-defi-categories` (Phase 6, Wave 31, Agent 19)
- **Target:** Mimboku Aggregator (`mimboku-aggregator`, queue rank 1536, DEX Aggregator / `aggregators`)
- **Chain:** Story mainnet (chain ID 1514; DefiLlama labels the chain `Data Network`)
- **Verdict:** **EXTRACTABLE — HIGH** (bug proven on deployed bytecode; current extractable balance is dust-scale ~$0.009998 USDT)
- **PoC / harness:** `research/campaigns/remaining-defi-categories/waves/wave_31/work/mimboku-aggregator/fuzz/test/MimbokuFinal.t.sol`
- **CI evidence:** CI run `52183406470` (fuzz, 8/8 PASS, 3,000 fuzz runs + PoC at pin `26224404`) and `52185629431` (invariant 16x10=160 calls, 2/2 PASS); artifacts in `waves/wave_31/work/mimboku-aggregator/ci-artifacts/run-52183406470` and `run-52185629431`.
- **No EX number assigned** (the parent assigns campaign EX IDs from EX-01)

## 1. Deployment and discovery summary

DefiLlama lists Mimboku Aggregator on **Data Network** (Story mainnet, chain 1514) only, with `module: dummy.js` and URL `https://mimboku.com/`. The full discovery pass found 17 direct CREATEs from one deployer EOA `0xb0b00DD5B2c1Ce733138808116E5b21d540F99f8` (14 live contracts at the pin; 3 zero-code failed creations). Verified source is available for `MimbokuRouter`, `MimbokuExecutor`, the legacy router/executor, four `MimbokuV2Router02` instances, `CustomFee`, and `OrderQuoter`; the owner/whitelist-gated UniswapX-lineage `SwapRouter02Executor` and `ExclusiveDutchOrderReactor` contracts are unverified and were decompiled/audited from runtime.

| Role | Address | Runtime size | Runtime keccak | Value at pin |
|---|---|---:|---|---|
| Current router (`MimbokuRouter`) | `0x852143a47Ac710a851B5117Cbb927bdcd3744e64` | 12,844 B | `0x5ecf1338…c1c086c` | 0 native/tokens |
| Current executor (`MimbokuExecutor`) | `0x0fe03B89E33A1d8bebEBe1587Be7D6Da154AAb7f` | 6,595 B | `0x020e101c…9942eee` | **9,998 USDT raw + 1 wei WIP** |
| Legacy router | `0x5d23a4639f8f72A7bF4a33Fd74351cCfFF08C191` | 16,246 B | `0xad550267…3740ad3` | 0 |
| Legacy executor (permissionless `executePath`) | `0xAAb7464f3F058e8F197B2cb5A32da465Accead02` | 6,218 B | `0xc45e0b9e…b0dd57f` | 0 |
| SwapRouter02Executor #1 (unverified) | `0xa266Cae519536C7f4b554aAAcC27211EEB23a7aA` | 6,183 B | `0xf4112971…31cd8e2` | WIP 27.8718, USDC.E 1.8074, DRIP 105.2, APL 0.0100 (owner/whitelist gated) |
| SwapRouter02Executor #2 (unverified) | `0xC4F1C1946E58f79d9f30a36F0B40A57f85b12F44` | 6,127 B | `0xe86c1014…48740852` | USDC.E 11.177, PINKFONG 21,357, LARRY 122.5, LYRA 55.7, ARIAIP 0.258, APL 0.183, MUSIC 0.010 (owner/whitelist gated) |
| Reactor (unverified UniswapX-lineage) | `0xbD0FaCBF4a163500afC60E9e07B9752A12366b57` | 12,476 B | `0x09786b34…5791bae1` | 0 |
| OrderQuoter | `0x0483602a3BEF687ef33B4441C8d78D5c1c343618` | 3,494 B | `0x301c27d6…b755430` | 0 |
| CustomFee | `0x9FBD9d6d1F248eeDfaa09e9502af7e02c1FD5401` | 2,210 B | `0x96bcf14d…242c3816` | 0 |
| MimbokuV2Router02 A–D | `0x302d…c7B`, `0xc8b3…a46`, `0x1BD6…881`, `0xc254…39A` | 5,115–5,804 B | four distinct hashes | 0 |
| Unverified helper | `0xd78ef197CaD86135746571a489d6AB9673E468fb` | 5,539 B | `0x86c76432…70af6c11` | 0 |

Current roles at pin: main router owner `0xb0b0…`, executor `0x0fe03…`, feeReceiver `0x0aBd…`, `platformFee = 1`, `paused = false`, custom fee off. SwapRouter02Executor owner `0xf482…`, whitelistedCaller `0x3E7fCFba…` (EOA), reactor `0xbD0F…`. Aeneid testnet deployment `0x8Cc67A90…` is excluded as non-claimed testnet. Full address set and lineage: `addresses/mimboku-aggregator.json`.

## 2. Root cause

`MimbokuRouter.swapMultiroutes(Path.ExactInputParams[] params)` accepts a caller-built route. Each `Path.SwapRoute` carries a caller-supplied `routerAddress`:

```solidity
struct SwapRoute {
    address routerAddress; // attacker-controlled
    PoolType poolType;     // 0=V2, 1=V3
    address tokenIn;
    address tokenOut;
    uint24 fee;
}
struct ExactInputParams {
    SwapRoute[] swapRoutes;
    address recipient;
    uint256 deadline;
    uint256 amountIn;
    uint256 amountOutMinimum;
}
```

`_routesValidation` verifies only token continuity and `tokenIn != tokenOut`; it never whitelists or authenticates `routerAddress`. The router transfers `amountIn` from `msg.sender` to `executor`, changes the route recipient to itself, and calls `executor.executePath(abi.encode(params))`.

`MimbokuExecutor.executePath` then:

1. approves `path.tokenIn` to the attacker-controlled `path.routerAddress` for `amountIn`;
2. calls `path.routerAddress.exactInputSingle(...)` (V3 branch) or `.swapExactTokensForTokens(...)` (V2 branch), with `recipient = address(this)`, and trusts the returned `amountOut`;
3. transfers `amountOut` of the final `tokenOut` out of the executor to the router via `TokenHelper.universalTransfer`.

Because the final transfer is paid from the executor's **existing token balance**, and there is no balance-delta check around the external call, a malicious route target can return an arbitrary `amountOut` without delivering any `tokenOut`. The router then takes its 1 bps fee (rounds to zero here) and sends the remainder to the attacker's `recipient`.

This is the same class as arbitrary/unsafe router targets and unvalidated returned amounts: the executor is a shared custody contract for in-flight output balances, and the route target is never required to be a known DEX router.

## 3. Exploit path (unprivileged, one transaction)

1. Attacker deploys a self-minted mock ERC-20 `M` and a `FakeRouteRouter` implementing:
   - `exactInputSingle(...) returns (uint256)` returning `fakeOutFor[tokenOut]`;
   - `swapExactTokensForTokens(...) returns (uint256[] memory)` returning `[0, fakeOutFor[tokenOut]]`.
2. Attacker calls public `MimbokuRouter.swapMultiroutes` at `0x8521…` with two params:
   - param 0 (`poolType=1`, V3 branch): `tokenIn=M`, `tokenOut=USDT`, `routerAddress=FakeRouteRouter`, `amountIn=1`, `recipient=attacker`, `amountOutMinimum=0`, `deadline=block.timestamp+600`, and `FakeRouteRouter.fakeOutFor[USDT] = 9998`;
   - param 1 (`poolType=0`, V2 branch): `tokenIn=M`, `tokenOut=WIP`, same fake target/recipient, `fakeOutFor[WIP] = 1`.
3. Router pulls 1 wei `M` from attacker to executor for each param. Executor approves `M` to the fake router and calls it; the fake router returns the fake amounts without moving USDT/WIP.
4. Executor transfers `9998` USDT and `1` WIP wei from its own balances to the main router; main router forwards them to `attacker` after `platformFee=1` rounds to 0 on these amounts.
5. The attacker spends only 2 wei of a worthless self-minted token and gas.

No privileged role, victim signature, allowance, flash loan, or victim action is required. The old executor `0xAAb7…` has the same permissionless route output-trust shape (it even has a `TODO: add only router modifier`), but currently holds zero and only spends its own balance, so it is not currently extractable. The two `SwapRouter02Executor` contracts hold meaningful balances but are access-controlled (`onlyOwner`, `onlyWhitelistedCaller`, `onlyReactor`) and are independent of the Mimboku router/executor path; direct `withdrawToken(address,address)` reverts `UNAUTHORIZED`, `execute`/`executeBatch` revert `CallerNotWhitelisted`, and direct `reactorCallback` reverts.

## 4. Before / after state at pinned block

Pinned Story fork block **26224404** (CI run `52183406470`; local pin `26223631` had the same balances):

| Address | Asset | Before | After PoC | Attacker delta |
|---|---|---:|---:|---:|
| `0x0fe03B89…AAb7f` (MimbokuExecutor) | USDT (`0x674843…cbc8`, 6 decimals) | 9,998 raw | 0 | +9,998 raw (0.009998 USDT) |
| `0x0fe03B89…AAb7f` (MimbokuExecutor) | WIP (`0x1514…0000`, 18 decimals) | 1 wei | 0 | +1 wei |
| `0x852143a4…4e64` (router) | native / all tokens | 0 | 0 | 0 |
| Attacker | mock token `M` | funded 1e18 | −2 wei spent | 2 wei cost |

CI Foundry log (`test_poc_drainExecutorResidue`, run 52183406470):

```text
executor_USDT: 9998
executor_WIP: 1
exploit_ok: 1
exploit_gas_used_call: 307988
attacker_deploy_gas: 1084745
attacker_USDT_gain: 9998
attacker_WIP_gain: 1
executor_USDT after: 0
executor_WIP after: 0
```

The same result is confirmed by `testFuzz_v3FakeOutputDrain(uint96)` and `testFuzz_v2FakeOutputDrain(uint96)` (1,000 fuzz runs each on the deployed router/executor at the fork) and a stateful invariant (`executorDustConservation` / `unlinkedCustodyUnchanged`, 160 calls in CI run 52185629431; full 51,200-call run limited by Story public RPC state expiry as recorded in result JSON).

## 5. Economics

- Gross extraction at pin: **9,998 raw USDT** (6 decimals = **0.009998 USDT**; Story bridged stgUSDT at ~$1) + 1 wei WIP (~$0). Gross ≈ **$0.009998**.
- Exploit call gas: **307,988 gas** (two params, both V2/V3 branches). A single-param drain would be lower; first-time attacker deployment of mock token + fake router = **1,084,745 gas**. Intrinsic 21,000 gas => ~1.414M gas first-time.
- Story gas price: `cast gas-price` = 100,000,023 wei = 0.100000023 gwei (base fee 23 wei; Storyscan average ~0.09 gwei). 1.414M × 0.1 gwei = 1.414e14 wei = **0.0001414 IP**. At Storyscan `coin_price`/exchange rate ≈ **$0.058803/IP**, gas cost ≈ **$0.0000083** (even at 1 gwei it is <$0.0001).
- No flash fee, no slippage (the attacker never sells a real token; USDT is already a stable asset), no capital lockup beyond 2 wei of a self-minted token.
- **Net positive ≈ +$0.00999** at the pinned block. The current extractable amount is dust-scale; the bug is latent and will drain any ERC-20 or WIP balance left in the executor (including future residuals from failed/partial routes or accidental transfers). The real risk is not the current ~1 cent but the arbitrary-output trust boundary and the `safeApprove` to an arbitrary route target.

## 6. Secondary / neighboring surfaces checked

- **SwapRouter02Executor `0xa266…` and `0xC4F1…`:** hold ~$20+ in tokens, but all state-changing functions are gated. Selectors: `withdrawToken(address,address)` (0x3aeac4e1), `0xcbd3abf8(address)` setters, `setReactor`, `setWhitelistedCaller`, `transferOwnership` (owner-only); `execute((bytes,bytes),bytes)` and `executeBatch` (whitelistedCaller-only); `reactorCallback` (reactor-only); no fallback. Deployed runtime was decompiled and every selector mapped; fork tests confirmed attacker calls revert and balances unchanged.
- **Reactor `0xbD0F…`:** standard UniswapX-lineage `execute`/`executeWithCallback`/`executeBatch`/`executeBatchWithCallback`; callback target is `msg.sender` (or the executor when the whitelisted caller calls `executor.execute`). Direct attacker `executeWithCallback` calls back the attacker, not the executor; no path to force `reactorCallback` on the executors. Holds zero balances.
- **Old router `0x5d23…` and old executor `0xAAb7…`:** old executor `executePath` is permissionless and has a `TODO: add only router modifier`, but it has no balance and no function pulls tokens from third parties; a crafted route only returns zero/moves its own absent balance. Old router has 0 custody and owner-only setters.
- **MimbokuV2Router02 A–D and unverified helper `0xd78…`:** zero balances; V2 routers pull only from `msg.sender`; no arbitrary-call surface to other contracts' allowances.
- **Victim approvals:** `MimbokuRouter.swapMultiroutes` pulls ERC-20 input only from `msg.sender`; a victim's allowance to the router is not spendable by an attacker (`test_router_cannot_spend_victim_approval`).

## 7. Reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_31/work/mimboku-aggregator/fuzz/test/MimbokuFinal.t.sol` (Foundry, solc 0.8.28, fork of Story `https://mainnet.datarpc.io`).
- Key tests: `test_poc_drainExecutorResidue`, `testFuzz_v3FakeOutputDrain`, `testFuzz_v2FakeOutputDrain`, `test_pinned_state_and_roles`, `test_unprivileged_admin_and_withdraw_paths_revert`, `test_router_cannot_spend_victim_approval`, `test_knownPositive_publicSweep_isDetected`, `MimbokuInvariantTest`.
- Run locally from harness dir:
  `FORK_RPC=https://mainnet.datarpc.io forge test --match-contract "MimbokuFinalTest|MimbokuInvariantTest" --fuzz-runs 1000 -vv`
- CI: `bash ci/ci_heavy.sh --wave 31 --slug mimboku-aggregator --job fuzz --timeout 45 --command 'mkdir -p ci-output && cd fuzz && FORK_RPC=https://mainnet.datarpc.io forge test --match-contract MimbokuFinalTest --fuzz-runs 1000 -vv | tee ../ci-output/mimboku_fuzz.log'` (run `52183406470`) and `invsmall` with `FOUNDRY_INVARIANT_RUNS=16 FOUNDRY_INVARIANT_DEPTH=10` (run `52185629431`).
- To reproduce manually: deploy a fake router contract whose `exactInputSingle` returns the executor's USDT balance; call `MimbokuRouter.swapMultiroutes` with one route `(fakeRouter, 1, mockToken, USDT, 0)` and `recipient=attacker`. No signature or role needed.

## 8. Fix

1. In `MimbokuRouter._routesValidation`, require every `route.routerAddress` to be in an owner-managed allowlist of canonical DEX routers (or derive the router deterministically from the pool/factory) and validate pool existence.
2. In `MimbokuExecutor`, do not trust the router call's return value: measure `tokenOut.balanceOf(address(this))` before/after each hop and use the actual delta as `amountOut`; pay out only the measured delta. Also require `executor` to hold no pre-existing balances (sweep to owner) and avoid arbitrary `safeApprove` to unvalidated targets (use exact approve + reset/allowlist).
3. Optionally add `nonReentrant` on `swapMultiroutes` and remove the permissionless legacy executor or leave it unfunded/guarded.

## 9. Skills used

- `nemesis-auditor`: Feynman→State→Feynman pass over the router/executor trust boundary. Feynman asked why the route target and `amountOut` are trusted; State mapped the coupled state pair (executor token custody ↔ route returned `amountOut`) and found no balance-delta invariant; Feynman re-checked `platformFee` rounding, recipient rewrite, and both V2/V3 branches. Converged on the fake-output drain of executor residue and excluded owner-gated SwapRouter02Executor/reactor custody.
- `state-inconsistency-auditor`: coupled states `MimbokuExecutor` actual token balance vs route-reported `amountOut`; external target's return is applied as custody outflow without a matching inflow; no invariant tying payout to balance delta. Verified fake output can overdraw only up to executor balance but not beyond; no authorized-balance tracking exists.
- `feynman-auditor`: why does `MimbokuExecutor` approve and call attacker-supplied `routerAddress`; why does it transfer `amountOut` from its own balance; what happens with `amountOutMinimum=0`; verified via deployed-bytecode fork PoC and fuzz/invariant; confirmed `SwapRouter02Executor` holds are independent and gated.
