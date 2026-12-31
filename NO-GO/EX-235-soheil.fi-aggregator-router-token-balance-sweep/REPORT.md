# EX-235 — Soheil.fi Aggregator — Polygon / Base

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** MEDIUM · **State checked at:** 2026-12-30T02:17:43Z (Polygon block 99927685, hash `0x41c11655dfea373f4c57e0cabc8a01d27075010d8dde1a77cdf9bc7c37da0d87`) and 2026-12-30T02:17:48Z (Base block 77033463, hash `0x1ba2b5a4009a06b84ce066f391b7a04641a3c36789f4f3f1b83a1932427a0348`)
**Dossier:** `extractables/executable_now/EX-235-soheil.fi-aggregator-router-token-balance-sweep.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`SoheilRouter` `0x54EbB98508978fdF2464345f21594162617CDFa1` still pays out its entire
pre-existing `tokenIn` balance in `_payOut` (onion-verified deployed codehash
`0x2797a1…d386`, 8,304 B on 27 chains, `paused=false`). At fresh pins the router holds **21
Polygon dust tokens** and **11 CLAUDE on Base**; fork tests sweep **all 21 + CLAUDE** at the exact
pins (17/18 sellable V3 tokens, SANTA liquidity=0, 3 no-pair). **But real exit liquidity is
tiny:** all 17 Polygon sells produce **1.8906026 WPOL = $0.10236 gross**, and optimizing the
9 profitable tokens (`VIRTUAL, EVAA, MOONCAT, FELY, NB3, AI-openai, GM, AI-cloud, GENESIS`) gives
**$0.09156 gross − $0.05901 gas = +$0.03255 local net** — 153× below `$5`. The other 8 tokens are
gas-negative; all 17 together net **−$0.00795**. Base CLAUDE's sole pool yields only
**9,844,817,467 wei WETH = $0.0000152** (10.98 CLAUDE unsellable), net **−$0.0055**. Funding or
repatriating from the ETH treasury costs ≥$0.024–$0.499 fixed, turning ETH-treasury net negative.
**NO-GO; no broadcast/sign/transfer performed.**

## 1. Dossier re-derivation against live state

- **Router code/state (fresh pins):** both Polygon and Base have code size **8,304 B** and keccak
  `0x2797a104e3fca6f3be0038fcc32624293cb2bebf885691081b7567134f47d386` (exact match to dossier).
  Fresh 27-chain scan: code 8,304 B at the same address on all 27 chains; native balance **0 wei on
  all 27**. Polygon owner `0x9F7c…2d56`, feeCollector `0x5dc9…5Eb2`, `soheilBps=10`,
  `MAX_FEE_BPS=100`, `TARGET_DELAY=172800`, `paused=false`, `isAllowed(SwapRouter02)=true`.
  Base identical; `isAllowed(Base SwapRouter02 = 0x2626…e481)=true`.
- **Deployed bug:** `trade(Trade)` is permissionless; `_takeIn` pulls `amountIn=1` of attacker-held
  `tokenIn`; `_takeFees` computes `floor(1*10/10000)=0`; `_run` validates the allowlisted
  `SwapRouter02` target and `refundETH()` (`0x12210e8a`) no-op; `_payOut` (tokenIn != tokenOut)
  sends `amountOut = balanceOf(tokenOut)-outBefore = 0` and then `leftover =
  IERC20(tokenIn).balanceOf(router)` = full pre-existing balance + 1 to `recipient`. Admin
  functions (`sweep`, `announceTarget`, `removeTarget`, `setFeeCollector`, `setSoheilBps`,
  `setPaused`, `transferOwnership`) revert for attacker (fork + eth_call).
- **Live balances at fresh pins (raw in `evidence/live_state_raw.json`):**
  - Polygon (pin 99927685): 21 tokens non-zero. Key raw: VIRTUAL 95,648,014e18; EVAA 110e18;
    MOONCAT 109,086e18; FELY 54,704e18; NB3 576,547e18; AI-openai 50,025,012e18; GM 1,004e18;
    AI-cloud 20e18; GENESIS-1dd 50,175e18; USDT.o 100e18; NAI 15.002052e18; AAI 0.0095949e18;
    SHFL 50,000e18; SANTA 190,000e18; POLYS 50,000e18; CHUMP 60,000e18; ENERGY 1,052,611e18;
    BUN 12,345e18; GENESIS-aaa 100e18; CES 25e18; GAMEN 15e18; router native 0.
  - Base (pin 77033463): CLAUDE `0xA8DEF24B9e5cF402E14D6f94e2e460499377d3aa` **11.0e18 raw**;
    native 0.
- **Dossier vs live difference table:**

| Item | Dossier (Poly 99806652 / Base 76125681) | Live (Poly 99927685 / Base 77033463) | Difference / reconciliation |
|---|---|---|---|
| Router codehash | `0x2797a1…d386` 8,304 B | identical on both; 8,304 B on 27 chains | unchanged |
| Polygon balances | 21 tokens, total marked $0.109909 | 21 tokens, essentially unchanged (NAI +0.002052e18, AAI +0.0002499e18 tiny inbound units); native 0 | live raw re-read |
| Base balance | CLAUDE 11.0e18 | **11.0e18** | unchanged |
| Polygon realizable exit | dossier ~$0.1099 at DEXscreener marks; net top-10 ~+$0.053 before sell gas | 17/18 sellable on V3 for **1.8906026 WPOL = $0.102356**; SANTA active liquidity **0** (sell reverts, $0); 3 no-pair tokens $0 | dossier included unrealizable SANTA $0.00398 + no-pair $0; gas underestimated |
| All-17 full cycle | dossier gas top-10 $0.046 before sell-side gas | 7,408,843 gas incl acquisition+sweep+sell = **$0.110305** → **net −$0.007949** | per-token acquisition 127.5k + approve/sweep 139.5k + sell 163.7k gas; dossier omitted sell/acq gas |
| Optimized 9-token subset | not computed | gross **$0.091563** − gas 3,963,747 gas **$0.059014** = **+$0.032550** local net | still 153× below $5 |
| Base CLAUDE exit | $0.010677 at $0.0009706 mark | sole V3 pool fee 10,000 yields only **9,844,817,467 wei WETH = $0.0000152**; 10.9835 CLAUDE left unsold (pool only 0.005019 WETH, active range exhausted at max tick) | **dossier overstated CLAUDE ~700×** |
| Gas prices | Poly 280 gwei, POL $0.0567; Base 6 gwei | Poly pinned baseFee 250 gwei / latest gasPrice 275 gwei, POL **$0.05413936**; Base pinned baseFee 5,000,000 wei / gasPrice 6,000,000 wei, ETH $1,540.87 | live |
| Owner/fee/bps/paused | owner `0x9F7c…`, fee `0x5dc9…`, bps 10, paused false | identical; `soheilBps=10`, `paused=false`, Uniswap target allowed | unchanged |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Polygon:** live LI.FI quote: **0.001 ETH → 28.41095067 POL** (min 28.16281155 POL),
  fees `LIFI Fixed $0.0039 + LayerSwap $0.006943`, SEND gas $0.0221, ~17 s (route LayerSwap,
  `evidence/bridge_quotes_live.json`). 0.01 ETH quote: 284.69983311 POL, fees $0.0489 + gas $0.0216,
  ~17 s. Polygon gas token is **POL**; received native POL can pay gas; alternatively swap
  bridged ETH→POL. Fallbacks: LI.FI Relay/Stargate routes, canonical Polygon PoS
  RootChainManager `0xA0c68C638235ee32657e8f720a23ceC1bFc77C77` (depositEtherFor on Ethereum, ~5–30
  min, L1 gas). Live Across API returned HTTP 400 for Polygon; exact canonical deposit tx fee not
  quoted; fixed friction is already ≥$0.03.
- **Polygon → ETH:** live LI.FI quotes: **0.6 WPOL → 0.000021483118 ETH**, fees $0.1805 (gas
  receiver) + SEND $0.0300, ~97 s (Squid); **0.03 USDC → 0.000003554969 ETH**, fees $0.0001 +
  relayer gas $0.0044 + service $0.0200 + SEND $0.0038, ~4 s (Relay). Fixed fees ($0.024–$0.21)
  exceed the entire optimized local net ($0.03255) and dwarf the $0.000015 Base gross. Fallback
  canonical PoS withdrawal requires checkpoint wait (~1–3 h) + L1 claim gas; CEX withdrawal min/KYC
  > value.
- **ETH → Base:** live Across quote 0.001 ETH → **0.000998031169472066 ETH**, fee
  **0.000001968830527934 ETH (~$0.00303)**, ~2 s, minDeposit 0.000323951692323640 ETH (~$0.499),
  L1 spoke `0x5c7B…35C5` → Base spoke `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64`. Fallback Base
  L1StandardBridge `0x3154Cf16ccdb4C6d922629664174b904d80F2C35` (~seconds, L1 gas). Base gas token is
  ETH.
- **Base → ETH:** Across 0.001 ETH → **0.000990995867695995 ETH**, fee **0.000009004132304005 ETH
  (~$0.01387)**, ~6 s, minDeposit ~$0.499; canonical Base withdrawal 7-day challenge. Base gross
  $0.0000152 is far below minimum.
- **Conclusion:** any ETH-treasury funding/repatriation round trip costs ≥$0.024–$0.50; local
  optimized Polygon net $0.03255 is consumed by fixed costs, so **ETH-repatriated net is negative**.
  Gas-token acquisition: bridge ETH via LI.FI/LayerSwap to POL (or swap bridged ETH→POL); Base uses
  ETH.

## 3. Private mempool / front-running

- **Polygon PoS:** public Bor mempool with MEV; no Flashbots Protect endpoint. Use a private RPC / own
  node or MEV-protected RPC if available; each sweep is one atomic `trade()` call. A copycat seeing
  the tx can replicate the same 1-unit `trade()` first and capture the stranded balance. Worst-case
  loss is gas + 1 atomic unit input (~$0.0015 per trade at 275 gwei/POL $0.0541), not a large
  principal. Batching/multicall in one tx reduces ordering window but still atomic per token.
- **Base:** OP Stack L2, centralized sequencer with **no public pending-tx mempool**; no documented
  Flashbots Protect/MEV Blocker endpoint for Base. Submit via private Base RPC/own node forwarding
  directly to sequencer (e.g. `https://base.merkle.io`, verify before use). Copycat can only race
  after observing; worst-case loss gas only.
