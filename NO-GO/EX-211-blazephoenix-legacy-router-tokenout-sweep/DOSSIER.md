# BlazePhoenix — legacy Router preexisting tokenOut balance sweep (Base WETH drain)

**Protocol:** BlazePhoenix (`blazephoenix`, queue rank 1435, wave 29 agent 19, DEX Aggregator / `aggregators`)
**Verdict:** **EXTRACTABLE — HIGH**
**Primary chain / pinned block:** Base mainnet block **74512823** (current-family state read at Base 74512823, Ethereum 26698046, Optimism 161245041, Arbitrum 536187606, Robinhood 145408076; Robinhood `eth_call` sweep confirmed at block 145432773)
**PoC:** `waves/wave_29/work/blazephoenix/fuzz/test/LegacyRouterDrain.t.sol`, `LegacyRouterDrainFuzz.t.sol`, `OldRouterDrain.t.sol`, `RobinhoodRouterDrain.t.sol`
**PoC logs:** `waves/wave_29/work/blazephoenix/evidence/poc_legacy_router_drain_base.log`, `poc_legacy_router_fuzz.log`, `robinhood_router_sweep_call_v2.json`

## 1. Affected deployments

BlazePhoenix publishes a five-chain V1 family (Router/Quoter/Hub/Solver, immutable non-proxy contracts, solc 0.8.28, Sourcify exact-match on all chains) from one EOA deployer `0x5f599f13cb760A9ee3d2DA9dAB1083Db6dF3e4c8`:

| Chain | Router (14,624 B) | Quoter (9,449 B) | Hub (14,637 B) | Solver (21,333 B) |
|---|---|---|---|---|
| Base | `0x2a779f9Be49aac57495A8B6467Cc325a8a47Eb9f` | `0x4cef0615614b212895f45aa1d4833b16666e18d3` | `0x428554dee93a1b8b5bc6fd19addafe55106fc04c` | `0xb1902990260975dd4c89ad74b1f317bc100cb830` |
| Ethereum | `0xe1ae5f49013920cf71de8ced4043e14c4d63416b` | `0x4a20aa0912388ff7a9221ab6bfc224cc20baa0c3` | `0xc4fa9a5720fe3294d3aa9fc427e2a760591e57ae` | `0xc124d91258db0c14bf13b826cf64e16bfea8a73e` |
| Optimism | `0x7262e7483ab6f0db7b8f90ec3a9de3b02ab36f6a` | `0xfb18ef6f62a0278a273af4b7a46b454f9e482dc2` | `0x23113e72165a034265ab8bf2277ccb7a85cb7483` | `0x0c0d96b237faba8fe5e8ae77754ef29109d2b33f` |
| Arbitrum | `0x7262e7483ab6f0db7b8f90ec3a9de3b02ab36f6a` | `0xfb18ef6f62a0278a273af4b7a46b454f9e482dc2` | `0x23113e72165a034265ab8bf2277ccb7a85cb7483` | `0x0c0d96b237faba8fe5e8ae77754ef29109d2b33f` |
| Robinhood | `0x7262e7483ab6f0db7b8f90ec3a9de3b02ab36f6a` | `0xe1ae5f49013920cf71de8ced4043e14c4d63416b` | `0x23113e72165a034265ab8bf2277ccb7a85cb7483` | `0x0c0d96b237faba8fe5e8ae77754ef29109d2b33f` |

**Vulnerable deployment (the proven drain):** Base legacy Router `0xc08Dd989c974e25185907A81394c8a4EE66b195C` (deployer CREATE nonce 129, 10,410-byte runtime, unverified source, `VERSION()` = `1.0.0`, admin `0x5f599f13…`, treasury1 `0x921B9Edb…`, treasury2 `0x56ac837B…`). It holds **76,749,516,707,846 wei WETH** (+ 25 SAOR with no DEX pair).

