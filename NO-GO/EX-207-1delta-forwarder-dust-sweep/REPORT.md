# EX-207 — 1delta — Taiko / Mantle

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T21:56:18Z (Taiko block 15,752,276; Mantle block 105,009,533)
**Dossier:** `extractables/executable_now/EX-207-1delta-forwarder-dust-sweep.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

1delta's legacy and current `CallForwarder` contracts expose a permissionless `deltaForwardCompose(bytes)` (`0x6a0c90ff`) op stream whose `TRANSFERS -> SWEEP` branch (`0x40/0x01`) transfers the forwarder's entire native or ERC20 balance to any caller-supplied receiver. The bug is live, unguarded, and freshly fork-proven at Taiko block 15,752,276 and Mantle block 105,009,533; all eight balance positions and both code hashes match the dossier. The extractable value is dust: gross **$0.970** at the conservative live iZiSwap M-BTC pool price ($29,185; the DefiLlama mark is $66,113 and gives **$1.625** gross), on-chain net after fresh gas **$0.9365** (or **$1.591** at the mark), and all-in from the ETH treasury about **$0.756** after canonical bridge gas. It is one-shot, below the **$5** GO floor, and no flashloan or capital is needed. **NO-GO / no_go.**

## 1. Dossier re-derivation against live state

- **Protocol / chains:** 1delta `CallForwarder` family on Taiko Alethia (chain id 167000) and Mantle (chain id 5000); also deployed on Ethereum, Optimism, Arbitrum, Polygon and other EVM chains.
- **Contracts:** legacy `0xfCa1154C643C32638AEe9a43eeE7f377f515c801` — 4,237 byte runtime, keccak `fe64aeac99c67c4a5d15d96c532f93df0d20c39430c615dbb07dc672269294f4`; current `0xfCa11b85ac641f1ba215259566d579A45519e506` — 6,548 byte runtime, keccak `7cd800da1ec94661d428ac03b57f25e6f089083b50e7babe22b58a0e774d401e`. Both are immutable non-proxy code; selector `0x6a0c90ff` is present and reachable with no owner/role check.
- **Fresh pins:** Taiko block **15,752,276**, hash `0xb00065c41c0da5c4e9050e03bf97d80ec0ba0c47ce39d4e4076850a057be80dc`, timestamp 1798149377 (2026-12-24T21:56:17Z); Mantle block **105,009,533**, hash `0x69c02e0bfb3e53076c9175f2b542b3870ca252e2e0ac037eaaf10c74ffe90fbe`, timestamp 1798149378 (2026-12-24T21:56:18Z). Raw reads saved in `evidence/live_reads.json`.
- **Bug path re-derived from bytecode and live call:** `[0x40][0x01][asset20][receiver20][config=0x00][amount uint128=0]` sweeps `selfbalance()` / `asset.balanceOf(forwarder)` to `receiver` with `callerAddress = msg.sender`. At both fresh pins `eth_call` returns `0x` success; `estimateGas` is 137,244 (Taiko old), 64,132 (Mantle old), 162,545 (Mantle new); wrong selector `0xdeadbeef` reverts on both chains. A fresh Foundry fork test (`evidence/fork_fresh.log`) executes the real calls, measures 139,337 / 71,732 / 170,138 gas and asserts exact receiver deltas and zero residual forwarder balances, plus the bad-selector negative control.
- **Dossier reconciliation:** block numbers advanced (+31,674 Taiko, +31,717 Mantle), but code hashes and all eight balances are byte-identical at the fresh pins. Dossier M-BTC mark $47,124.10 is stale; live DefiLlama mark is $66,112.81 while the only iZiSwap pool (`0x79a9ea667437e457d3b1deee2bce272a3263f910`) has a pool price of $29,185.02, reserve ~$827.89 and $0 24h volume. Dossier also omitted the Mantle L1 data fee and bridge funding/repatriation; both are quantified below. Dossier gross $1.2842 / net $1.2518 becomes **$0.9700 / $0.9365** conservative (or **$1.6245 / $1.5911** at the current DefiLlama M-BTC mark).

| Claim | Dossier | Fresh live at 2026-12-24T21:56Z | Difference |
|---|---|---|---|
| Taiko / Mantle block | 15,720,602 / 104,977,816 | 15,752,276 / 105,009,533 | advanced; state unchanged |
| Taiko old balances | 173,915 USDC; 42,188,298,021,007 WETH; 17,724,832,930,207 M-BTC | identical | match |
| Mantle oldMNT/USDT + new WETH/cmETH/sUSDe | 0.4 MNT; 107,075 USDT; 11,504,752,344,717 WETH; 4,529,655,789,133 cmETH; 1,311,851,559,205,904 sUSDe | identical | match |
| Codehash old / new | `fe64aeac...94f4` / `7cd800da...401e` | identical both chains | match |
| M-BTC price / exit | $47,124.10 mark | DefiLlama $66,112.81; live iZiSwap pool price $29,185.02, reserve $827.89, 0 volume | dossier used stale mark; both marks still <$5 total |
| Gross / on-chain net | $1.284232 / $1.25180 | $0.970008 / $0.936512 conservative ($1.624546 / $1.591051 at mark) | -$0.314 / -$0.315 (mark: +$0.340) |
| Gas | $0.03243 | $0.033495 incl. Mantle L1 fee | +$0.00107 |
| All-in from ETH treasury | omitted | ~$0.7565 conservative / ~$1.411 mark after ~$0.18 bridge estimate | dossier omitted bridge |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH -> Taiko:** canonical Taiko L1 bridge `0xd60247c6848B7Ca29eDdF63AA924E53dB6Ddd8EC` (170-byte proxy code live) -> L2 bridge `0x1670000000000000000000000000000000000001` (170-byte proxy code live). ETH is Taiko's native gas token. Cost is L1 gas (~150k gas at live 0.0868 gwei = $0.02) plus L2 claim gas (<$0.001); typical delivery minutes. Fallback: CEX withdrawal to Taiko or third-party bridge (Relay quote API key-gated; no live quote captured).
- **Taiko -> ETH:** L2 bridge `sendMessage` then L1 `processMessage` with MPT proof; proving target 4 h, typical finalized lag 30-40 min; fixed L1 claim gas ~$0.02. Failed messages cannot be recalled and must be retried.
- **ETH -> Mantle:** canonical Mantle L1StandardBridge `0x95fC37A27a2f68e3A647CDc081F0A89bb47c3012` (1,909 bytes code live) -> L2 StandardBridge `0x4200000000000000000000000000000000000010` (2,055 bytes) / CrossDomainMessenger `0x...0007` (2,055 bytes). Mantle gas token is MNT; deposit MNT (L1 MNT `0x3c3a81e81dc49A522A592e7622A7E711c06bf354`) or bridge ETH and swap to MNT. Deposit ~2-12 min; L1 deposit gas ~$0.02.
- **Mantle -> ETH:** canonical L2StandardBridge withdrawal + L1 prove/finalize with **~7-day challenge lock**; L1 finalize ~600k gas at current 0.0868 gwei ~= $0.08. A fast third-party bridge quote is UNVERIFIED (Relay key-gated, Across unsupported, deBridge 404) and would exceed the ~$0.21 Mantle gross.
- **Gas-token acquisition:** Taiko requires ETH (available from bridge); Mantle requires ~0.0113 MNT ($0.0022) from bridged MNT/ETH swap. Canonical round-trip bridge gas estimate ~$0.18 conservative; all-in net from an ETH treasury is ~$0.7565 (conservative) / ~$1.411 (mark) because fixed bridge/claim costs dominate dust. Fast bridges make it negative. Details: `evidence/bridge_routes.json`.

## 3. Private mempool / front-running

- **Routes:** no verified general private relay exists on Taiko or Mantle at this pin. Flashbots Protect and MEV Blocker are Ethereum-mainnet; Relay quote API is key-gated; Taiko runs a based/sequencer preconfirmation model and Mantle a centralized sequencer. Submission is one atomic transaction directly to the chain's sequencer RPC (private/preferred RPC if available), with fresh preflight immediately before send.
- **Copycat analysis:** the sweep pays the caller-specified receiver in one atomic call. A copycat cannot redirect our transaction; it can only land its own sweep first. There are no approvals or positions to revoke. Worst case is gas loss (~$0.0335 on-chain; ~$0.18-0.20 all-in with bridge setup). Because value is dust, private ordering has no economic benefit.

## 4. Flashloan feasibility

All hypotheses were tested with fresh numbers:

1. **Atomic flashloan of the required asset:** **unnecessary** — the exploit needs **zero** principal. The forwarder already holds the tokens; the caller supplies only gas: Taiko 139,337 gas × 144,000,000 wei = 0.000020064528 ETH = **$0.031058**; Mantle 241,870 gas × 50,000,100,000 wei = 0.012093524187 MNT = **$0.002400** plus L1 data fee 23,680,912,699 wei via `GasPriceOracle.getL1Fee` (~$0.000005-0.000037). There is no debt or repayment. Fresh lender checks: canonical Aave V3 Pool `0x87870Bca3F3fD6335C3F4ce8392D69350B4fa4E2` has code length 0 on Taiko and Mantle; Uniswap V3 factory `0x1F98431c8aD98523631AE4a59f267346ea31F984` has code length 0 on both; Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` has 1,456 bytes of code on both but no borrow is needed.
2. **Acquisition-only flashloan:** not applicable — no token acquisition occurs; sweep transfers already-held balances in-kind to the caller.
3. **LP/receipt/PT token flashloan:** not applicable — no LP, receipt, or PT token is required or helps; assets are swept directly.
4. **Flashloan + collateralized loop:** no loop exists. Forwarder balances are fixed one-shot fragments; after sweep they are zero. Borrowing would add interest/liquidation risk without increasing the fixed extractable balances.
5. **Cross-chain / non-atomic variant:** not applicable to the exploit itself; each chain's sweep is atomic and independent. Funding gas tokens is non-atomic via bridge, but requires only ~$0.18 of ETH/MNT capital.
- **Final determination:** **unnecessary (capital is dust/under budget)**; `flashloan_feasible=false`, `flashloan_provider=""`, `flashloan_fee_usd=0`. Capital required is gas only (~$0.0335 on-chain; ~$0.20 all-in), far below $500.