- **What a searcher sees:** the stranded token balances and `trade()` calldata are public; because
  caller must hold 1 atomic unit of `tokenIn`, a searcher could front-run only if it already holds
  that token. Profit too small for rational priority-fee war; worst-case loss is gas.

## 4. Flashloan feasibility

Tested all hypotheses at live pins (`evidence/calculations.json`, `evidence/v3_pools_live.json`):

1. **Atomic flashloan of required asset (WPOL/WETH):** Not needed. Polygon Aave V3 WPOL market would
   charge 5 bps; required acquisition amount is **2 wei WPOL per token** (exactOutputSingle amountOut=1,
   measured in fork full-cycle test), so fee rounds to 0 and a flashloan callback adds gas >
   entire gross $0.102. No flashloan can finance gas (must be owned POL/ETH).
2. **Acquisition-only flashloan:** Not useful — acquiring 1 atomic unit costs 2 wei WPOL
   (≈$1.08e-19) + 127.5k gas; borrowing 2 wei WPOL adds callback/fee/gas and must be repaid in same
   tx; no economic gain. Fork test proves the exact 127.5k-gas exactOutput acquisition.
3. **LP/receipt/PT token flashloan:** Not applicable — exploit sweeps router-held ERC-20 dust; no LP
   or receipt token is needed or beneficial. Router itself holds no LP positions.