**Same-code comparators on Base (delta-safe, preexisting WETH untouched):**

| Address | Deployer nonce | Runtime | WETH balance | Behaviour |
|---|---:|---:|---:|---|
| `0x365e2Efc202d4319B4E9c05706A29e3674A0FD87` | 71 | 9,726 B | 48,639,947,465,180 wei | pays swap delta only; normal WETH→USDC→WETH route leaves preexisting WETH |
| `0xa0b5728E330Cc8bfcDCc8E2E1Da84679C758F5D3` | 93 | 9,726 B | 48,639,785,940,861 wei | pays swap delta only; preexisting WETH untouched |

**Lineage / full address set:** `addresses/blazephoenix.json` (46 deployment rows) + `waves/wave_29/work/blazephoenix/evidence/{deployer_lineage.json,base_created_sources.json,probe_addrs.json}`. The single deployer EOA (`0x5f599f13…`, no factory) created 32 code-bearing contracts on Base (nonce 249) and 4 each on Ethereum/Optimism/Arbitrum/Robinhood. The Base scan accounts for the current V1 family, legacy staking v3 (`0x3f60C7aa0c36a78D200405feBE143d2Cf3fA0c77`, 18,869 B), vesting (`0xc4fa9a5720fe3294d3aa9fc427e2a760591e57ae`, 1,560 B), cards (`0xc124d91258db0c14bf13b826cf64e16bfea8a73e`, 7,874 B), legacy token (`0x23113e72165a034265ab8bf2277ccb7a85cb7483`, 2,101 B), six legacy router/hub/solver iteration sets (9726, 10410, 13335, 13922, 6207, 12903, 13719, 5994, 14686 B) and the new official BZPX launchpad token (`0x2a05f61d75b0ef417b25d321da86a420ae4a6222`). No value-holding contract family is missing. Legacy staking holds 180,000,000 and vesting 113,000,000 of old BZPX, which has no market/DEX pair (USD ≈ 0); the new BZPX token is an AdvancedLaunchTokenV7 `BaseStonk` launchpad token.

## 2. Bug

The legacy Router's `swapExactIn(Route calldata route, uint256 amountIn, uint256 userMinOut, address recipient, uint256 deadline)` measures the final delivered amount as the Router's **whole balance** of `hop.tokenOut` (`totalReceived = IERC20(hop.tokenOut).balanceOf(address(this))`) instead of the pre-swap baseline delta, and treats the caller-supplied `hop.tokenOut` metadata as authoritative without binding it to the actual leg tokens.

- The Router pulls only `amountIn` of `tokenIn` from the caller (here WETH, `1e12` wei).
- The attacker supplies a `Route` whose hop metadata is `tokenIn = WETH`, `tokenOut = WETH`, while the leg is a real Uniswap V2 WETH/USDC swap (`pool = 0x88A43bbDF9D098eEC7bCEda4e2494615dfD9bB9C`, `kind = 0`, `fee = 30`, `zeroForOne = true`, `amountIn = 1e12`) so the Router actually swaps its input WETH to ~1,537 raw USDC.
- After the leg, the Router measures `IERC20(tokenOut).balanceOf(address(this))` = `IERC20(WETH).balanceOf(address(this))` = **76,749,516,707,846 wei** (the entire preexisting WETH balance), and transfers that amount to `recipient` (attacker).
- Because `minOut` is checked against this inflated `totalReceived`, `userMinOut = 0` passes; `deadline = block.timestamp` passes; there is no role, no signature, no callback, no oracle and no capital lockup.
- The swapped ~1,537 raw USDC stays stranded in the Router (not valued); the attacker's net is the preexisting WETH minus the `1e12` wei WETH input.
- The same `totalReceived` pattern exists in the current V1 Router family (code size 14,624 B) on all five chains, but those Routers currently hold zero valuable tokens (Ethereum has only a `hashgames` spam token `1e29` with no pairs; Robinhood holds `2e18` of a `DropERC20`-clone pretending to be USDG `0x2CE3E396E069Ac9FA62046F423267072E06E77af` with no price/pairs). A Robinhood `eth_call` with state override on the current Router confirmed the pattern would deliver `1.99468056e18` of that fake token to the caller (block 145432773), priced at $0.