## 5. Minimum capital and loopability

- **All-in minimum:** on-chain gas **$0.033495** (Taiko $0.031058 + Mantle $0.002400 + Mantle L1 fee ≤$0.000037), plus canonical bridge funding/repatriation estimate **~$0.18** = **~$0.21** from an ETH treasury. Fits the **$500** wallet budget with no principal lock beyond the Mantle 7-day bridge exit if repatriating; no capital is at risk in the sweep.
- **Loopability:** **false / 0 loops.** Each forwarder holds a fixed one-shot balance. After one sweep, balances are zero; there is no per-loop profit, cumulative curve, or decay schedule. Stop condition is post-call zero balances (asserted in the script). New accidental transfers could replenish dust later, and a copycat could sweep first; abort if any pinned balance or codehash changed.

## 6. Maximum profit and siblings

- **Optimized size:** fixed by the forwarder balances; no sizing choice. All eight positions are sweepable in three transactions (one Taiko, two Mantle).
- **Fresh arithmetic:** Taiko USDC 0.173915 × $0.999748 = $0.173871; WETH 0.000042188298021007 × $1,547.597598 = $0.065291; M-BTC 0.000017724832930207 × $29,185.0248 pool price = $0.517299 (× $66,112.805 DefiLlama = $1.171888). Mantle old 0.4 MNT × $0.198491952 = $0.079397 + 0.107075 USDT × $0.999514 = $0.107023 = $0.186420. Mantle new WETH $0.017800 + cmETH $0.007668 + sUSDe $0.001660 = $0.027127. **Gross conservative = $0.970008; at DefiLlama M-BTC mark = $1.624546; excluding M-BTC = $0.452708.** Gas $0.033495 => **on-chain net $0.936512 conservative / $1.591051 at mark / $0.419212 ex-M-BTC.** All-in from ETH treasury (after ~$0.18 bridge) **~$0.7565 / ~$1.411 / ~$0.239**. Full precision: `evidence/calculations.json`.
- **Exit liquidity:** Taiko has no DexScreener-indexed pairs; GeckoTerminal shows the iZiSwap M-BTC/WETH pool with $827.89 reserve, $0 24h volume and stale pool price $29,185 vs $66,113 mark; our 0.0000177 M-BTC is tiny relative to reserve even at conservative pool price. Taiko USDC/WETH iZiSwap pool `0x310fd2d1cf90acdc7462c145bac35e579021a1bf` has ~$12,393 reserve and $138 24h volume. Mantle USDT top pair has ~$1.46M reserve; WETH ~$1.96M; cmETH ~$60k; sUSDe ~$2k. Selling tiny amounts is feasible, but fixed gas/bridge costs dominate.
- **Sibling table:**