4. **Flashloan + collateralized loop:** Not applicable — one-shot dust balances (after sweep router=0),
   no collateral/loop market; gross $0.10 cannot service a loop.
5. **Cross-chain / non-atomic variant:** Not needed — each token sweep is atomic in one tx; cross-chain
   only for treasury funding/repatriation and is uneconomic (fixed fees ≥$0.024).
6. **Final determination: `unnecessary` (capital is dust).** Token acquisition input 2 wei WPOL per
   token; only gas (~$0.059 local optimized subset) is capital; no atomic lender helps.
   `flashloan_feasible=false`, fee $0.

## 5. Minimum capital and loopability

- **Optimized 9-token Polygon path:** principal for token acquisition = 18 wei WPOL (negligible,
  ~$1e-18); gas = 9 × (acq 127.5k + approve+sweep 139.5k + approve+sell 163.7k) + 91k one-time
  (wrap POL→WPOL + approve WPOL to SwapRouter) = **3,963,747 gas** at 275 gwei = 1.0900 POL ×
  $0.05413936 = **$0.059014**. Gross 9-token sell = **1.6914916 WPOL = $0.091563**; **net local
  = +$0.032550**. All 17 sellable tokens: gross $0.102356 − gas 7,408,843 ($0.110305) = **−$0.007949**
  (so sweeping everything is worse).
