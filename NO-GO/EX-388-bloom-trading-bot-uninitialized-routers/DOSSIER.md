# Bloom Trading Bot — uninitialized router ownership takeover drains router fee balances (EXTRACTABLE / HIGH)

- **Target:** Bloom Trading Bot (`bloom-trading-bot`), queue/audit rank 2674, wave 54 agent 13, category Telegram Bot / track services-tools. DefiLlama id 5806 (module dummy.js, address null) understates the live surface; on-chain discovery found 305 EVM contracts created by 4 Bloom deployer EOAs across 8 EVM chains plus the Solana Bloom Router program `b1oomGGqPKGD6errbyfbVMBuzSC8WtAAYo8MwNafWW1`.
- **Bug class:** Uninitialized contract / public initializer + unguarded ownership takeover (`U-01`, `U-07`, `U-12`, `SVC-01`; bond: unprivileged external actor obtains owner role and calls `withdrawFees`).
- **Root cause:** Many Bloom router deployments (direct contracts, not EIP-1967 proxies) were deployed with an OpenZeppelin-style initializer but **never initialized**. On 71 of them `owner()` returns `address(0)` and an unguarded public initializer is callable by anyone:
  - 44 old-style routers expose `initialize()` (selector `0x8129fc1c`), which emits `OwnershipTransferred(0, msg.sender)` and `Initialized(1)` and sets owner to the caller.
  - 27 newer-style routers expose `initialize(address,address,address)` (selector `0xc0c53b8b`); callable by anyone and sets storage owner to arg0 / caller-provided owner.
  - After initialization the attacker is `owner`; the existing owner-gated `withdrawFees(address token, uint256 amount)` (selector `0xad3b1b47`) transfers the router's native balance (EOA receive path) or ERC-20 balance to `msg.sender`.

## Affected contracts (71 publicly initializable owner-zero routers, proven on forks)

| Chain | Init style | Count | Native balance sum (wei) | Example addresses |
|---|---|---:|---:|---|
| base | old init() + new init(3) | 21 | 26583888325246 | `0x2e8759e33116b0f101390ddd3d8ce9f6b0817db2`, `0x284808b823e61a399fec52e1ba71d9afb1905150`, `0x6744372915df93762dc02210f28dab6d4731bd95`, `0x62a939465a0a4e5357b6a184fdd636ae1d65e755` |
| bsc | old init() + new init(3) | 31 | 23896807618394 | `0x2e6a71eabb0c5258ea32af54c8777ad76805b729`, `0x6a70a077396799cfcef957eb6a19297beaa18da4`, `0xe8ec25d5e41c396861f5533d3731ca01b5471642`, `0x96e01ebd181c8f2ff381b2d9d4ee41dc96e1491c` |
| ethereum | old init() + new init(3) | 10 | 0 | `0x8f2d511be49919722358d3217a0775e54b1368fb`, `0xca1258573252a36d57faebd269f3bc825df22241`, `0xa696568862618e3a6f8b6f61c8d4afccf3226c3d`, `0x6e2afadde0ceb05aaef3fbc7262a21bf59137f99` |
| ink | new init(3) | 3 | 0 | `0x0cf7e42584a30365c83306ad5a974b6c97f07871`, `0xcca12f71a96c2abf9772b785be0419de0144ef26` |
| robinhood | new init(3) | 6 | 0 | `0xede5e3be58338ed93ddab26719d3461510c5e98e`, `0x2d0792e25b4f8e0a29882f44cd4e4f332171e8f8` |

All 71 addresses with balances and selectors are listed in `waves/wave_54/work/bloom-trading-bot/evidence/owner_zero_analysis.json`; 93 owner-zero router contracts total were observed (the other 22 have no known initializer selector and hold 0 native balance). The 93 include **21 of the 89 EVM routers in DefiLlama `fees/bloom.ts`** (all 21 are among the 71 initializable) and 50 additional deployer-created historical/implementation routers found by the mandatory lineage sweep. The extra value-holding Robinhood router `0xda4522a59f45bb263a4942a309b1aa3cd4b8f8f8` (0.00356101 ETH) has owner `0x51fd7131...` and is **not** affected; its non-owner `withdrawFees` reverts.

