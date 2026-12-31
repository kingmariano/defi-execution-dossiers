# NanoPort Aggregator — unauthenticated swap-helper `execute(bytes)` / fake-pool callback drains residual custody (Base + Arbitrum)

- **Protocol / queue:** NanoPort Aggregator (`nanoport-aggregator`, queue rank 1544, wave 31 agent 23) — DEX Aggregator / `aggregators`.
- **Chains / target contracts:**
  - **Base (`8453`) & Arbitrum (`42161`) — `0xe46cd81f44f83f599c5b1959f14ef37301ba9ef6`** (828-byte swap helper; runtime sha256 `251692ce4955ad39…`), deployed by co-operator `0x29e9…` via CREATE2 factory `0x4e59…` (Base block `46242426` salt `0x99d53e75…`; Arbitrum block `464350811`). Live residuals: **Base block `76101400`: 50.000017 USDC + 0.004728973567248727 WETH (~$57.51)**; **Arbitrum block `537257959`: 29.942622 USDC + 0.000101113008430155 WETH (~$30.10)**.
  - **Arbitrum (`42161`) — `0xb9049427aa8ad8a82f91e6639cca8ee4b8b55884`** (806-byte deployed swap helper; runtime sha256 `e3ba4d1497945d46…`), deployed 2026-03-02 block `437636254` via CREATE2 proxy `0x4e59…` (salt `0xbc1db873…`, initcode 821 bytes). Live residual at pinned block `537257959`: **10 USDC + 0.002342345283712234 WETH (~$13.7)**. Same CREATE2 address/runtime exists on Ethereum, Optimism, Avalanche (zero stable balances).
- **Protocol deployer / operator:** `0xF0E9286CfCB75c94ac19E99bCD93D814da55e304` is the DefiLlama adapter executor holdout (`tx_from` filter in `dimension-adapters/aggregators/nanoport/index.ts`) and deployer; co-operator `0x29e90c48082b5cc84cfc47a3adf87e3f3f1d86e1` funds/uses `0xb904…` and deploys sibling helpers.
- **Verdict:** **EXTRACTABLE** (HIGH confidence).

## Bug

`0xb904…` exposes `execute(bytes)` (selector `0x09c5eabe`) with **no caller authentication** (no owner check, no factory/proxy guard, no signature). The calldata is a 74-byte header (version=1, instruction count, packed deadline, 32-byte uuid, padding) followed by up to 8 fixed 86-byte instructions:

- byte 0: opcode `0` = Uniswap V3 pool swap;
- byte 1: `zeroForOne`;
- bytes 2..22: pool address (arbitrary);
- bytes 22..54: int256 `amountSpecified`;
- bytes 54..86: extra.

For opcode 0 the helper calls `pool.swap(...)` with `recipient = CALLER` (0x33 `CALLER` at pc 0x109), i.e. **the caller of `execute` receives the output tokens**. The Uniswap callback `uniswapV3SwapCallback` (selector `0xfa461e33`) requires that `msg.sender == slot2` (the attacker-chosen pool from the instruction) and that callback data equals `(uuid, loopIndex)`, then transfers the input token **from the helper's own token balance** to the pool. Thus any EOA/contract can direct the helper to spend its own token balances as swap input, while the swap output is sent to the attacker.

The helper's `2e1a7d4d` withdraw path is owner-gated (`store_e == msg.sender` where slot4 = executor), but `execute(bytes)` has no matching check.

`0xe46cd81f44f83f599c5b1959f14ef37301ba9ef6` (Base, same code on Arbitrum) has the same unauthenticated `execute(bytes)` loop, but its V3 swap recipient is `address(this)`. That does not save it: `execute` writes the attacker-chosen instruction pool into slot2 (`store_d`), then calls that pool with selector `0x128acb08`. In `uniswapV3SwapCallback` (`0xfa461e33`, shared entry with `0x23a69e75`/`0x2c8cbeb3`) the only checks are `msg.sender == slot2`, callback data equals `(uuid, loopIndex)`, and the balance delta equals the supplied delta; then it calls `CALLER.token0()`/`token1()` and `token.transfer(CALLER, delta)` from the helper's own balance. An attacker can therefore supply a fake pool contract whose `swap(...)` calls back the helper with the helper's full token balance as the delta, causing the helper to transfer its USDC and WETH to the attacker's fake pool. (No whitelist/canonical-factory check exists on `store_d`.)