- **Base CLAUDE:** gross $0.0000152; estimated full-cycle gas 596,600 (acq+approves+sweep+sell) at
  6,000,000 wei = **$0.005516** plus small L1 data fee; net **≈−$0.00550**.
- **Min capital vs $500:** local Polygon optimized min capital **$0.059** (gas) + negligible token
  input; Base ~$0.0055. From ETH L1 treasury, Across minDeposit 0.00032395 ETH (~$0.499) + L1 gas
  (~$0.52) still <$500; LI.FI ETH→Polygon 0.001 ETH = $1.54 but any route adds fixed cost > local
  net. No lock.
- **Loopability:** **false, loops=0.** One-shot stranded balances; after sweep router balances go to
  0. New airdrops might arrive in future but are event-driven, not a permissionless deterministic
  stream/epoch/reward; no cumulative curve to compute. Binding constraint: gas per token (~$0.0064)
  vs dust value per token (<$0.019); aggregate <$5 and bridge fixed cost > gross. No time-accruing
  mechanism.

## 6. Maximum profit and siblings

- **Max extractable at current state:** optimized 9-token subset as above = **$0.03255 local net**
  (gross $0.091563). All 17 tokens = −$0.00795; Base = −$0.0055. Even ignoring all gas, full DEX
  realizable gross is $0.10236 Poly + $0.000015 Base = **$0.10237**, still ~49× below $5.
  Per-token fork sell table (`evidence/calculations.json` / `fork_test_polygon_all.log`):

| Polygon token | WPOL out | Gross USD | Full-cycle gas | Gas USD | Net USD |
|---|---:|---:|---:|---:|---:|
| VIRTUAL | 0.3507227 | $0.018988 | 430,783 | $0.006414 | **+$0.012574** |
| EVAA | 0.1754968 | $0.009501 | 428,705 | $0.006383 | **+$0.003119** |
| MOONCAT | 0.1735195 | $0.009394 | 430,718 | $0.006413 | **+$0.002982** |
| FELY | 0.1720964 | $0.009317 | 430,784 | $0.006414 | **+$0.002904** |
| NB3 | 0.1697551 | $0.009190 | 430,690 | $0.006412 | **+$0.002778** |
| AI-openai | 0.1656324 | $0.008967 | 430,820 | $0.006414 | **+$0.002553** |
| GM | 0.1638478 | $0.008871 | 428,673 | $0.006382 | **+$0.002488** |
| AI-cloud | 0.1602530 | $0.008676 | 430,785 | $0.006414 | **+$0.002262** |
| GENESIS-1dd | 0.1599263 | $0.008658 | 430,789 | $0.006414 | **+$0.002245** |
| USDT.o | 0.0713996 | $0.003866 | 430,640 | $0.006412 | −$0.002546 |
| ENERGY | 0.0602436 | $0.003262 | 430,697 | $0.006412 | −$0.003151 |
| SHFL | 0.0243684 | $0.001319 | 430,771 | $0.006413 | −$0.005094 |
| CHUMP | 0.0235614 | $0.001276 | 430,613 | $0.006411 | −$0.005136 |
| POLYS | 0.0161079 | $0.000872 | 430,736 | $0.006413 | −$0.005541 |
| BUN | 0.0036348 | $0.000197 | 430,681 | $0.006412 | −$0.006215 |
| NAI | 0.0000367 | $0.000002 | 430,455 | $0.006409 | −$0.006407 |
| AAI | 2.86e-11 | ~$0 | 430,503 | $0.006409 | −$0.006409 |
| SANTA | 0 (pool L=0, swap reverts) | $0 | — | — | $0 |
| GENESIS-aaa / CES / GAMEN | no pair | $0 | — | — | $0 |
| Base CLAUDE | 9.844817467e9 wei WETH | $0.0000152 | ~596,600 | $0.005516 | −$0.005500 |
- **Sibling table (same 8,304-B code on 27 chains, fresh scan `all_chains_live_scan.json`):**

