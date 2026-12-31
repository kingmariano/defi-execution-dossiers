# EX-103 — Kassandra DAO — Polygon / Arbitrum / Avalanche

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24 (Polygon 99625016 `0x33acdc62…`, Arbitrum 536384515 `0x1e3b944e…`, Avalanche 104003900 `0x5f09fb86…`)
**Dossier:** `extractables/executable_now/EX-103-kassandra-dao-proxyinvest-sweep-stakefor.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`ProxyInvest.exitPoolExactTokenInWithSwap` still trusts a caller-supplied `controller`, accepts `amountBptIn=0`, and transfers `tokenOut.balanceOf(address(this))` to `recipient` — anyone can sweep all residual ERC20s held by the proxy with zero capital (gas only). Fresh fork tests at new pins confirm exact sweeps on all three chains (Polygon WETH 25,435,779,694,573 wei; Avalanche WETH.e 88,718,166,414,347 wei; Arbitrum GMX 9,170,560,559,691,350 wei). **Live gross value is $1.8557 across the three proxies; best executable path (Polygon all priced tokens + Avalanche top-3) grosses $1.5711 and nets ~$1.2682 after gas and cross-chain funding/repatriation.** Dossier understated Polygon by omitting PAXG ($0.4293) and UNI ($0.1255) because its Blockscout token list had null exchange rates, but net is still far below the **$5 GO floor**. Secondary Staking `stakeFor` bug remains live with current KACY balances worth ~$0.0506 on Polygon and dust elsewhere; not economically viable. **NO-GO** on economics (not a false positive).

## 1. Dossier re-derivation against live state

- Deployed code unchanged: proxy code hash Polygon/Avalanche `0x6bec2bf64f7e824109f6ed55f77dd7665801d6195e461666ad6a5342a9f6daf5` (2,112 bytes), Arbitrum `0x4d9be648c5bf39973670d9f8b481d5d0b971e6a2db2deccc6b98cde21c5dd83e` (2,227 bytes); EIP-1967 implementation slots: Polygon `0x193dab225ba8b8e1c3a29c31d3b50344250301ba` (code hash `0x5b83771f…`, 14,262 bytes), Arbitrum `0xca3f379d99c39594b6447e1761fd02ed4f9a94c9` (hash `0x21cbcbaa…`, 13,959), Avalanche `0x71dc31b4601120cf089a74c260ba421f72c9bbc4` (hash `0xab1721de…`, 13,908). All match dossier, no upgrade/pause.
- Owners live: Polygon `0xa3320e3ca492f3b788cfa8b0e6e90248e8b6fe74` (matches dossier), Avalanche `0xff56b00bdaeef52c3ebb81b0efa6e28497305175` (matches dossier Safe note), Arbitrum `0x21333247e9acf70edcd5c388cc2d3853dd0b5fd1`.
- Bug path in deployed implementation (`ProxyInvest.sol` lines 117–167 in `work/kassandra-dao/source/repo_kassandra-v2-core_ProxyInvest.sol`): `_require(datas.length == assets.length-1)`, decode exit kind (1/0), `pool = IKassandraManagedPoolController(controller).pool()` (no registry), `poolId = IManagedPool(pool).getPoolId()`, `pool.transferFrom(msg.sender, this, amountBptIn)` (amountBptIn=0), `_vault.exitPool(poolId, this, this, request)` with caller-supplied request (Balancer accepts 0 BPT), arbitrary `_swapProvider.call(datas[i])`, then `amountOut = tokenOut.balanceOf(address(this)); tokenOut.safeTransfer(recipient, amountOut)`. A `FakePool` returning a real Balancer `poolId` + `FakeController` bypasses controller validation.
- Fresh live residual balances (`evidence/live_state.json`; all token lists parsed from dossier evidence and re-read live via `balanceOf` at pin):
  - Polygon 99625016: 91 nonzero token entries; **25 priced** with live DefiLlama prices → **$1.2092** (`PAXG $0.4293`, `WBTC $0.2339`, `UNI $0.1255`, `MKR $0.1116`, `AAVE $0.0861`, `LINK $0.0462`, `WETH $0.0390`, `WPOL $0.0347`, `CRV $0.0179`, `LDO $0.0144`, remaining ~$0.0706). Fork fresh pin swept WETH exact 25,435,779,694,573 wei; call gas 179,506.
  - Arbitrum 536384515: 42 nonzero entries; **26 priced** → **$0.2738** (`GMX $0.0624`, `ARB $0.0453`, `rETH $0.0442`, `PENDLE $0.0344`, `UNI $0.0182`, `COMP $0.0173`, others). Fork sweep GMX exact 9,170,560,559,691,350 wei; call gas 576,848.
  - Avalanche 104003900: 5 nonzero entries → **$0.3728** (`WBTC.e 368 sats = $0.1779`, `WETH.e 88,718,166,414,347 wei = $0.1360`, `sAVAX 0.007609 = $0.0583`, `PNG $0.00034`, `QI $0.00029`). Fork sweep WETH.e exact 88,718,166,414,347 wei; call gas 277,342.
- Secondary Staking: runtime hash `0xa7c033bfa3655aeef6b0f8ab83fa9927a40e2a41725c25a68888e5b57a0129db` (15,453 bytes) on all three chains (Avalanche `0xfddc1956…`, Polygon `0xd530f3ce…`, Arbitrum `0xdcbdde53…`). Live KACY balances of staking contracts: Polygon **263.714634489689554172 KACY**, Arbitrum **1.46367824623303767 KACY**, Avalanche **1 wei** (matches dossier balances; Polygon shares the stale number in dossier). Historical Avalanche exploit receipts `0x58c6926a…`, `0xfb26ce92…`, `0x69618c4a…` all live status `0x1` (`evidence/historical_exploit_receipts.json`). Live KACY price from QuickSwap pair `0xA6D17eCf…`: 263.7146 KACY sells for 0.0000330282 WETH = **$0.0506** (`evidence/exit_liquidity.json`).
- Difference table:

| Dossier claim | Live observation | Difference |
|---|---|---|
| Polygon residual ~$0.6486 at block 99,551,500 (20 priced tokens) | $1.2092 at block 99625016 (25 priced tokens) | +$0.5606; PAXG $0.4293 and UNI $0.1255 had null exchange_rate in dossier list and were valued $0 |
| Arbitrum ~$0.2715 (19 priced) | $0.2738 (26 priced; prices moved) | +$0.0023; gas correction below |
| Avalanche ~$0.3663 | $0.3728 | +$0.0065 price move |
| Total net top-token ≈ $0.97 | Live net now after all costs **$1.2682** (gross max $1.5711) | +$0.30 due PAXG/UNI; still <$5 |
| Gas ~260k per token on all chains; Arbitrum top-8 net +$0.17 | Fork-measured sweep call gas: Polygon 179,506, Avalanche 277,342, **Arbitrum 576,848**; Arbitrum all priced net **−$0.385** before L1 | Arbitrum understated ~2.2x; Arbitrum path uneconomic |
| KACY $7.52e-5 → remaining $0.0198 | QuickSwap pair live $0.0001926 → Polygon balance $0.0506; pair liquidity ~$50 | 2.56x price; still dust |
| Staking remaining Avalanche 1 wei; Arbitrum 1.463678; Polygon 263.7146 | Exact same live balances; receipts status 1 | Match |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Polygon funding:** Across suggested-fees quote in `evidence/bridge_quotes.json`: 0.01 WETH Ethereum→Polygon WETH, fee 3,728,432,634,350 wei = **$0.0057**, output 0.00999627 WETH, fill 2 s, min 0.000323763 WETH. Swap WETH→POL for gas on Polygon (Uniswap V3/QuickSwap, ~$0.08 gas total; small swap fee ~$0.001). Fallback: Polygon PoS bridge (7-day exit), Stargate, CEX.
- **Polygon → ETH repatriation:** profit swapped to WETH; Across quote 0.00072 WETH input → fee 12,773,397,829,819 wei = **$0.0196**, output 0.000707227 WETH = $1.0844, fill 6 s, min deposit 0.0003237 WETH. Smaller $1 quote (0.0006525 WETH) returned `AMOUNT_TOO_LOW`; 0.00072 WETH is above usable threshold. Fallback CEX or hold WETH.
- **ETH → Avalanche funding:** Across USDC route 1 USDC Ethereum→Avalanche USDC, fee 22,730 units = **$0.0227**, output 0.977270 USDC, fill 2 s, min 0.500099 USDC; swap USDC→AVAX on Trader Joe/Pharaoh for gas (~0.03 AVAX ≈ $0.15 for top-3 sweeps). Native ETH/WETH.e direct quote is unsupported by Across (`INVALID_PARAM`); fallback Avalanche Bridge/Core, Stargate/LayerZero, or CEX (UNVERIFIED live fee).
- **Avalanche → ETH repatriation:** Across USDC 0.6 USDC input fee 18,028 units = **$0.0180**, output 0.581972 USDC, fill 8 s, min 0.500099 USDC; 0.37 USDC profit alone was `AMOUNT_TOO_LOW`/below min deposit, so must aggregate ≥$0.5001 or use another route. Swap WETH.e/WBTC.e→USDC on deep pools first (Pharaoh WETH.e/WAVAX pair liquidity $4.46M; WBTC.e top pair $159k). Fallback Avalanche Bridge, Stargate, CEX.
- **Net repatriated value:** best executable path = Polygon all 25 priced tokens exit $1.1989 − Polygon gas $0.0818 + Avalanche top-3 exit $0.3721 − AVAX gas $0.1551 = $1.3342 execution net; minus Across funding+bridge fees $0.0661 = **$1.2682 expected net now**. Arbitrum top-8 net before L1 only ~+$0.04 and all-26 net −$0.385; do not execute Arbitrum.

## 3. Private mempool / front-running

None of Polygon PoS, Arbitrum One or Avalanche C-Chain has a canonical trustless private-mempool relay like Ethereum Flashbots Protect. Polygon transactions are ordered by Bor validators via public RPCs (third-party protected RPCs like bloXroute require accounts/keys; UNVERIFIED here); Avalanche uses public validators/direct RPC with no private mempool; Arbitrum has a centralized FIFO sequencer with no public gossip mempool. Mitigations: submit via own/private RPC endpoint (command: `RPC_URL=<private-rpc> CONFIRM_BROADCAST=YES_BROADCAST_EX103 ./submit.sh`), deploy FakePool/FakeController beforehand or in same script, and sweep the highest-value token first (single atomic call per token). Copycat analysis: residual balances are visible on-chain to any bot; a searcher can copy the 0-dependency call and sweep first. Since the sweep tx is atomic and pays the caller, front-running steals the residual but not any attacker principal (zero principal, gas only). Worst-case loss is gas ~$0.08 Polygon / ~$0.16 Avalanche (plus any failed deployment gas); no funds can be stolen from attacker. Split/serialize is unnecessary; do not submit to public mempool if a private RPC is available.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** required borrowed asset = **0** (no BPT, no token in; `amountBptIn=0`; residual tokens are already held by the proxy, not purchased). Fee and repayment are exactly 0. Still verified live lenders at pins (`evidence/flashloan_lender_reads.json`): Aave V3 Pool `0x794a61358D6845594F94dc1DB02A252b5b4814aD` has code on all three chains (2,400 bytes) and `FLASHLOAN_PREMIUM_TOTAL()=5` bps; Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` `getFlashLoanFeePercentage()=0` bps with live liquidity: Polygon 264.8776 WETH, 870,137.04 WPOL, 7.2743 WBTC, 398,088.82 USDC.e; Arbitrum 107.2788 WETH, 45,096.08 ARB, 2.9128 WBTC, 7,017.06 USDC, 411.0045 GMX; Avalanche 0.006541 WETH.e (≈$10), 7,260.35 sAVAX, 0.0002151 WBTC.e, 5,365.69 USDC. If one unnecessarily borrowed residual-token-equivalent, Balancer fee 0 bps / Aave 5 bps on e.g. $1.20 = $0.0006, but there is no reason to borrow.
2. **Acquisition-only flashloan:** not applicable — no acquisition required; attacker does not buy the residual token; only deploys two tiny contracts (~350k–410k gas) and calls the proxy. Gas-only capital.
3. **LP/receipt/PT token flashloan:** not applicable — no BPT/LP/receipt/PT token is needed (`amountBptIn=0`; fake controller/pool returns real poolId; Balancer exit with 0 BPT accepted).
4. **Flashloan + collateralized loop:** not applicable — no collateral, no lender loop; nothing to lever; repeating calls after balance zero does nothing.
5. **Cross-chain / non-atomic variant:** not needed — each chain sweep is atomic and independent; no bridge needed to execute; no multi-block lock.
6. **Final determination: unnecessary** — zero principal; required capital is dust gas only (Polygon ~$0.08 total, Avalanche top-3 ~$0.155). `flashloan_feasible=false`, `flashloan_fee_usd=0`; provider string records verified Aave 5 bps / Balancer 0 bps liquidity even though unused.