## 3. Path / exploit steps (pinned Base block 74512823)

1. Wrap `1e12` wei ETH into WETH (`IWETH.deposit{value: 1e12}()`), approve the legacy Router `0xc08Dd989…` for WETH.
2. Build one leg: `pool = 0x88A43bbDF9D098eEC7bCEda4e2494615dfD9bB9C` (Base V2 WETH/USDC pair), `kind = 0`, `fee = 30`, `zeroForOne = true`, `stable = false`, `amountIn = 1e12`.
3. Build one hop with metadata `tokenIn = WETH`, `tokenOut = WETH`; wrap it in a `Route` with `userMinOut = 0`, `recipient = attacker`, `deadline = block.timestamp`.
4. Call `swapExactIn(route, 1e12, 0, attacker, block.timestamp)` from the attacker EOA.
5. Receive `76,749,516,707,846` wei WETH (net `+75,749,516,707,846` wei vs the `1e12` input). Repeat not needed; the Router's WETH is zeroed. The router keeps the ~1,537 raw USDC leg output (attacker can also sweep other token balances if any exist, via the same metadata trick).

## 4. Before/after state (Base block 74512823, deployed bytecode fork)

From `poc_legacy_router_drain_base.log`:

```
chainid: 8453
fork block: 74512823
VERSION: 1.0.0
admin: 0x5f599f13cb760A9ee3d2DA9dAB1083Db6dF3e4c8
treasury1: 0x921B9Edb035379F7D81c8b77A3647AeB1Ad20BCe
treasury2: 0x56ac837BFea66Aa52CC5ed65cc8393046e54A610
router WETH before: 76749516707846
treasury1 WETH before: 100831202521395
treasury2 WETH before: 30305925987257
out: 76749516707846
attacker WETH before swap: 1000000000000
attacker WETH after: 76749516707846
attacker WETH delta: 75749516707846
attacker net WETH profit vs ETH wrapped: 75749516707846
router WETH after: 0
treasury1 WETH after: 100831202521395
treasury2 WETH after: 30305925987257
router USDC stranded: 1537
gas: 418,394
```

| Account / contract | WETH before | WETH after | Delta |
|---|---:|---:|---:|
| Legacy Router `0xc08Dd989…` | 76,749,516,707,846 wei | 0 | −76,749,516,707,846 |
| Attacker (after wrapping 1e12 wei) | 1,000,000,000,000 wei | 76,749,516,707,846 wei | +75,749,516,707,846 net |
| Treasury1 `0x921B9Edb…` | 100,831,202,521,395 wei | 100,831,202,521,395 wei | 0 |
| Treasury2 `0x56ac837B…` | 30,305,925,987,257 wei | 30,305,925,987,257 wei | 0 |
| USDC stranded in Router | — | 1,537 raw | untouched by PoC |

Comparator behaviour (`OldRouterDrain.t.sol`, 3/3 PASS): `0x365e2Efc…` keeps 48,639,947,465,180 wei WETH and `0xa0b5728E…` keeps 48,639,785,940,861 wei WETH after a normal WETH→USDC→WETH round trip; only `0xc08Dd989…` pays out the preexisting balance. Current-family holdings are zero priced value (Base/Optimism/Arbitrum zero; Ethereum only 1e29 hashgames spam with no pair; Robinhood 2e18 fake USDG with no price/pair).

## 5. Economics