| Chain (id) | Router address | Code bytes / native | Known token holdings at pin | Estimated extractable | Status / evidence |
|---|---:|---|---|---|---|
| Polygon (137) | `0x54Eb…DFa1` | 8,304 / 0 | 21 tokens (fork sweep all 21 PASS) | **$0.03255 local net**, $0.10236 gross | primary, fork at 99927685 |
| Base (8453) | `0x54Eb…DFa1` | 8,304 / 0 | CLAUDE 11e18 (sweep+sell PASS) | **−$0.0055** (gross $0.0000152) | secondary, fork at 77033463 |
| Ethereum (1), Arbitrum (42161), Optimism (10), Unichain (130), Plasma (9745) | `0x54Eb…DFa1` | 8,304 / 0 | dossier mainnet-token checks 0; Arb/Eth known USDC/WETH balances 0 | $0 | verified code/native; token scan per dossier |
| Cronos, BSC, Gnosis, Monad, Sonic, X Layer, World Chain, HyperEVM, Soneium, MegaETH, Robinhood, Mantle, Arc, Celo, Avalanche, Ink, Linea, Berachain, Scroll, Zora | `0x54Eb…DFa1` | 8,304 / 0 | dossier found no mainnet-token holdings; not exhaustively re-enumerated this session | UNVERIFIED likely $0 | full 27-chain code/native verified; token indexers blocked (Cloudflare/GoldRush 402) |
- **Caps:** exit liquidity (V3 pools hold only $7–9 WPOL each; our tiny 0.16 WPOL sales move price <0.3%); per-token acquisition/sell gas; bridge fixed fees; no owner role; admin-only `sweep` protected.
- **Duplicates/overlap:** `pocs/INDEX.csv` row 236 (EX-235) is the only Soheil finding; grep across all
  416 INDEX rows, all EX reports and extractables found only EX-235 + its package. Mentioned “same
  family” overlaps (EX-400/401 vs EX-51; EX-371 vs EX-150) do not involve Soheil; no duplicate GO.
  Round-2 grep shows only EX-266/EX-267 reports mention “soheil” as a comparative string, not the
  same target/address.

## 7. Timing, locks and maturity

- **No gate:** permissionless `trade()` call anytime; only prerequisites are router not paused
  (false) and caller holds ≥1 atomic unit of tokenIn (can acquire via 127.5k-gas V3 swap for tokens
  with pools). No oracle/epoch/keeper/victim.
- **Locks/maturity:** none; `maturity_days=0`, `maturity_date=""`; `loopable=false`, `loops=0`.
- **Dated calendar:** T0 = 2026-12-30T02:17:43Z (Polygon pin) / 02:17:48Z (Base pin) → acquire 1
  atomic unit per selected token (swap dust WPOL, ~127.5k gas each) → approve + `trade()` (139.5k gas
  each) → sell token→WPOL on Uni V3 (163.7k gas each) → optionally swap WPOL→USDC/WETH and bridge
  (uneconomic, fixed fees ≥$0.024). No future maturity date exists.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: router codehash changes/paused/allowlist removes SwapRouter02/no-op fails | L | H | run.sh checks chain id + codehash `0x2797a1…d386` + owner/fee/bps/paused; fork tests admin revert & disallowed target revert | If owner pauses/upgrades between preflight and tx, tx reverts; gas only (~$0.0015/token) |