## 5. Minimum capital and loopability

All-in minimum from ETH treasury: Polygon gas-only ~$0.082 + funding/bridge ~$0.025 + small swap gas ~$0.01 = **~$0.12**; Avalanche top-3 ~$0.155 + funding/bridge ~$0.041 + USDC→AVAX swap ~$0.005 = **~$0.20**; both combined ~$0.32, or ~$0.10 if the wallet already holds gas. Fits **$500** with ~$499.7 headroom; exact shortfall none. No principal is locked at any point. Loopability: **not loopable** — each residual balance is swept to zero in one call; no state reset, no repeatable accrual; total number of loops = 0 repeats (one shot per token). Binding constraint is total residual value ($1.5711 best executable gross) and fixed cross-chain cost ($0.066), not $500 capital. Stop condition: stop when `balanceOf(proxy)` for selected token is zero or token value < per-token gas.

## 6. Maximum profit and siblings

Live-liquidity-capped max: **gross exit $1.5711** (Polygon all priced $1.1989 + Avalanche top-3 $0.3721; excluding Arbitrum because gas exceeds gross), **net before bridge $1.3342**, **expected net now after all costs $1.2682** (`evidence/calculations.json`). Arbitrum all-26 gross exit $0.2737 vs gas $0.6589 = **−$0.3852** before L1 data fees; even top-8 gross ~$0.253 vs gas $0.214 leaves ~$0.039 before L1 data fees (negative after L1). Avalanche all-5 gross $0.3728 vs gas $0.2303 = net $0.1425; skipping dust PNG/QI (top-3) improves net to $0.2170. Polygon top-9 quotes sum $1.0895 plus WETH unseen in exit list + remaining small tokens = $1.1989; PAXG quote $0.4189 (vs $0.4293 valuation), WBTC $0.2337, UNI $0.1252, MKR $0.1128, AAVE $0.0856, LINK $0.0463, WPOL $0.0347, CRV $0.0179, LDO $0.0143; pools deep (e.g., PAXG actual V3 WETH pool selected fee 10000; WETH/USDC/PAXG pool depths read in `exit_liquidity.json`). Avalanche dust impact on top pairs <0.01 bps given $159k–$4.46M liquidity (DexScreener live read).

