# Soheil.fi Aggregator — permissionless sweep of tokens stranded in SoheilRouter (`_payOut` full-balance bug)

**Target:** `soheil.fi-aggregator` — Soheil.fi Aggregator (DEX Aggregator, aggregators track, wave 32 / agent 19)
**Verdict:** `EXTRACTABLE` (no EX number assigned; parent assigns from EX-01)
**Confidence:** LOW (deployed-router bug and token sweeps are proven; net economics are small, gas-sensitive, and depend on the market value/liquidity of stranded airdropped tokens)
**Chains:** Polygon (21 stranded tokens, ~$0.1099 valued at DEXscreener prices) and Base (CLAUDE 11.0 tokens, ~$0.0107). Same 8304-byte router on 27 chains; native balance is zero on every chain.
**Snapshots:** Polygon block `99806652`; Base block `76125681`; token table in `work/soheil.fi-aggregator/evidence/router_token_holdings.json`. CI fork tests executed on a fresh Polygon mainnet fork block `99806349` and Base mainnet fork in CI run `52190305515`.

## Affected address

| Chain | Contract | Role | Code | Native balance |
|---|---|---|---:|---:|
| 27 EVM chains | `0x54EbB98508978fdF2464345f21594162617CDFa1` | `SoheilRouter` (verified source `work/soheil.fi-aggregator/source/src/SoheilRouter.sol`, solc 0.8.30) | 8,304 bytes, keccak `0x2797a104e3fca6f3be0038fcc32624293cb2bebf885691081b7567134f47d386` on the 6 chains checked; 8304 bytes on all 27 | 0 wei on all 27 |
| Polygon | `0x68b3465833fb72A70ecDF485E0e4C7bD8665Fc45` | allowed Uniswap SwapRouter02 used as a benign no-op target (`refundETH()` = `0x12210e8a`, allowed at snapshot) | — | 0 |
| Base | `0x2626664c2603336E57B271c5C0b26F421741e481` | allowed Uniswap SwapRouter02 used as benign no-op target (`refundETH()`, allowed at snapshot) | — | 0 |

The router is deployed deterministically via Arachnid's factory `0x4e59b44847b379588920ca78fbf26c0b4956c` by EOA `0xdfd35784f83a0a860420396059f38cb03f9b295e`; owner `0x9F7c0D7947aBc2c8d2c9c5c9bC727A5271d52d56`, fee collector `0x5dc9Cdd4C4e8934FBea55Ce4C00F66FD30E35Eb2`, `soheilBps=10`, `MAX_FEE_BPS=100`, `TARGET_DELAY=172800`, `paused=false`.

## Stranded token holdings at snapshot

All balances below are held by the router at the pinned snapshot (not user funds in flight; router returns all trade proceeds in `_payOut` unless tokens are directly transferred/airdropped to it).

### Polygon — 21 tokens, total valued ~$0.1099

Top valued rows (full 21-row table with raw balances/prices/pairs in `evidence/router_token_holdings.json`):