| Market: dust token prices/slippage/honeypot/no liquidity; DEXscreener marks stale | H | M | Fork-sold all 17 on live V3 pools; excluded SANTA (L=0, sell reverts) + 3 no-pair; optimized 9-token subset; live WPOL output measured, not oracle | Price moves/honeypot could reduce proceeds; gross $0.102 < $5 even if perfect |
| Execution: Polygon/Base gas spike, RPC failure, nonce/key handling, RPC archive limits | M | L | Dry-run default; explicit confirmations; key only from env; chain-id/codehash preflight; per-token gas measured | Max loss gas ~$0.06 (Polygon optimized) / ~$0.0055 (Base) |
| MEV/front-running: public Polygon mempool copycat sweeps dust first | M | M | Use private/own RPC, atomic single-tx per token, no third-party approvals; dust value not worth priority race | Copycat takes dust; loss gas + 1 atomic unit input |
| Bridge/repatriation: fixed fees/min deposit; canonical wait; USDC relay service fee $0.02+ | H | M | Live LI.FI/Across quotes captured; hold WPOL/USDC locally; do not bridge dust; fallback canonical bridges documented | ETH-treasury all-in net negative; bridge failure could lose tx fees only (~$0.03) |
| Regulatory/legal: token classification/sanctions/KYC/airdrop spam | L | L | Permissionless self-custody; no KYC/CEX path; small notional; user confirms jurisdiction; not legal advice | Minimal |
| Counterparty/token behavior: token blacklist/fee-on-transfer/proxy admin; owner `sweep()` can remove balances first | M | M | Fork-proven transfers/sells for exact amounts; admin paths revert for attacker; owner could sweep before; 1-unit input only | Owner sweeps or token blocks; loss gas + dust input |

**Worst-case loss:** gas + 1 atomic unit input per attempted token; optimized Polygon path max gas
~$0.059 (if all fail, loss ~$0.06); from ETH treasury if funding with bridge, add ≥$0.03–$0.50
fixed with no positive net; no principal/approvals beyond exact 1-unit trade and approvals inside
fork-tested calls. No funds at risk in this repo package.

## 9. Execution package

- **Files:** `broadcast/README.md`, `run.sh`, `submit.sh`, `foundry.toml`,
  `script/EX235Sweep.s.sol`, `test/EX235LiveState.t.sol`, `unsigned_tx.json`; vendored unlisted
  `broadcast/lib/forge-std/`.
- **Commands (from `broadcast/`):**
  - Polygon dry-run: `RPC_URL="https://polygon-bor-rpc.publicnode.com" RECIPIENT="0xYourAddress" ./run.sh --dry-run`
  - Base dry-run: `RPC_URL="https://base-rpc.publicnode.com" RECIPIENT="0xYourAddress" ./run.sh --dry-run`
  - Fork tests: `RPC_URL="<archive-polygon-rpc>" forge test --match-contract EX235PolygonTest --fork-url "$RPC_URL" --fork-block-number 99927685 -vv`; `RPC_URL="<archive-base-rpc>" forge test --match-contract EX235BaseTest --fork-url "$RPC_URL" --fork-block-number 77033463 -vv`
  - Broadcast (NOT RECOMMENDED): export `PRIVATE_KEY`, `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX235`,
    `ACKNOWLEDGE_NO_GO=YES_I_ACCEPT_SUB5_DUST_PROFIT`, then `./submit.sh`.
- **Preflight/abort:** chain not 137/8453; router codehash mismatch; `paused=true`; missing/wrong
  confirmations; broadcast RPC chain mismatch; broadcast sender holds 0 target tokens (script
  reverts `sender holds 0 target tokens`). Dry-run plants 1 atomic unit per token via cheatcodes
  in a simulation-only caller; live broadcast only sweeps sender-held tokens (approve done in script).
- **Simulation/fork evidence:** `evidence/fork_test_polygon_all.log` — **5/5 Polygon tests PASS** at
  block 99927685 (state, sweep 21, sell 17/18, full acquire→sweep→sell cycle with per-token gas, admin
  negative controls); `evidence/fork_test_base_fresh.log` — **2/2 Base tests PASS** at block 77033463
  (state, CLAUDE sweep + only 9,844,817,467 wei WETH realized / 10.98 CLAUDE left unsold);
  `broadcast_dryrun_polygon.log` and `broadcast_dryrun_base.log`.