| Target | Chain | Address | Live liquidity / residual | Est. extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| ProxyInvest Polygon | Polygon | `0x77F18A39…` | 25 priced tokens, $1.2092 valuation, exit $1.1989 | $1.1172 net after Poly gas | live, fork-swept WETH | live_state, fork log, exit |
| ProxyInvest Arbitrum | Arbitrum | `0x77F18A39…` | 26 priced, $0.2738 valuation, exit $0.2737 | negative (−$0.385 after gas) | live, fork-swept GMX; do not run | live_state, fork log |
| ProxyInvest Avalanche | Avalanche | `0xaE107b47…` | 5 priced, $0.3728; top-3 exit $0.3721 | $0.2170 net after AVAX gas (top-3) | live, fork-swept WETH.e | live_state, fork log, exits |
| Staking Polygon | Polygon | `0xd530f3ce…` | 263.7146 KACY = $0.0506 QuickSwap | ≤$0.0506 gross (needs stakeFor principal; bridge min > value) | live code, previous Avalanche drain | live_state, receipts, exits |
| Staking Arbitrum | Arbitrum | `0xdcbdde53…` | 1.463678 KACY; no DEX pair observed | ~$0 | live code | live_state |
| Staking Avalanche | Avalanche | `0xfddc1956…` | 1 wei KACY | $0 | code live, historical exploit | receipts status 1 |
| Other `ProxyInvest` deployments/forks | — | — | none found beyond these 3 in dossier/recon | $0 | no other pocs/INDEX overlap; same protocol on 3 chains all included | pocs/INDEX, recon |

