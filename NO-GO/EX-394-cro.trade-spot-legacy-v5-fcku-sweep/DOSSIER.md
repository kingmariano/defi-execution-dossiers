# cro.trade Spot — legacy CroTradeRouter v5 missing zero-amount guard lets anyone sweep 115,000 FCKU and sell it for CRO (EXTRACTABLE / HIGH)

- **Target:** cro.trade Spot (`cro.trade-spot`), queue/audit rank 2715, wave 55 agent 9, category Trading App / track `services-tools`, DefiLlama id 8869 (parent `parent#cro-trade`, module `dummy.js`, address null, TVL 0). On-chain discovery found 24 live Cronos router/factory/helper contracts plus EIP-1167 clone-account families.
- **Bug class:** Unprivileged public entry point + missing zero-value guard + balance-based (not delta-based) accounting (`U-03`, `U-04`, `U-05`, `U-08`, `U-09`, `U-10`; `SVC-08` trading-app execution).
- **Chain / pinned block:** Cronos mainnet (chain id 25), block `114610937`.
- **Primary vulnerable contract:** legacy `CroTradeRouterV5` at `0xA68Eb1E3F93bD340205a3E1e03E2a34857219E22` (runtime 23,922 B, codehash `0xc5e5873669a76d402d092673175d09196649a11a6f0691f0d9cfd798dc7a466e`; owner `0xE57653C10A1c044403e4863eb16F4bD7A255382D`; `paused()` false; exact source verified via Sourcify).
- **Extracted asset:** `FCKU` token `0x709ad1B16f020Bb49688Ba76AB768875CEdba4b9` (2.5% transfer tax). Router balance at pinned block: `115,000,000,000,000,000,000,000` wei = 115,000 FCKU. Attacker sells the post-tax 112,125 FCKU through WolfStreet router `0xe1412941248833B538dF80810D68583B7e27f74C`, receiving `2,654,290,379,347,001,987` wei CRO gross (`2.654290379347001987 CRO`).

## Root cause and path
`CroTradeRouterV5.swapExactTokensForTokens(address tokenIn, address tokenOut, uint256 amountIn, uint256 amountOutMin, address[] path, address dexRouter, uint256 deadline)` accepts an arbitrary `dexRouter` and lacks an `amountIn > 0` check. It computes the swap amount from the router's **actual token balance** (`actualBalance = IERC20(tokenIn).balanceOf(address(this))`) instead of a balance delta or the caller-supplied `amountIn`. It then max-approves `path[0]` to `dexRouter` and calls the `dexRouter` callback. With `path = [FCKU, FCKU]` and caller-supplied `amountIn = 0`, the legacy router computes `actualBalance = FCKU.balanceOf(router)` (115,000 FCKU at the pinned block), approves the attacker's contract (`dexRouter`) for `type(uint256).max`, and invokes its `swapExactTokensForTokensSupportingFeeOnTransferTokens` callback using that actual balance as the swap amount. The attacker callback executes `FCKU.transferFrom(msg.sender, address(this), amountIn)`, pulling the router's full 115,000 FCKU balance into the attacker contract. The attacker contract then approves WolfStreet and calls `sellTokens(FCKU, 112125e18, 0)`.

The atomic exploit sequence is:
1. Deploy `CroTradeLegacyExploit` contract (or use any attacker contract with the exact callback selector) from an ordinary EOA. No role, allowlist, signature, oracle, flash loan or capital beyond gas is needed.
2. Call `swapExactTokensForTokens(FCKU, FCKU, 0, 0, [FCKU, FCKU], address(exploitContract), deadline)` on legacy V5.
3. Legacy V5 max-approves `exploitContract` for FCKU, invokes the attacker callback, and the callback pulls the router's full FCKU balance (`115,000 FCKU`) into the attacker contract. The 2.5% token tax leaves `112,125 FCKU` received.
4. Call WolfStreet router `0xe141...` `sellTokens(FCKU, 112125e18, 0)`; WolfStreet transfers `2,654,290,379,347,001,987` wei CRO to the attacker contract.
5. Forward all CRO to the attacker EOA.

Direct EOA call path is not used: the legacy router requires `dexRouter` to have code (`call to non-contract address`), so the attacker contract callback is the minimal wrapper. An EOA cannot be the `dexRouter`; this is a control, not a blocker.

## Before / after state (pinned-block fork)
- Cronos block `114610937`, deployed bytecode (`--fork-url https://rpc.cro.trade --fork-block-number 114610937`).
- V5 router FCKU balance: before `115000000000000000000000`, after `0`.
- Attacker contract FCKU received after tax: `112125000000000000000000`.
- Attacker CRO gross gain: `2654290379347001987` wei.
- `paused()` on V5: `false`; owner EOA `0xE57653C10A1c044403e4863eb16F4bD7A255382D` does not need to act.
- Other legacy router dust: `CroTradeRouterV6c` `0x07a383E7833B15d9B1f8bab808255B02bB5A8116` holds 960 BTB (10% tax; Wolf sale ~`0.0198 CRO` gross, below incremental gas, so **non-realizable** as a separate positive). `TgBotRouter` `0x28d373d407acd655bc1e2922bc4a299ef6f70f0b` holds 1 wei MCGA. `CronusBurner` and all other routers/target contracts hold no positive ERC-20 value beyond tiny dust. All target token balances were checked via Blockscout `/api/v2/address/{addr}/token-balances` at the pinned snapshot; the V5 FCKU balance is the only economically realizable extraction.