| Target | Chain | Address | TVL/liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| Legacy forwarder | Taiko | `0xfCa1154...c801` | 3 tokens; $0.7565 conservative gross | net $0.7234 on-chain | LIVE fork-proven at 15,752,276 | live_reads.json; fork_fresh.log |
| Legacy + current forwarder | Mantle | `0xfCa1154...c801`, `0xfCa11b85...e506` | 5 assets; $0.2135 gross | net $0.2110 on-chain | LIVE fork-proven at 105,009,533 | live_reads.json; fork_fresh.log |
| Legacy forwarder | Optimism | `0xfCa1154...c801` | 0.000001161725732871 ETH | ~$0.0018 gross; gas dominates | LIVE at 161,275,303 (code 4237) | live_reads.json |
| Current forwarder | Arbitrum | `0xfCa11b85...e506` | 5 base units WBTC (8 dp) | ~$0.000002 gross; gas dominates | LIVE at 536,405,412 (code 6548) | live_reads.json |
| Legacy forwarder | Polygon | `0xfCa1154...c801` | 1,000,000 FishW raw (6 dp) + spam dust | $0 (no observable valued exit) | LIVE at 99,629,234 | live_reads.json |
| Both forwarders | Ethereum | both | 0 native / 0 USDC/WETH | $0 | LIVE at 26,703,053 | live_reads.json |
| Remaining old/new deployments | other ~25/40 chains | same addresses | dossier scan found only dust/spam | <$0.01 | UNVERIFIED fresh (dossier scan only) | wave_29 evidence |