Duplicate/overlap: pocs/INDEX.csv only EX-103 matches Kassandra/ProxyInvest; grep all 223 dossiers + EX-01…EX-83 reports finds no other Kassandra/ProxyInvest/Staking finding (EX-01 is unrelated TBTCVault substring match). Same protocol on all three chains is included above; v2 factories may have same bug in `joinPool*` but no material residual BPT balances identified (UNVERIFIED extra entry points could only add to gross <$5 unless large residual appears).

## 7. Timing, locks and maturity

No gate/oracle/epoch/report/victim/keeper required; permissionless and live now. Maturity 0 days; no lock; assets are residual tokens already sitting at proxy. Execution calendar: T0 preflight (`balanceOf` >0, chain id) → T0 deploy FakePool/FakeController + approve (or predeploy) → T0 sweep highest-value token per chain → T0 swap to WETH/USDC on DEX → T0+seconds Across bridge to Ethereum → minutes total. Best window: immediately, before any bot sweeps remaining residual. If Polygon/Avalanche residual is already zero at preflight, abort; no wait/maturity economics.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract (revert on sweep, token non-standard, proxy upgrade) | L | L | Fork-tested exact sweeps; per-token call skip reverts; preflight code hashes/implementation slot; no principal | Upgrade/blacklist could block tokens; loss gas only |
| Market (token price drop, thin exit, spam tokens) | M | L | Live DefiLlama + Uniswap V3 quotes; skip unpriced/spam (66 Polygon tokens); exit dust impact <0.01%; total <$2 | Even 50% price drop reduces already tiny profit |
| Execution (gas spike, RPC failure, nonce/ordering, deployment failure) | M | L | Use low gas/private RPC; abort on zero balance/chain; gas budget $0.08 Poly/$0.155 Avax; per-token gas guard | Worst-case lose gas and admin overhead ~$0.1–0.3 per chain |
| MEV/front-running (copycat bot sweeps residual first, public mempool) | H | M | Residual already public; use private RPC/direct submission, atomic per-token call, sweep highest value first; zero principal stolen | High chance another bot sweeps before you; loss gas only |
| Bridge (Across min deposit/fee, failure, wrapped asset, time) | M | M | Polygon profit > min $0.32 WETH; Avalanche $0.37 USDC below $0.50 min so aggregate or fallback CEX/Core/Stargate; 2–8 s fill | If bridge fails/too small, value stays on chain; max loss ~$0.07 fees + time |
| Regulatory/legal (sanctions, KYC, securities) | L | L | Permissionless contract, major tokens, dust size; no KYC path; check jurisdiction | Off-ramp/bridge geo restrictions possible |
| Counterparty/admin (owner/upgradeable proxy, multisig, Balancer Vault) | L | H | Owner/impl verified; sweep uses real Balancer Vault with 0 BPT path; owner could upgrade/guard only before execution | Admin upgrade/pause could block; monitor implementation slot and abort |
| Token behavior (non-standard/rebasing/spam tokens, KACY thin pool) | M | L | Sweep only tokens with live balance & price; skip transfer reverts; PAXG/UNI/WBTC/etc standard; KACY pair $50 deep can absorb $0.05 with ~0.2% impact | Some dust tokens unsellable -> realizable $0 for those (still total <$5) |