## Economics (net positive)
- Gross CRO: `2.654290379347001987 CRO`.
- Gas measured by `gasleft` deltas in the PoC: deployment `768,494` + exploit `322,152` = `1,090,646` gas. Adding intrinsic/initcode headroom, use conservative `~1,200,000` gas total. At the pinned-block gas price `378.75 gwei`, gas cost is `1,200,000 × 378.75e9 = 454,500,000,000,000,000 wei = 0.4545 CRO`. Even at measured `1,090,646` gas the cost is `0.4131 CRO`.
- Conservative net: `2.654290379347001987 − 0.4545 = 2.19979 CRO` ≈ **$0.0692** at CRO `$0.03148` (gross ≈ $0.08356). Using measured gas: ~`2.2412 CRO` ≈ $0.0706.
- No flash loan fee, capital lockup, bridge, slippage beyond the token transfer tax, or privileged timing gate. The gate is gas-only and the call is permissionless; mining/ordering can be public.

## Proof of concept and reproduction
- Harness source: `research/campaigns/remaining-defi-categories/waves/wave_55/work/cro.trade-spot/poc/src/CroTradeLegacyExploit.sol`; test `.../poc/test/ExploitLegacyFinal.t.sol`.
- Exact reproduction command:
  ```
  cd research/campaigns/remaining-defi-categories/waves/wave_55/work/cro.trade-spot/poc
  forge test --fork-url https://rpc.cro.trade --fork-block-number 114610937 --match-test testFinalExploit -vv
  ```
  Result: `[PASS] testFinalExploit() (gas: 1067309)` with logs `router FCKU before: 115000000000000000000000`, `router FCKU after: 0`, `attacker CRO gross gain: 2654290379347001987`, `deploy gas (gasleft delta): 768494`, `exploit gas (gasleft delta): 322152`.
- Fuzz: `.../poc/test/ExploitFuzz.t.sol` `testFuzz_exploitAlwaysProfitable` 1000 runs at block `114610937`: `[PASS] ... (runs: 1000)`; asserts constant CRO gain and V5 FCKU balance `0` after exploit for arbitrary actor seed and deadline offset. Logs stored at `.../work/cro.trade-spot/evidence/poc.log` and `.../evidence/fuzz.log`.
- Evidence summary: `.../evidence/pinned_state.json`; deployment/source recon: `.../recon/deployments_summary.json`, `.../recon/verified/`, `.../recon/sourcify/`, `.../recon/owner_txs/all.json`, `.../recon/explorer/`.

## Address discovery and lineage
- Branch `full`, status `complete`, chains `cronos` only. Sources: DefiLlama protocol id 8869 and `dimension-adapters/dexs/cro-trade/index.ts`; cro.trade frontend (1,686 asset URLs, main bundle 1,334,236 B + 138 chunks 3.3 MB scanned for addresses/manifests); Cronos RPC `rpc.cro.trade`, publicnode, `evm.cronos.org`; explorer.cronos.com; Blockscout token balances/transactions; Sourcify exact sources for V10/V9? (verified: `0xc3e7...` V10, `0xf19a...` FoT V4, `0x76a9...` V4, `0xa68e...` V5, `0x6467...` factory, `0x7896...` burner, `0x04b1...` delegate); Heimdall decompilation for unverified legacy/helpers.
- 24 target/related deployments enumerated in `addresses/cro.trade-spot.json`: routers V2/V3-FoT/V4/V5/V6c/V7/V9/V10, FoT V4, PackLPRouter, PuushSellRouter, UniversalDexTrader, TradingVaultV4, TgBotRouter, V3Pro/V3ProV2, two account factories + implementations, CronusBurner, delegate implementations. Full deployer/factory/codehash-cluster lineage is recorded in `addresses/cro.trade-spot.json` and the result JSON `address_discovery.lineage`.
- Deployers: `0x814cac654676a311deb2e15aea8bb394cb4966a5` (core routers/factories/delegates; EIP-7702 delegation to `0x04b1...`), `0xb3a2470c7e65d8b581919ad52ea596cb9437767a` (legacy routers/helpers), `0x1e5774ed7c47803b0080d245c492e3e6a98a9278` (CronusBurner), deterministic CREATE2 proxy `0x4e59b44847b379578588920cA78FbF26c0B4956C` (Puush router). Factories `0x6467...` and `0x35fb...` create EIP-1167 clone accounts sharing their implementation code hashes. No unlisted value-holding cluster was found; whitelisted third-party DEX routers/targets (Obsidian, SmartRouter, MM Finance, VVS, WolfStreet, etc.) are external and not target-owned.

## Risks, limits and fix
- The extraction is currently small in USD terms (~$0.07 net) but is a real permissionless principal-loss bug in a live legacy router: any future user/token balance sent to `0xA68e...` is similarly swept. The attacker contract and transaction are public and capital-free beyond gas; no private key or admin action is required.
- The V5 bug is in legacy code using `balanceOf(this)` accounting and arbitrary `dexRouter`; it should not be confused with modern V9/V10 routers, which were checked and whose whitelists/targets are handled differently.
- Secondary BTB dust on V6c is noted but not claimed as an EX: gross ~0.0198 CRO is below extra gas, so it is non-realizable; TgBot/Burner balances are dust/no positive.
- **Fix:** require `amountIn > 0`; use `balanceBefore`/`balanceAfter` deltas rather than `balanceOf(this)`; whitelist/validate `dexRouter` and `path` against approved routers/tokens; disable/pause legacy routers with residual balances; rescue any remaining router-held tokens to the treasury.