| Symbol | Token address | Amount | Price USD | Value USD | DEX liquidity USD |
|---|---|---:|---:|---:|---:|
| VIRTUAL | `0x49182d15424263c042bf0b1307b0fdca5adadb05` | 95,648,014 | 2.052e-10 | 0.019627 | 164,168 |
| EVAA | `0xfb106b267d23a037893509e361275dcea6f55266` | 110 | 8.951e-05 | 0.009846 | 71,614 |
| MOONCAT | `0x111fb71a5c70435865e6fb190a7e79d89c4a1111` | 109,086 | 8.896e-08 | 0.009704 | 7,120 |
| FELY | `0xe9e58a332c63385146f9b5cafd90318895aa592f` | 54,704 | 1.773e-07 | 0.009699 | 141,855 |
| NB3 | `0x74d7f2e15d68bf59754b6a09a0e15a33e77cee45` | 576,547 | 1.651e-08 | 0.009519 | 132,159 |
| AI (Open AI) | `0xeec2e6f8bbe410ec8bc9f557a4930ccc9aed1de7` | 50,025,012 | 1.853e-10 | 0.009270 | 148,249 |
| GM | `0xc7151b6888dd6edd2e99af41b50a8a7090ff3b18` | 1,004 | 9.133e-06 | 0.009170 | 730,685 |
| AI (Cloud AI) | `0xc098ff539aa6354860d3d26753c673217b258d68` | 20 | 4.484e-04 | 0.008968 | 358,749 |
| GENESIS | `0x1dd051cdb0e60e28ddc47ea2278285e43f4df681` | 50,175 | 1.783e-07 | 0.008946 | 142,715 |
| USDT.o | `0x2f308f446f8a24bd488d072259028ee6ead4ef3e` | 100 | 4.005e-05 | 0.004005 | 320,449 |
| SANTA | `0xeb7ac98e4fff85faba8ecaa10d0ded182b3294af` | 190,000 | 2.095e-08 | 0.003980 | 167,682 |
| ENERGY | `0x9c85f3c7dcbbbdd7406aa2c4e290755d28977f4d` | 1,052,611 | 3.204e-09 | 0.003373 | 256,329 |
| SHFL | `0x45850fdc1cb2d1857b6b898c8a17074daebf9fd1` | 50,000 | 2.734e-08 | 0.001367 | 218,750 |
| CHUMP | `0xc5ff318fa036e36a411cee236b8b7722d3d43867` | 60,000 | 2.205e-08 | 0.001323 | 176,472 |
| POLYS | `0x309455ef4f1a039ef7befd8efb3ecc4121897987` | 50,000 | 1.812e-08 | 0.000906 | 145,035 |
| BUN | `0x5f1111332f3c830d08ece1aaccaef5c083fa02a1` | 12,345 | 1.651e-08 | 0.000204 | 132,160 |
| NAI | `0xef038ec5e60ce4be1bef13d04d61e5ab16ab10c7` | 15 | 1.372e-07 | 0.000002 | 109,838 |
| AAI | `0x7708ba0db501926e5444cbeda8ed5b86ec98795f` | 0.009345 | 1.674e-07 | ~0 | 133,935 |
| GENESIS (alt) | `0xaaa68b730ae494e869865c647364da18b01c9000` | 100 | no DEX pair | 0 | — |
| CES | `0x7863fa88c4083e3daa569c4431fe2ab6b8debb1b` | 25 | no DEX pair | 0 | — |
| GAMEN | `0x62333c40f3dadcf11ef71943e5a10eaa6c69f225` | 15 | no DEX pair | 0 | — |

### Base — 1 token, total valued ~$0.0107

| Symbol | Token address | Amount | Price USD | Value USD | DEX liquidity USD |
|---|---|---:|---:|---:|---:|
| CLAUDE | `0xA8DEF24B9e5cF402E14D6f94e2e460499377d3aa` | 11.0 | 0.0009706 | 0.010677 | 921,165 |

Ethereum / Arbitrum / Optimism / Unichain / Plasma checks found 0 mainnet-token holdings (Optimism/Plasma only zero-value spam tokens); native balance is 0 on all 27 chains. Some Polygon tokens may be low-liquidity/honeypot airdrops; the table records DEXscreener prices at snapshot as the only available valuation and confidence is LOW for that reason.

## Bug

`SoheilRouter._payOut()` pays the recipient from the router's **entire current token balance**, not from the trade's received amount:

```solidity
function _payOut(Trade calldata t, uint256 outBefore) private returns (uint256 amountOut) {
    // Same token in and out: whatever is left is the output
    amountOut = t.tokenOut == t.tokenIn ? _balance(t.tokenOut) : _balance(t.tokenOut) - outBefore;
    if (amountOut < t.minOut) revert TooLittleOut(amountOut, t.minOut);
    if (amountOut > 0) _send(t.tokenOut, t.recipient, amountOut);
    if (t.tokenOut != t.tokenIn) {
        uint256 leftover = _balance(t.tokenIn);
        if (leftover > 0) _send(t.tokenIn, t.recipient, leftover);
    }
    ...
```

For `tokenIn != tokenOut`, `_payOut` sends `leftover = IERC20(tokenIn).balanceOf(address(this))` to caller-chosen `recipient`. That is the router's whole pre-existing `tokenIn` balance plus any amount just pulled from the caller. For `tokenIn == tokenOut`, it sends the whole `tokenOut` balance via `amountOut`. The design comments assume "nothing stays in the contract between transactions" and rely on owner-only `sweep()` for mistaken token sends, but any unprivileged `trade()` caller can sweep those tokens first.

`_takeIn` only requires pulling `amountIn` (min 1 atomic unit) of `tokenIn` from `msg.sender`. To sweep a stranded token, the caller must hold/approve `1` atomic unit of that token (cost ≈ one atomic unit + DEX acquisition gas) and pass any allowed target call. An allowed Uniswap SwapRouter02 `refundETH()` call (`0x12210e8a`) succeeds as a benign no-op (`outBefore`/`balance` unchanged; `minOut=0` is accepted). `soheilBps=10` fees on `amountIn=1` round to 0, so no fee reduces the sweep.

