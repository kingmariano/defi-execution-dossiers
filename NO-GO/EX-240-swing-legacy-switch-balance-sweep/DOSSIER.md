# Swing — Legacy Switch `swap()` sweeps contract-held residual balance to any caller (Polygon)

- **Campaign:** remaining-defi-categories (DEX Aggregator / `aggregators`), Wave 33 Agent 01 (Swing).
- **Verdict:** `EXTRACTABLE` — confidence **HIGH** (deployed-bytecode fork PoC in CI; live state read at pinned block).
- **Protocol:** Swing (swing.xyz / Switch DEX aggregator family).
- **Chain:** Polygon PoS (chain id 137).
- **Vulnerable contract:** `0xf663f00147b03487f94fD4a3DC4E76Fb6B2C7D85` — legacy `Switch` contract, deployer `0xbdb82d89731de719cae1171c1fa999e8c13ce77a` nonce 22 (block 14,796,891, 2021-07-22; runtime code 13,015 bytes, unverified).
- **Pinned block:** **99,800,000** (Polygon), timestamp 1,798,405,532; base fee 250 gwei.
- **No admin/privileged role is involved.** The contract has no owner/withdraw path; the function is permissionlessly callable.

## Summary
Swing's 2021 legacy `Switch` is a fork of the 1inch `OneSplit` aggregator (`swap(address,address,uint256,uint256,uint256[],uint256)`, `getExpectedReturn`, `switchView`). Its `swap()` pulls `amount` from `msg.sender` but then derives the amount to actually swap from the **contract's entire `fromToken` balance** (`fromToken.universalBalanceOf(address(this))`) and pays the **contract's entire `destToken` balance** to `msg.sender`. With `amount = 0` and `msg.value = 0`, `universalTransferFrom` is a no-op and the contract swaps **its own residual native balance** into the destination token and sends the full output to the caller.

At pinned block 99,800,000 the contract holds exactly **1 MATIC** (`1,000,000,000,000,000,000` wei). Calling `swap` with:

- `fromToken = 0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE` (ETH/native sentinel)
- `destToken = 0x2791Bca1f2de4661ED88A30C99A7a9449Aa84174` (USDC.e on Polygon)
- `amount = 0`, `minReturn = 0`, `flags = 0`, `msg.value = 0`
- `distribution = [0, 0, 1, 0, 0, 0]` (Sushiswap route; returned by the contract's own `getExpectedReturn`)

causes the contract to wrap its 1 MATIC into WMATIC, swap it on the Sushiswap pair `0xcd353F79d9FADe311fC3119B841e1f456b54e858` and transfer **56,316 USDC.e micro-units (0.056316 USDC.e)** to the caller. Confirmed by `cast call --trace` against the deployed code and by the Foundry fork PoC in CI.

## Bug / path
1. `0xf663...` holds 1 MATIC residual balance (from a 2021 test/deployment interaction; no owner recovery function exists, and the legacy contract has no withdrawal entry point).
2. `swap(ETH, USDC.e, amount=0, minReturn=0, [0,0,1,0,0,0], flags=0)` is called with no value and no approvals.
3. `universalTransferFrom(msg.sender, address(this), 0)` returns immediately (`amount == 0`).
4. `remainingAmount = fromToken.universalBalanceOf(address(this))` = contract's 1 MATIC.
5. `distribution[2] = 1` → `parts = 1`, `lastNonZeroIndex = 2`; at `i == lastNonZeroIndex`, `swapAmount = remainingAmount = 1e18`.
6. `_swapOnSushiswap` path wraps 1 MATIC (`WMATIC.deposit{value:1e18}`), transfers 1 WMATIC to the pair, pair swaps to 56,316 USDC.e sent to the contract.
7. `returnAmount = destToken.universalBalanceOf(address(this)) = 56,316`; `destToken.universalTransfer(msg.sender, 56,316)` pays the caller.

The same root cause affects any legacy-family `Switch` contract that ever holds a residual balance (28 legacy contracts on Polygon/BSC/Avalanche/Gnosis); currently only `0xf663...` holds a positive native/real-token balance (1 MATIC). Later `Switch` v2+ deployments (owner `0xE5E020...`) fixed the input accounting to use `amount` (not contract balance), so their residuals (e.g. 28.39 USDC.e on Polygon `0x851f...`) are trapped and onlyOwner-recoverable, not permissionlessly extractable.

## Before / after state (pinned block 99,800,000)
| State | Before | After |
|---|---|---|
| `0xf663...` native balance | `1,000,000,000,000,000,000` wei (1 MATIC) | `0` wei |
| `0xf663...` USDC.e balance | `0` | `0` |
| Caller USDC.e balance | `0` | `+56,316` (6-dec units) = 0.056316 USDC.e |
| Caller native balance | `0.01 MATIC` (gas only) | unchanged |

## Economics (net positive)
- Gross output: **56,316 USDC.e** (0.056316 USDC.e), equal to the contract's own `getExpectedReturn(ETH, USDC.e, 1e18, 1, 0)` quote at block 99,800,000.
- Gas: CI fork test used **206,001** gas (measured inside test; trace execution 148,178 + call overhead); pinned block base fee **250 gwei** ⇒ gas cost = `206,001 × 250 gwei = 51,500,250,000,000,000 wei = 0.00005150025 MATIC`.
- MATIC value from the same AMM quote: `1 MATIC = 56,316 USDC.e` (6-dec), so gas cost ≈ `0.00005150025 × 0.056316 = 0.00000290 USDC.e`.
- **Net profit ≈ +0.056313 USDC.e (~$0.056)** with **zero capital**, no flash loan, no slippage (`minReturn=0`), no bridging, no lockup. Trigger is the single permissionless call above; no timing/oracle gate.

## PoC / reproduction
- Foundry harness: `research/campaigns/remaining-defi-categories/waves/wave_33/work/swing/poc/test/SwingSweep.t.sol`
  - `test_sweep_legacy_switch()` — deterministic fork at block **99,800,000**; asserts contract balance 1 MATIC, calls `swap` from attacker with `amount=0`, asserts output == quote, contract native balance becomes 0, and gain exceeds gas value.
  - `testFuzz_sweep_any_caller(uint256)` — 1,000 fuzz runs (8 fixed caller addresses to avoid archive-RPC fan-out), all sweep 56,316 USDC.e and zero the contract balance.
- CI runs (GitHub Actions, machine `github-actions`):
  - PoC **run 52186294049** (job `poc`) — PASS, artifact `work/swing/ci-artifacts/run-52186294049/`.
  - Fuzz **run 52186635496** (job `fuzz2`) — PASS (`runs: 1000`), artifact `work/swing/ci-artifacts/run-52186635496/`.
- JSON-RPC command equivalent (read-only): `cast call 0xf663... "swap(address,address,uint256,uint256,uint256[],uint256)(uint256)" 0xEeee... 0x2791... 0 0 "[0,0,1,0,0,0]" 0 --from <any> --rpc-url <polygon archive>` returns `56316`.
- Trace: `work/swing/evidence/swing_trace.txt` (latest block trace shows `WMATIC.deposit{value:1e18}`, Sushiswap `swap(0,55895,...)`, USDC.e `transfer(caller,55895)`).

## Risks / notes
- Non-custodial aggregator; impact is limited to residual balance held by the legacy contract (1 MATIC), not user approvals or contract deposits. No arbitrary-call/approval-drain path was found in legacy or v2+ `Switch` code.
- Other legacy `Switch` contracts (`0xb9e150...`, etc.) share the same balance-sweep behavior; current balances on Ethereum/BSC/Avalanche/Gnosis were scanned and found zero in native and major tokens (only spam airdrops on Polygon). New v2+ Switch contracts hold residual USDC/ETH/MATIC but use amount-based accounting and revert on zero input, so those funds are not unprivileged-extractable.
- Admin/governance paths (owner `0xE5E020...` on v2+ contracts; `withdrawTokens`/`withdrawEther`) are privileged and excluded.