Worst-case loss: gas + deployment + bridge/funding fees ≈ **$0.10–$0.30** per chain (all-in <$0.50 if both chains attempted); zero principal at risk. If a copycat sweeps first, loss = gas spent; if bridge fails, profit remains on target chain and can be swapped/held or CEX-withdrawn.

## 9. Execution package

- `broadcast/script/Ex103Sweep.s.sol` — chain-autodetect (137/42161/43114), deploys FakePool/FakeController, builds request.assets from Balancer Vault `getPoolTokens(poolId)`, `userData=abi.encode(1,0)`, `datas=[0xd2c4b598]`, calls `exitPoolExactTokenInWithSwap(sender, controller, 0, tokenOut, 0, request, datas)`; `PRIVATE_KEY` from env only; preflight-only default without key.
- `broadcast/test/Ex103Fork.t.sol` — fork tests at fresh pins Polygon WETH, Avalanche WETH.e, Arbitrum GMX, negative control `minAmountOut=max` reverts; logs swept units + gas.
- `broadcast/run.sh`, `submit.sh`, `unsigned_tx.json`, `README.md`; `foundry.toml` + vendored `lib/forge-std`.
- Commands (from `broadcast/`): `export RPC_URL=<polygon-rpc>; ./run.sh --dry-run` (default preflight/read-only); `./run.sh --fork-sim` (local tests); broadcast: export `PRIVATE_KEY` and `CONFIRM_BROADCAST=YES_BROADCAST_EX103` and `EX103_TOKEN_OUT` (optional) then `./run.sh --broadcast` or `./submit.sh`. Env names only: `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`, `EX103_TOKEN_OUT`, `POLYGON_RPC`/`ARBITRUM_RPC`/`AVALANCHE_RPC`, `ARBITRUM_RPC_PIN`.
- Preflight: chain id supported; `tokenOut.balanceOf(proxy) > 0`; sender native gas >0. Expected output: `residual balance` exact e.g. Polygon WETH `25435779694573`; `amountOut swept to sender` equals residual; chain config logs. Abort if zero balance/unsupported chain/confirmation missing. Simulation evidence: `evidence/fork_test_polygon_avalanche.log`, `evidence/fork_test_arbitrum.log`, `evidence/broadcast_dryrun_preflight.log`.
- Private-mempool command: `RPC_URL=<own-or-private-rpc> CONFIRM_BROADCAST=YES_BROADCAST_EX103 ./submit.sh` (no canonical relay on these L2s; use private provider/direct node; atomic call).
- Rollback/exit: attack tx is atomic (deploy + sweep; if revert nothing moves). If already swept, abort with no loss beyond gas. After sweep, tokens at sender; swap to WETH/USDC via DEX/aggregator, bridge via Across/CEX; if bridge unavailable, hold on chain.