- **Capital required:** `1e12` wei WETH input (~$0.00155 at $1,548.73/ETH), returned in the same transaction together with the swept WETH. No flash loan, no approval from any victim, no role.
- **Gross value:** `75,749,516,707,846` wei WETH × $1,548.73/ETH = **$0.1173**.
- **Gas:** Base 418,394 gas × 6,000,000 wei/gas = 0.00000251 ETH ≈ **$0.0039**, plus ≈$0.0000013 L1 data fee. Total ≈ **$0.0039**.
- **Net:** **≈$0.113** (result `net_usd: 0.11`), positive after gas, slippage (the 1e12 WETH leg is negligible against the deep V2 WETH/USDC pool), and capital lockup.
- **Gate:** none for the sweep — public function, no role, no oracle, no timing window (deadline = now), atomic single transaction. The only practical risk is mempool competition/front-running of the same public sweep; value is tiny (dust-scale), comparable to the wave-29 Bebop settlement sweep precedent.
- **Latent family exposure:** any valuable ERC-20 sent to the current V1 Routers (Base/Ethereum/Optimism/Arbitrum/Robinhood) would be sweepable by the same `totalReceived` pattern; current balances are zero/spam/fake so no current USD is counted there.

## 6. Risks / caveats

- The vulnerable legacy Router source is unverified on BaseScan, but the Foundry fork executes the deployed 10,410-byte runtime bytecode directly (no model/reimplementation), with selectors matching the V1 Router ABI (`0x36457c51 swapExactIn`, `0xc4b9f64f` 7702, `0xe1192384` permit2, `0x91dd7346 unlockCallback`, admin/treasury getters) and config (`VERSION 1.0.0`, admin/treasuries) verified on-chain.
- Value is very small (~$0.11 net) and can be zeroed by any permissionless sweeper before execution; this does not change the bug or the proof.
- Legacy staking/vesting hold 293M old BZPX with no DEX market/price (USD ≈ 0); old BZPX `0x23113e…` has no liquidity. The new official BZPX (`0x2a05f6…`) is a launchpad token and not part of the vulnerable Router value.
- Robinhood Router's 2e18 "USDG" is a `DropERC20`-clone with no price or pairs, excluded from USD value; the `eth_call` state-override result proves the path only.
- Legacy comparator routers `0x365e…`/`0xa0b5…` hold ~48.64e12 wei WETH each but their swap path uses delta accounting (tested), so no unprivileged sweep was proven there.
- No mainnet broadcasts were made; all tests forked read-only.

## 7. Falsifier

On Base at/after block 74512823: (a) `0xc08Dd989c974e25185907A81394c8a4EE66b195C` WETH balance is 0 (or already swept), or (b) `swapExactIn` with route `tokenIn=WETH`, `tokenOut=WETH`, V2 WETH/USDC leg `zeroForOne=true`, `amountIn=1e12` either reverts or does not transfer the preexisting `76,749,516,707,846` wei WETH balance to `recipient` / leaves Router WETH > 0 (e.g., patched to measure `tokenOut` delta from a pre-swap baseline). Current fork log shows balance before `76749516707846`, after `0`, attacker receives full balance.

## 8. Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_29/work/blazephoenix/fuzz
forge test --match-path test/LegacyRouterDrain.t.sol -vv
forge test --match-path test/LegacyRouterDrainFuzz.t.sol --fuzz-runs 1000 -vv
forge test --match-path test/OldRouterDrain.t.sol -vv
```

The fork tests execute Base deployed bytecode at block 74512823 (`base.publicnode.com`); the deterministic drain test logs the exact before/after balances above (gas 418,394), and the 1,000-run fuzz confirms for `amountIn ∈ [1e10, 1e12]` wei that the Router ends at 0 WETH and the attacker receives the entire preexisting `76,749,516,707,846` wei WETH. Inputs below ~`6.5e8` wei revert with `RouterE(8)` because the V2 leg produces zero USDC output (documented bound). Robinhood current-Router path evidence is in `evidence/robinhood_router_sweep_call_v2.json`.