- **Duplicates/overlap:** `pocs/INDEX.csv` contains only EX-207 for 1delta; no prior EX-01..EX-83 report or other campaign dossier targets these forwarders. No overlap with other EX findings. Total sibling dust outside Taiko/Mantle verified live is ~$0.0018.

## 7. Timing, locks and maturity

- **Gate:** none. Both sweeps are permissionless and immediate at fresh pins; no oracle, epoch, keeper, victim, or role is required. Execution window: as soon as possible before a copycat sweeps; re-run preflight in the same session.
- **Locks >24h:** the sweep itself has no lock. Mantle canonical withdrawal locks funds ~7 days if repatriating (initiated 2026-12-24 ~21:56Z => maturity ~2026-12-31T22:00Z); Taiko withdrawal is hours (4h proving target). Fast bridge is unquoted and uneconomic at this size. The lock is not the reason for NO-GO; dust value already fails the $5 floor.
- **Dated calendar:** T0 2026-12-24T21:56Z fresh pin/preflight -> T0+minutes Taiko sweep + two Mantle sweeps -> T0+minutes optional swaps to USDC/ETH -> Taiko withdraw within hours; Mantle canonical withdraw matures ~2026-12-31T22:00Z -> L1 finalize. Abort if balances/codehash change or gas exceeds break-even (>~30× Taiko or Mantle current gas, or bridge+L1 cost exceeds gross).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: forwarder code/selector changes or call reverts | L | M | Verify exact runtime keccak at fresh RPC (asserted in script); fork test; atomic tx | Low; revert costs gas only |
| Smart contract: `deltaForwardCompose` semantics/hidden guard | L | L | Fresh fork test proves exact sweep and bad-selector revert | Low |
| Market: M-BTC pool stale/zero volume, price $29k vs $66k mark | H | M | Conservative pool price used; even full mark gross <$5; excluding M-BTC still positive $0.419 net | Verdict invariant |
| Market: token depeg/spam/sUSDe/cmETH liquidity | M | L | Dust only; re-quote before swap; deep Mantle pools verified | Low |
| Execution: RPC failure, nonce/gas misestimate, chain-id error | M | L | Chain-id gate, dry-run default, explicit env confirmation, fresh hot wallet | Gas loss only |
| MEV/front-running: copycat sweeps first | M | L | Single atomic tx direct to sequencer RPC; tiny value; no principal exposure | Gas loss only |
| Bridge: canonical bridge pause/liveness; Mantle 7-day delay; failed message no recall | M | M | Do not bridge for profit; if executing use small test, self-claim, keep ETH for retry | Funds could lock; verdict already NO-GO |
| Regulatory/legal: sanctions/KYC if CEX fallback | L | M | On-chain canonical route only; no KYC for permissionless sweep | Low for dust; legal review if scaling |
| Counterparty/admin: bridge admin pause/upgrade, sequencer censorship | L | M | Check bridge status before funding; canonical routes; no admin keys held | Residual bridge risk |
| Token behavior: fee-on-transfer/rebasing/unexpected decimals | L | L | Canonical ERC20 balances read live; fork test exact deltas | Low |
| Worst-case loss | — | — | On-chain execution loses at most gas $0.0335; all-in from ETH treasury ~$0.18-0.25 (more only if bridge stalls/locks). No principal bought. | Max loss ~$0.20-0.50 |