Admin functions (`sweep`, `announceTarget`, `removeTarget`, `setFeeCollector`, `setSoheilBps`, `setPaused`, `transferOwnership`) revert for an unprivileged caller; the bug is entirely in the permissionless `trade()` payout path, not an admin leak.

## Path / state change

Polygon (`chainId=137`, fork from `https://polygon-bor-rpc.publicnode.com`):

1. Caller obtains 1 atomic unit of a stranded token (e.g., `deal(token, attacker, 1)` models DEX purchase; market cost ~1 wei-unit of the token plus swap gas), approves `SoheilRouter` for it, and calls `trade`:
   - `tokenIn = strandedToken`, `amountIn = 1`, `tokenOut = WETH (0x7ceB...f619)`, `minOut = 0`, `recipient = attacker`, `integrator = address(0)`, `integratorBps = 0`, `maxSoheilBps = 10`
   - `calls = [{target: Uniswap SwapRouter02 0x68b3...5Fc45, value: 0, approveToken: 0, approveAmount: 0, data: 0x12210e8a (refundETH())}]`
2. `_takeIn` pulls 1 atomic unit from attacker and measures `received = 1`; `_takeFees` sends 0 (10 bps of 1 = 0).
3. `_run` validates the allowed target and selector, calls `refundETH()` (no-op success, no approval needed).
4. `_payOut` (`tokenIn != tokenOut`) computes `amountOut = 0` (WETH balance unchanged ≥ `minOut=0`), then reads `leftover = token.balanceOf(router)` = **full pre-existing balance + 1** and sends all of it to `recipient=attacker`. Router token balance becomes 0.

Before/after (all 21 Polygon tokens looped in `test_sweep_all_router_tokens`; all succeed, gas ≈ 92,125–92,542 gas each):

- Router token balance: `pre` → `0` for every held token (21 tokens; e.g., VIRTUAL 95,648,014 → 0; AI-openai 50,025,012 → 0; AI-cloud 20 → 0; USDT.o 100 → 0; etc.)
- Attacker token gain: exactly `pre` per token (plus the 1 atomic unit supplied), e.g., VIRTUAL +95,648,014; attacker initially sends 1 unit.
- Router native/other token balances unchanged; owner/fee collector/admin state unchanged.

Base (`chainId=8453`, fork from `https://base-rpc.publicnode.com`): identical call with `tokenIn=CLAUDE 0xA8DE...d3aa`, `tokenOut=WETH 0x4200...0006`, target SwapRouter02 `0x262666...e481` `refundETH()`; `pre = 11e18` CLAUDE → router 0, attacker gains 11e18 CLAUDE (plus 1 wei supplied); gas `382,144` for the test including setup/trade.

## Economics