## 10. Verdict and reasoning

**NO-GO (`no_go`)** — decisive verified blocker: **expected net now after all costs is $1.2682** (best-case gross $1.5711) across all three live chains, below the $5 GO floor; corpus must be $5+ unless trivial loop, and no loop exists. The bug is real (fresh fork-proven on 3 chains, code unchanged), not a false positive. Dossier's $0.97 net was understated on Polygon due unpriced PAXG/UNI but still far under threshold; Arbitrum is actually negative after gas. What would change verdict: residual balance increases >$5 (new deposits/airdrops, or a >4x token price move), or additional vulnerable ProxyInvest deployments/forks with >$5 residual. Residual caveats: exact remaining small-token DEX quotes not individually pulled (upper-bounded by DefiLlama marks; total small <$0.1); Avalanche top pair impact via DexScreener not on-chain quoter; no private-mempool relay verified (UNVERIFIED); Staking current rewardPerToken not read (no ABI/source), but max claimable is capped by KACY contract balance $0.0506.

## 11. Evidence index

- `evidence/live_state.json` — pins/hashes, proxy/impl/staking code hashes/sizes, EIP-1967 implementation slots, owners, live token balances for all candidate tokens on 3 chains, staking KACY balances.
- `evidence/valuation_live.json` — live DefiLlama prices per chain, nonzero/priced counts, USD per token and totals; KACY price raw empty (DEX-derived separately).
- `evidence/exit_liquidity.json` — Uniswap V3 QuoterV2 exact quotes at Polygon pin/Arbitrum latest, pool addresses/WETH balances, Avalanche DexScreener pairs/liquidity/impact, KACY QuickSwap reserves and exact 263.7146 KACY→WETH sale ($0.0506).
- `evidence/fork_test_polygon_avalanche.log`, `evidence/fork_test_arbitrum.log` — fork tests and gas measurements.
- `evidence/balancer_pool_reads.json`, `evidence/flashloan_lender_reads.json` — Balancer pool token balances, Aave V3 5 bps, Balancer 0 bps and Vault liquidity on all 3 chains.
- `evidence/bridge_quotes.json` — Across quotes/errors for funding/repatriation (Polygon/Avalanche/Arbitrum, WETH/USDC).
- `evidence/historical_exploit_receipts.json` — live Avalanche receipts status 0x1.
- `evidence/calculations.json` — gross valuation, exit values, gas, bridge costs, net, dossier comparison.
- `evidence/broadcast_dryrun_preflight.log` — guarded read-only dry-run output.
- UNVERIFIED: individual DEX quotes for 15 small Polygon priced tokens and remaining Arbitrum tokens (upper-bounded by DefiLlama marks; total <$0.1); Avalanche top-pair exit via DexScreener liquidity/impact rather than on-chain quoter; Avalanche direct native/WETH.e bridge quote (Across unsupported); tokenswap slippage for USDC→AVAX gas; private relay endpoints; Staking current rewardPerToken/claimability (value capped at $0.0506).