## 9. Execution package

- **Files:** `broadcast/Sweep.s.sol` (Foundry script with expected pinned balances, codehash assertions, dry-run default; broadcast requires `BROADCAST=1`, `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY` env), `broadcast/run.sh` (dry-run only, exports `BROADCAST=0`), `broadcast/submit.sh` (explicit guarded broadcast wrapper), `broadcast/unsigned_txs.json` (exact calldata/targets/chainIds; no signatures or keys), `broadcast/foundry.toml` (solc 0.8.28), `broadcast/README.md`.
- **Dry-run commands:** `./run.sh taiko` and `./run.sh mantle` (or `BROADCAST=0 forge script Sweep.s.sol:Sweep --rpc-url "$TAIKO_RPC_URL" --chain 167000 -vv`). Expected: `Script ran successfully.`; asserts expected balances before sweep, exact receiver deltas, zero forwarder residual, and reverts on changed codehash/balances. Fresh dry-run logs: `evidence/script_taiko_dryrun.log`, `evidence/script_mantle_dryrun.log`.
- **Broadcast (NOT recommended; NO-GO):** `CONFIRM_BROADCAST=YES PRIVATE_KEY=... TAIKO_RPC_URL=... ./submit.sh taiko` and same with `MANTLE_RPC_URL` for Mantle. Keys come only from env and are never printed. Env var names only: `PRIVATE_KEY`, `TAIKO_RPC_URL`, `MANTLE_RPC_URL`, `CONFIRM_BROADCAST`, `BROADCAST`.
- **Preflight/abort conditions:** unsupported chain id reverts; missing `CONFIRM_BROADCAST=YES`/`PRIVATE_KEY` aborts; expected pinned balances must be >0 and exactly equal (else abort and refresh pins); codehash must equal `fe64...294f4` (old) or `7cd8...401e` (new); wrong selector negative control reverts; abort if gas/bridge exceeds gross.
- **Private-mempool submission:** no verified private relay on Taiko/Mantle; submit one atomic tx via direct sequencer RPC/preferred private endpoint. Do not route through Ethereum mainnet public mempool.
- **Rollback/exit plan:** no approval or position to revoke; a reverted call loses only gas. Swept assets can be swapped to USDC/ETH on iZiSwap/Oku/Agni/Merchant Moe and bridged via canonical Taiko/Mantle bridges (Mantle ~7-day lock) or CEX; fees dominate, which is why verdict is NO-GO. Simulation evidence: `evidence/fork_fresh.log` (2 passed Foundry fork tests at fresh pins, exact deltas, negative selector control).