Primary practical target (highest current balance): Base `0xfbeb201ae6d1333bdca51d98a7444fb696269fdd` — owner `0x0000...0000`, balance `23,583,888,325,246 wei` (`0.000023583888325246 ETH`).

## Exploit path
1. Attacker calls `initialize()` (old-style) or `initialize(attacker, attacker, attacker)` (new-style) on any owner-zero router from an ordinary EOA. No signature, role, fee or capital is required. Contract sets `owner = attacker` (old-style also emits `Initialized(1)`).
2. Attacker calls `withdrawFees(address(0), <router native balance>)`. The function checks `msg.sender == owner` (passes) and sends the requested ETH/BNB/ARC/etc amount to `msg.sender`.
3. Optionally repeat for ERC-20 balances via `withdrawFees(token, amount)` (current ERC-20 dust: `488,149,739,395 wei` WETH on Base router `0xdd93c422bcc8b363e2510ef01030050d845b0fd5`).
4. Ownership also gives the attacker control of router admin functions (`toggleContract` pause, `BLOXROUTE_TIP`/tip receiver setter on old/new implementations, `transferOwnership`, `renounceOwnership`), enabling future tip/fee capture if those historical routers were ever routed again.

## Before / after state (pinned-block fork tests)
- Base fork block 76707940: `0xfbeb...` owner before `0x0000...0000`, balance `23,583,888,325,246 wei`; after attacker `initialize()` owner = attacker (`0x0000...1337` in test), attacker then `withdrawFees(0, 23583888325246)` → router balance `0`, attacker balance increases by exactly `23,583,888,325,246 wei`.
- Base fork block 76711226: sweep of all 16 Base old-style init routers passes; total drained = `26,583,888,325,246 wei` native.
- BSC fork block 142142531: sweep of 31 BSC owner-zero routers (22 old-style + 9 new-style) passes; total drained = `23,896,807,618,394 wei` native (BNB).
- Ethereum fork block 26734749: 10 Ethereum owner-zero routers (6 old-style + 4 new-style) initialize to attacker; balances 0.
- Robinhood fork block 148950830: 8 owner-zero routers (6 new-style + 2 no known init) initialize/drain check passes (balance 0). Arc block 38878967 (10 no known init), HyperEVM block 55179941 (9 routers incl 5 owner-zero no known init), Ink block 65034404 (3 new-style) sweeps pass.
- Total current extractable: native `50,480,695,943,640 wei` (Base `26,583,888,325,246 wei` + BSC `23,896,807,618,394 wei`) + WETH `488,149,739,395 wei` on Base.

## Economics (positive net after gas)
- Rates used: ETH `$1556.91`, BNB `$461.36` (DefiLlama coins API at 2026-12-29). Gross USD = Base `0.000026583888325246 ETH × $1556.91 = $0.04139` + BSC `0.000023896807618394 BNB × $461.36 = $0.01102` + WETH `0.000000488149739395 × $1556.91 = $0.00076` = **`$0.0532`**.
- Gas: fork traces use 76,580 gas for `initialize()` and 36,502 gas for `withdrawFees()` (113,082 total per router). Base at 0.006 gwei = `0.000000678492 ETH` (~`$0.0011`) plus small L1 data fee; BSC at 0.05 gwei = `0.000005654100 BNB` (~`$0.0026`). Estimated gas total ~`$0.0037`; **net ≈ `$0.0495`** (dominant single Base router `0xfbeb...`: gross `$0.0367`, gas ~$0.0011, net ~$0.0356). No flash loan, capital lockup, slippage or bridge required.
- Severity is **LOW** by USD magnitude but the path is a real unprivileged ownership takeover + positive-net extraction; reported EXTRACTABLE per campaign rule ("positive-net secondary finding must be promoted to EXTRACTABLE or shown non-realizable").