The same missing-owner-check/fake-pool callback bug exists in the 806-byte Base variant `0xf3cecfb9dcff84eed2f13a634aac1a506626ca56` (its V3 recipient is `address(this)`, but its attacker-chosen pool callback `fa461e33` transfers the contract's tokens to `msg.sender`, enabling a fake-pool callback drain of its 3.862163 USDC); the identical 806-byte `0xb904…` is also present on Base with 0.227005 USDC residual. (Other helpers in the same lineage are owner-gated and not exploitable by an unprivileged caller.)

## Proof-of-concept

PoCs: `research/campaigns/remaining-defi-categories/waves/wave_31/work/nanoport-aggregator/poc/test/NanoPortBaseExploit.t.sol` (Base fork block 76101400: `test_exploit_drains_base_e46c_via_fake_pool`; Arbitrum fork block 537257959: `test_exploit_drains_arb_e46c_via_fake_pool`) and `test/NanoPortExploit.t.sol` (Arbitrum fork block 537257959: `test_exploit_drains_b904_via_unauthenticated_execute`).

### Base e46c fake-pool proof

Before at block 76101400: `0xe46c…` holds 50,000,017 raw USDC and 4,728,973,567,248,727 wei WETH. On Arbitrum at block 537257959 the same code/address holds 29,942,622 raw USDC and 101,113,008,430,155 wei WETH; the same `FakePool` test drains both (assertions pass). Attacker deploys `FakePool` (token0=USDC, token1=WETH), calls `0xe46c…execute(bytes)` with two opcode-0 instructions pointing to `FakePool` (uuid=0, indices 0 and 1). On the first call `FakePool.swap` calls back `uniswapV3SwapCallback(50,000,017, 0, abi.encode(uuid,0))`; the helper checks caller==slot2, data words, calls `FakePool.token0()`→USDC, transfers 50,000,017 USDC to FakePool and verifies balance delta. On the second call it calls back `(0, 4,728,973,567,248,727, abi.encode(uuid,1))`; helper uses `FakePool.token1()`→WETH and transfers the entire WETH balance. FakePool forwards both to the attacker. Test asserts helper balances become 0 and attacker delta equals the full balances.

### Arbitrum b904 proof

Before state (pinned block `537257959`):

| Account | USDC (6 decimals) | WETH (18 decimals) |
|---|---:|---:|
| `0xb904…` | 10,000,000 (10 USDC) | 2,342,345,283,712,234 (0.002342345283712234 WETH) |
| attacker `0x1234567890AbcdEF1234567890aBcdef12345678` | 0 delta | 0 delta |

The attacker calls `0xb904…` with two V3 instructions against the canonical Arbitrum USDC/WETH 0.05% pool `0xc6962004f452bE9203591991D15f6b388e09E8D0` (token0=WETH, token1=USDC):

1. `zeroForOne=false`, `amountSpecified=10,000,000` (10 USDC in from `0xb904…`): pool sends **6,308,465,060,402,750 wei WETH** (`0.00630846506040275 WETH`) to attacker; callback pulls 10 USDC from `0xb904…` to pool.
2. `zeroForOne=true`, `amountSpecified=2,342,345,283,712,234` (full WETH balance of `0xb904…`): pool sends **3,709,307 raw USDC** (`3.709307 USDC`) to attacker; callback pulls the WETH from `0xb904…` to pool.

After state: `0xb904…` = 0 USDC / 0 WETH; attacker delta = **+3.709307 USDC + 0.006308465060402750 WETH** (the `test_exploit_drains_b904` assertion, pass, locally and in CI artifact `waves/wave_31/work/nanoport-aggregator/ci-artifacts/...`).

## Economics

- **Base e46c (primary, larger):** attacker receives the full **50.000017 USDC + 0.004728973567248727 WETH** with zero upfront capital and one ~1.15M-gas Base transaction (gas ≪ $0.05). At WETH $1,588.898 that is **≈ $57.51** (50.000017 + 7.514 USDC-eq). PoC `test_exploit_drains_base_e46c_via_fake_pool` passes against deployed bytecode at Base block 76101400 (attacker gains 50,000,017 raw USDC + 4,728,973,567,248,727 wei WETH).
- **Arbitrum e46c:** attacker receives **29.942622 USDC + 0.000101113008430155 WETH** ≈ **$30.10** (29.942622 + 0.16066 USDC-eq) with zero upfront capital; PoC passes at block 537257959.
- **Arbitrum b904:** attacker receives **3.709307 USDC + 0.006308465060402750 WETH** ≈ **$13.73** (3.709307 + 10.0235 USDC-eq) with zero upfront capital and one ~200k-gas Arbitrum tx; PoC `test_exploit_drains_b904_via_unauthenticated_execute` passes at block 537257959.
- **Combined directly demonstrated extraction ≈ $101.35** ($57.51 Base e46c + $30.10 Arb e46c + $13.73 Arb b904). Additional unclaimed residual identified: Base `0xb904…` 0.227005 USDC (~$0.23) via the same unauthenticated execute, Base `0xf3cecfb9…` 3.862163 USDC (~$3.86) via unauthenticated execute + fake pool callback (not included in the $101.35), plus zero-stable-balance helpers on ETH/OP/Avalanche.

## Path / trigger

1. Any unprivileged EOA or contract calls `0xe46c….execute(bytes)` (or `0xb904….execute(bytes)`) with a valid 74-byte header + 86-byte V3 instructions.
2. No `msg.sender`/owner check exists; `execute` calls the attacker-chosen instruction pool. For `0xe46c…`, the helper trusts that pool as `store_d` and its callback pays the attacker-chosen token to `msg.sender` after only the attacker-set uuid/index check; for `0xb904…` the pool swap itself sends output to `CALLER`.
3. Two instructions drain both USDC and WETH residuals to the attacker.

Arbitrum b904 detail: 1) `zeroForOne=false`, 10 USDC exact-in -> attacker receives 0.006308465060402750 WETH; 2) `zeroForOne=true`, 0.002342345283712234 WETH exact-in -> attacker receives 3.709307 USDC; b904 USDC/WETH balances both become 0.

## Risks / notes

- No user approval/signature is needed; anyone can front-run the drain. This is a real residual-value loss, not a privileged/owner path.
- The drain is bounded by each helper contract's live token balance (USDC/WETH residual from prior swaps; Base `0xe46c…` ≈ $57.5, Arbitrum `0xe46c…` ≈ $30.1, Arbitrum `0xb904…` ≈ $13.7, Base residuals `0xf3ce…`/`0xb904…` ≈ $4.1 total). It is **not** a safety or solvency claim for third-party DEXes/aggregators (Uniswap, Odos, ParaSwap, KyberSwap) or user wallets.
- The `0xb904…` address on other chains (ETH/OP/Avalanche) had zero stable balances at audit blocks; Base has the small residual noted above. Base `0x485d…` holds 10 USDC but its execute is owner-gated (`slot4=0xF0E`). Base `0x7021…`/`0x1bb1…` hold stuck WETH but their runtime begins with `RETURN`/stack-underflow (funds unreachable, not extractable).