- Gross valued tokens at snapshot: Polygon ~$0.1099 (21 tokens; values above), Base ~$0.0107 (CLAUDE) → total **~$0.1206** at DEXscreener prices. Some Polygon airdrops have no pair/liquidity ($0) and several are likely promotional spam/honeypot tokens, so realizable value is uncertain; confidence LOW.
- Gas per token: `trade()` call itself was measured at **~92,125–92,542 gas** on Polygon. A minimal attacker EOA flow additionally needs token acquisition (e.g., ~120–150k gas swap) and approval (~46k gas), total ~260–290k gas/token. At Polygon snapshot gas price 280 gwei and POL ≈ $0.0567, ~288k gas ≈ 0.0806 POL ≈ **$0.0046/token**. Top-10 valued tokens sum ~$0.099; gas ~$0.046 → net ≈ **+$0.053** before sell-side gas. Sweeping all 21 (~$0.110) with ~$0.096 gas is marginal (~+$0.014).
- Base CLAUDE: ~92k trade + ~150k swap + ~46k approve ≈ 288k gas at 6,000,000 wei ≈ 1.73e12 wei = 0.00000173 ETH ≈ **$0.0028**; gross $0.0107 → net ≈ **+$0.0079**.
- Trigger is permissionless and repeatable for any token later sent to the router; there is no oracle/timing/capital lockup gate. Even if only the top few tokens are swept (VIRTUAL, EVAA, MOONCAT, FELY, NB3, AI-openai, GM, AI-cloud, GENESIS-1dd, USDT.o), gross is ~$0.098 and gas ~$0.046, net ~+$0.05 on Polygon before sale execution; token sale slippage/liquidity and possible honeypots are the primary unknowns.
- Fee bypass note: with `amountIn=1`, `soheilFee = floor(1*10/10000) = 0`; the sweep pays no protocol fee. Even with a larger `amountIn`, the entire pre-existing balance is paid out and the fee only applies to the newly supplied amount.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_32/work/soheil.fi-aggregator/fuzz/test/SoheilTest.t.sol`
- CI: `bash ci/ci_heavy.sh --wave 32 --slug soheil.fi-aggregator --job fuzz-invariant3 --timeout 45 --command 'cd fuzz && set -o pipefail; forge test -vv 2>&1 | tee ../ci-output/soheil_tests.log'`
- CI run: `52190305515` — status success; artifact:
  `research/campaigns/remaining-defi-categories/waves/wave_32/work/soheil.fi-aggregator/ci-artifacts/run-52190305515/audit-ci-w32-soheil.fi-aggregator-fuzz-invariant3/`
- Key results from CI log:
  - `[PASS] test_sweep_all_router_tokens()` — `nonzero router tokens: 21`, `swept tokens: 21`, each `trade gas` ~92,125–92,542 (one 111,110 outlier), router balances → 0.
  - `[PASS] test_sweepCLAUDE_base()` — `router CLAUDE before: 11000000000000000000`, router emptied, attacker gain = pre.
  - `[PASS] invariant_victim_and_admin_state_preserved() (runs: 100, calls: 50000, reverts: 0)`
  - 6 fuzz properties × 1,000 runs = 6,000 fuzz runs PASS, including known-positive `VulnRouter` arbitrary-payer approval drain (1,000/1,000 fires), victim allowance-preservation, admin revert, fee/accounting bounds, pre-existing-balance sweep invariant, invalid trade params.
- Local reproduction:
  `cd research/campaigns/remaining-defi-categories/waves/wave_32/work/soheil.fi-aggregator/fuzz && forge test --match-contract 'SoheilPolygonTest|SoheilBaseTest' -vv`
  (test `setUp` forks the public Polygon/Base RPC at latest; balances verified at Polygon block `99806652` / Base block `76125681`).

## Risks / notes

- The swept tokens are balances already stranded in the router (airdrops/direct transfers/accounting leftovers), not user wallet balances or standing allowances; `_pull` uses `transferFrom(msg.sender, router, amountIn)` and never names another payer. The victim-allowance fuzz confirms no third-party allowance spend.
- The same sweep bug exists on all 27 chains where the router is deployed (same 8304-byte code) whenever a token is sent to the router; native `address(this).balance` is also swept to `msg.sender` when both `tokenIn` and `tokenOut` are non-native, and native balance is currently 0 on all 27.
- Token prices are DEXscreener snapshot quotes; several Polygon tokens appear to be low-quality airdrops with unknown transfer restrictions/honeypot status. The Base CLAUDE token has ~$921k DEX liquidity and 685k holders; Polygon VIRTUAL/EVAA/AI/GM etc. have quoted pairs with $70k–$730k liquidity. Even restricting to CLAUDE alone (~$0.0107 gross, ~$0.0028 gas) the path is positive but tiny; confidence is LOW because gas volatility and token saleability dominate.
- Fix: compute `amountOut` from the trade's actual balance delta and refund only the caller's accounted input (`receivedAmount`), never `token.balanceOf(this)`/`address(this).balance`; do not send pre-existing token balances to arbitrary `recipient`; keep emergency `sweep` owner-only. Also make `minOut > 0` or bound `amountIn` if desired.
- Admin paths are correctly gated (`onlyOwner`); `applyFeeCollector` reverts while no pending collector; `announceTarget` enforces 2-day delay; no admin takeover found.

## Skills used

`nemesis-auditor` + `state-inconsistency-auditor` + `feynman-auditor`:
- State inconsistency: mapped `_takeIn` received amount vs `_payOut` full-balance reads for both `tokenIn == tokenOut` and `tokenIn != tokenOut`, confirming that pre-existing router token balances are paid to the caller and that fees are computed only from `received`.
- Feynman: challenged the "nothing stays in contract" comment and verified on deployed Polygon/Base forks that direct airdropped balances are reachable through a normal `trade` with an allowed no-op `refundETH()` call; also verified owner-only admin paths and victim-allowance isolation.
- Nemesis loop: converged on the minimal 1-atomic-unit input + zero `minOut` sweep path, then reconciled all 21 Polygon and Base CLAUDE holdings, gas, and market valuations in the CI harness.