## Proof of Concept / reproduction
- Harness: `waves/wave_54/work/bloom-trading-bot/fuzz/test/BloomAudit.t.sol` (6 tests: Base/BSC/ETH takeover, new-style initialize, new-proxy guards, withdraw edges) and `fuzz/test/OwnerZeroSweep.t.sol` (7 chain sweep tests over all 93 owner-zero routers) and `fuzz/test/BloomFuzz.t.sol` (`testFuzz_WithdrawAtMostBalance`, 1000 runs).
- CI runs: GitHub Actions `52483442265` (`poc2`, 13 fork tests) and `52484670831` (`fuzz`, 14 tests incl `testFuzz_WithdrawAtMostBalance` 1000 runs); latest artifacts `waves/wave_54/work/bloom-trading-bot/ci-artifacts/run-52484670831/`; log `.../ci-run-fuzz.log`: `14 tests passed, 0 failed`, fuzz `runs: 1000`. Repro command: `cd fuzz && BASE_RPC=https://base-rpc.publicnode.com BSC_RPC=https://bsc-rpc.publicnode.com ETH_RPC=https://ethereum-rpc.publicnode.com ETHEREUM_RPC=https://ethereum-rpc.publicnode.com ROBINHOOD_RPC=https://robinhood.drpc.org ARC_RPC=https://rpc.mainnet.arc.io INK_RPC=https://rpc-gel.inkonchain.com HYPEREVM_RPC=https://rpc.hyperliquid.xyz/evm forge test -vv`.
- Guard/negative controls in same suite pass: initialized new proxy `initialize(3)` reverts `INIT`, `upgradeTo` reverts `NOT_ADMIN`, non-owner `withdrawFees` reverts `OWNER`, `uniswapV3SwapCallback` and `unlockCallback` from non-pool revert; non-owner `withdrawFees` on owner-set routers reverts.

## Risks, limits and context
- Current on-chain drain is tiny dust (`~$0.053` gross); the material risk is ownership/control takeover of 71 live historical router contracts, including future admin actions (pause, tip receiver, ownership) and any accidental/donated tokens or future fees sent to them. If any of these routers is still approved by users or re-used, owner control is sensitive; no direct user-principal drain path was found in the router implementations (swap callbacks pay pools from router balance; swap payer binding uses msg.sender/transient storage; proxy admin functions gated).
- Off-chain incident context (not part of the contract PoC): on 2026-10-26 Bloom suffered a third-party-module RCE wallet drain (~9,408 SOL / ~$947k–$953k across 48–49 Solana wallets, refunded per Bloom); DefiLlama classifies it Frontend & Infrastructure / Supply Chain Attack. The Solana program `b1oom...` is upgradeable by authority `b1oomXDWMeH1CUXeDqcFNRziEg49zuxhZRk4U27mwzi` and has no verified source/IDL; bot wallet key custody is off-chain and remains an explicitly recorded trust boundary (not claimed safe). The on-chain finding above is independent and proven by fork tests.
- Address discovery: 305 deployer-created EVM contracts across Ethereum/BSC/Base/HyperEVM/Robinhood/Arc/Monad/Ink; 4 deployer EOAs; 245 runtime code-hash clusters; Base/Ethereum explorer-verified creations and deterministic CREATE address match; cross-RPC code hashes agree for representative routers (Ethereum cross-checked via cloudflare-eth agreeing with publicnode; 1rpc empty/lamarpc 403 recorded); Solana program verified on two RPCs at slot 487332307 (identical account/ProgramData SHA-256).
- Fix: call `initialize()` on every deployed router immediately after deployment (constructor or deployment script), or use constructor-set owner/immutable init in future deployments; renounce/transfer remaining owner-zero routers after sweeping dust; verify initialization in deployment tests.