- **Private-mempool submission:** Polygon: private/own RPC or MEV-protected RPC, single atomic
  `trade()`; Base: private Base RPC/own node direct sequencer. See §3.
- **Rollback/exit plan:** each `trade()` reverts whole on failure leaving router balance intact and
  loss gas + 1 atomic unit; if owner sweeps first, stop (no re-broadcast). After sweep, approve and
  sell on Uniswap V3 SwapRouter02 (Polygon `0x68b3…5Fc45` fee 3,000 / FELY 10,000; Base
  `0x2626…e481` fee 10,000); if pool fails/honeypot, retain token (worth $0) and do not bridge.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive verified blockers: (1) at fresh pins the entire realizable exit
gross is only **$0.10236 on Polygon + $0.000015 on Base**; (2) full-cycle per-token gas for the
optimized 9-token Polygon subset is **$0.05901**, leaving **+$0.03255 local net** — 153× below the
`$5` GO floor (shortfall >$4.96); all 17 tokens net **−$0.00795**, Base **−$0.0055**; (3) any
ETH-treasury funding/repatriation fixed cost for Polygon (live LI.FI 0.03 USDC→ETH fees $0.0245 +
$0.0038 gas, or 0.6 WPOL→ETH fees $0.1805+$0.03; ETH→Polygon 0.001 ETH fees $0.01084+$0.0221) or
Base (Across minDeposit ~$0.499, fee $0.003–$0.014) exceeds or consumes all local net, so
ETH-repatriated net ≤ $0.
**What would change the verdict:** the router receiving ≥$5 of a token with a deep, unblocked
exit (or an owner mistake with no acquisition prerequisite), lowering per-token gas by >100×, or a
zero-fixed-cost bridge that makes the $0.033 survive repatriation — none is true at the pins.
Residual caveat: arbitrary ERC-20 holdings on the 25 non-Polygon/Base chains were not re-enumerated
this session due indexer limits (all native=0 and code=8304 B); if a large new airdrop landed
there, re-scan and treat separately.

## 11. Evidence index

- `evidence/live_state_raw.json` — pinned Polygon/Base block headers, code hashes, router views,
  exact balances of 21 Polygon tokens + CLAUDE, native 0.
- `evidence/all_chains_live_scan.json` — fresh 27-chain code size (8,304 B) and native balance (0).
- `evidence/v3_pools_live.json` — Uniswap V3 pool token0/token1/fee/liquidity/slot0/balances for
  each stranded token pair at Polygon pin (shows SANTA L=0; pools are TOKEN/WPOL, fee 3000 except FELY 10000).
- `evidence/dossier_pairs_live_probe.json` — pair code/selector probe at pin.
- `evidence/fork_test_polygon_all.log` — 5/5 Polygon tests PASS at pin 99927685 (state, sweep all 21,
  sell 17/18 for 1.8906026 WPOL, full acquire→sweep→sell cycle per-token gas/net, admin negative
  controls) using public DRPC archive state.
- `evidence/fork_test_base_fresh.log` — 2/2 Base tests PASS at pin 77033463: state + CLAUDE sweep
  and sell (WETH out 9,844,817,467 wei; 10.983542702483081132 CLAUDE left unsold).
- `evidence/broadcast_dryrun_polygon.log`, `broadcast_dryrun_base.log` — dry-run script logs.
- `evidence/bridge_quotes_live.json` — raw LI.FI/Across quotes for ETH→Polygon, Polygon→ETH
  (USDC/WPOL), ETH→Base, Base→ETH and summaries.
- `evidence/gas_and_prices_pinned.json` — pinned baseFee/gasPrice, POL/USD, ETH/USD, Base L1 fee oracle.
- `evidence/calculations.json` — all arithmetic, per-token sell gas/net, optimized subset, Base
  reconciliation, flashloan hypotheses and dossier errors.
- `evidence/SoheilRouter_ref.sol` — reference source of deployed router (matches dossier source).
- `evidence/UNVERIFIED.md` — unverified items and blockers.