## 10. Verdict and reasoning

**NO-GO (category `no_go`, confidence HIGH).** The vulnerability is real, live, immutable, and freshly fork-proven at Taiko block 15,752,276 and Mantle block 105,009,533; every dossier balance and codehash reconciles. It fails the execution campaign GO bar: maximum extractable on-chain net is **$0.9365** at conservative live pool exit ($1.5911 at the higher DefiLlama M-BTC mark), all-in from the ETH treasury **~$0.7565** ($1.411 at mark), versus the **$5** GO floor. It is one-shot with zero loopability, requires no flashloan/capital beyond ~$0.03 gas, and bridge/exit fixed costs dominate. Corrected dossier errors: stale M-BTC mark ($47k vs live $66k mark / $29k pool), omitted Mantle L1 data fee, omitted bridge funding/repatriation costs, and promotion of a sub-$5 dust sweep. **What would flip the verdict:** material liquid token accumulation on these forwarders (or a batch across sibling chains) yielding >$5 net after fresh gas, exit slippage, and bridge costs, or a repeatable replenishment flow of sufficient size. As of the fresh pins, all sibling dust outside Taiko/Mantle is ~$0.002. The broadcast package is complete and guarded for auditability but must not be broadcast for profit.

## 11. Evidence index

- `evidence/live_reads.json` — fresh Taiko/Mantle/Ethereum/OP/Arbitrum/Polygon block headers, code lengths/keccaks, selector presence, `eth_call` sweeps, `estimateGas`, bad-selector negative controls, native/token balances, lender code checks, raw RPC responses.
- `evidence/fork_fresh.log` — fresh Foundry fork tests at Taiko 15,752,276 and Mantle 105,009,533; exact balance deltas, measured gas (139,337 / 71,732 / 170,138), negative control.
- `evidence/calculations.json` — exact fresh USD gross/gas/L1/net arithmetic, prices, ex-M-BTC sensitivity, bridge adjustments.
- `evidence/prices_and_exit_liquidity.json` — fresh DefiLlama coins/native prices, DexScreener pair lists, GeckoTerminal pool data.
- `evidence/onchain_pools.json` — fresh on-chain Taiko pool reserves and Mantle GasPriceOracle reads.
- `evidence/exit_pools_live.json` — fresh DexScreener/Gecko pool summaries for Taiko and Mantle exits.
- `evidence/siblings_live.json` — fresh Ethereum/OP/Arbitrum/Polygon forwarder code and balances.
- `evidence/bridge_routes.json` — canonical Taiko/Mantle bridge contracts, fees/time/minimum/fallbacks, fresh liveness/gas reads.
- `evidence/dossier_reconcile.md` — dossier vs fresh-live difference table.
- `evidence/unverified.md` — UNVERIFIED items and exact blockers.
- `evidence/script_taiko_dryrun.log`, `evidence/script_mantle_dryrun.log` — guarded broadcast-script dry-run logs (no signing/broadcast).
