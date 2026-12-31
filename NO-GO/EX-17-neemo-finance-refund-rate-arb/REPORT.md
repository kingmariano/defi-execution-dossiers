# EX-17 — Neemo Finance — Soneium (nsASTR refund-rate vs DEX spread)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-22T00:22:29Z (Soneium block 32382099)
**Dossier:** `extractables/executable_now/EX-17-neemo-finance-refund-rate-arb.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`NeemoRefundManagerNsASTR` still pays a fixed `0.8686257 ASTR` per `nsASTR` (active=true, paused=false,
64,500.71 ASTR reserve), and Soneium pools still price nsASTR below that. But at live block 32382099
the optimized spread is only **8.646 ASTR gross = $0.0292** (1,725 ASTR in on Sonex fee-500 pool), not
the dossier's 10.93 ASTR; the pools have moved since the dossier pin and fees/liquidity are shallower.
After gas, acquisition and ETH-treasury repatriation the fresh all-in path is **−$0.12**; even an
attacker who already holds ASTR and repatriates the profit loses **−$0.017** (Relay minimum fee is
$0.0267 against a $0.029 edge). The extraction is one-shot (second loop reverts `LOSS`) and the gross
edge is 170x below the $5 threshold. **Decisive blockers: gross ceiling $0.0292 < $5, all-in net
negative, non-loopable, dust.** Package is complete for verification/reference only; do not broadcast.

## 1. Dossier re-derivation against live state

- Protocol / chain: Neemo Finance on Soneium (chain ID **1868**), pinned live block **32382099**
  (2026-12-22T00:22:29Z), vs dossier pin 32,350,475 (~31,624 blocks / ~17.6h earlier).
- Addresses verified on-chain:
  - `NeemoRefundManagerNsASTR` `0x87Fc20E38f158F088D0b66D7C626dA3f1AC238c6` runtime codehash
    `0xb5fad83eb52895978d690891a8049a0454849393584171c00fa3b16f940bc31d` (not a proxy,
    EIP-1967 slot 0; matches the verified source hash `6b5747c2...de2c016`).
  - ASTR `0x2CAE934a1e84F693fbb78CA5ED3B0A6893259441` codehash `0xd5086ad0...f6f11`.
  - nsASTR `0xc67476893C166c537afd9bc6bc87b3f228b44337` codehash `0x204b9096...71118`.
  - Sonex V3 ASTR/nsASTR fee-500 pool `0xA220915d382D249FCD60E340cCD26958B17345cA` codehash
    `0xab0fad17...bb14`; factory `0x3E4ff8662820E3dec3DACDb66ef1FFad5Dc5Ab83`; QuoterV2
    `0x715be426a0c8e0a14abc0130f08f06aa41b1f218` codehash `0x53b0538b...0eb`.
- Exact bug path in deployed verified source (`evidence/NeemoRefundManagerNsASTR.source.sol`):
  `requestRefund(uint256 _amount)` is `whenNotPaused`, has no caller allowlist, no TWAP, no per-user
  cap; it checks active/balance/allowance, computes
  `refundAmount = _amount * refundStatus.refundRate / 1e18`, transfers nsASTR in and ASTR out from
  its reserve. Live reads (raw in `evidence/rpc_reads.txt`):
  - `refundStatus()` = `(true, 868625700000000000, 179526095780430285503720612, 155940980615543303046867483)`
  - `paused()` = false; `owner()` = `0x5514A3afB43eC2828B27e005c64806BC2B718543`
  - manager ASTR balance = `64500710874046953132517` (64,500.710874046953132517 ASTR)
  - manager nsASTR balance = `179526195780430285503720612`; nsASTR totalSupply = `204345784506505693717065559`
  - pool slot0 sqrtPriceX96 = `85456074322856106361949676067`, tick 1513, liquidity
    `371109222838270572465045`; pool balances 57,447.477391462663220733 ASTR / 173,060.049640288457662936 nsASTR.
    Implied spot ≈ 0.8595 ASTR/nsASTR vs refund 0.8686257 (1.06% gross gap).
  - Pause controllers `0x0b43...d807` show PAUSE_ALL/PAUSE_DEPOSIT/PAUSE_WITHDRAW true, but the
    refund manager's own `paused()` is false and `requestRefund` is not gated by those controllers
    (fork execution succeeds).
- Is the bug still present/reachable? Yes: the manager is active, unpaused, rate unchanged, reserve
  64.5k ASTR; pool gap still positive. Fork at block 32382099 reproduces the atomic path
  (`evidence/live_fork_test.log`, `live_fork_test2.log`): 1,725 ASTR -> 1,995.849412075762439444
  nsASTR -> 1,733.646092658897601995 ASTR refund, gross +8.646092658897601995 ASTR. Negative controls:
  4,000 ASTR reverts `LOSS`; a second 1,725/2,000 ASTR round reverts `LOSS`
  (`evidence/negative_controls.txt`).

### Difference table (dossier vs live at block 32382099)

| Item | Dossier (block 32,350,475) | Live (block 32,382,099) | Difference |
|---|---:|---:|---|
| Refund active / paused / rate | true / false / 0.8686257 | true / false / 0.8686257 | unchanged |
| Manager ASTR reserve | 64,500.710874046953132517 | 64,500.710874046953132517 | unchanged |
| nsASTR totalSupply | 204,345,784.5065... | 204,345,784.5065... | unchanged |
| Pool spot ASTR/nsASTR | ≈0.8585 | 0.8595 (sqrtP 8.545607e28) | +0.12% (gap narrowed) |
| Optimal input / max gross ASTR | 2,000 ASTR / 10.9268 ASTR | 1,725 ASTR / 8.6461 ASTR | live max −23.4% |
| Profit at 2,000 ASTR | +10.9268 ASTR | +8.4290 ASTR | −2.4978 ASTR |
| Gross USD max (ASTR $0.00338151) | $0.0372 | **$0.02924** | −21.5% |
| Fresh all-in net USD | dossier implied +$0.018 to +$0.030 after gas only | **−$0.123** incl. acquisition/repatriation | dossier ignored bridge/swap round-trip and used old price/gap |
| Sibling nrETH route | "no positive WETH→nrETH route" | spot 0.6942 vs rate 0.69465585; live quote 0.001 WETH -> 0.001438677 nrETH -> refund <0.001 WETH (negative); no positive route | confirmed no route |

Dossier's path/accounting is directionally right (fixed rate, permissionless, atomic), but its
profit, optimal size, and net are stale/wrong: it did not price ETH→Soneium, ASTR acquisition or
chain→ETH repatriation, and its $0.018–$0.030 net ignored the ~$0.095 swap round-trip friction and
$0.027 minimum bridge fee.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Soneium (gas token is ETH):** canonical OP Stack native bridge via Superbridge:
  Ethereum `L1StandardBridge 0xeb9bf100225c214Efc3E7C651ebbaDcF85177607` → Soneium
  `L2StandardBridge 0x4200000000000000000000000000000000000010` (verified codehash
  `0xfa8c9db6...77998`). No bridge fee; source L1 gas only (~$0.01 at 62–75M wei base/priority);
  deposit usually a few minutes; no minimum. Fallback: Relay depository Soneium
  `0x4cD00E387622C35bDDB9b4c962C136462338BC31`; live quote 0.005 ETH in → 0.0049836687 ETH out
  (~$0.024 fee, seconds; `evidence/relay_quote_eth_to_soneium_0.005.json`).
- **ASTR acquisition on Soneium:** wrap ETH→WETH (predeploy `0x4200...0006`), swap on Kyo V3
  fee-3000 pool `0x38c5ecB00b719E52beF611ed48Bb2507b2C26344` (QuoterV2 `0x60eb...4026`):
  0.004 WETH → 1,735.985481473303400109 ASTR; cost $5.93117 vs spot $5.87025 (≈1% fee+impact).
  The Sonex ASTR/WETH fee-3000 pool is shallower (0.0045 WETH → 1,638 ASTR, ~17% loss);
  Kyo is the deepest live ASTR route (~$4.2k TVL; DexScreener snapshot in evidence).
- **Soneium → ETH:** swap profit/principal ASTR→WETH on Kyo (`1744.631574 ASTR -> 0.003955781061693383 WETH`,
  `$5.86560` from `$5.93117` cost), then Relay Soneium→Ethereum
  (`0x4cD00E...BC31`; live quote 0.003955781 ETH in → **0.0039317332 ETH out**, $5.83780;
  relayer+gas fee $0.03571, 0.61%) in seconds. Fallback: canonical OP withdrawal via
  OptimismPortal `0x88e529a6...fae92` (~7-day challenge + L1 prove/finalize gas, uneconomic for dust).
- **Net repatriated value:** fresh path = $5.83780 received − $5.93117 WETH cost − $0.01996 Soneium
  L2 gas − ~$0.010 L1 deposit gas = **−$0.1233**. Even repatriating only the $0.029 profit from an
  already-held ASTR position loses ~$0.017 because Relay's minimum relayer fee is ~$0.0267 and
  a 0.00002 ETH bridge outputs only 0.0000020628 ETH ($0.00306) — see
  `evidence/relay_quote_soneium_to_eth_0.00002.json`. Native 7-day bridge is worse for a $0.03 profit.

## 3. Private mempool / front-running

- Soneium is an OP Stack L2 with a **private mempool visible only to the Sequencer**; Soneium docs
  state transactions are executed in **priority fee order (highest fee first)**. There is no public
  mempool, no Flashbots Protect/MEV Blocker endpoint for Soneium, and no builder market. Exact route:
  submit directly to the Soneium sequencer RPC (`RPC_URL`, public `https://rpc.soneium.org`); use a
  sufficient priority fee; keep the swap + refund atomic in `NeemoArbExecutor.execute`.
- Copycat analysis: the opportunity is fully public (pool `slot0` + fixed `refundRate`); any state
  watcher can compute it and submit with higher priority fee. A front-run either captures the same
  dust or moves the pool through the refund rate so our tx reverts at `LOSS`/`MIN_PROFIT`. No
  private-builder exclusivity exists on Soneium; do not assume the tx is hidden. Mitigation is
  atomicity + minimum-profit guard, not privacy.

## 4. Flashloan feasibility

- **Atomic ASTR flashloan:** unnecessary — all-in working capital is **$5.96** (dust, far below
  $500); any flashloan fee would eat the $0.029 gross edge (e.g., a hypothetical 0.05% Aave-style
  fee on 1,725 ASTR = 0.8625 ASTR ≈ $0.0029, ~10% of gross, and no verified Soneium ASTR lender was
  found; provider UNVERIFIED).
- **Acquisition-only flashloan:** unnecessary and strictly worse than holding $6 of ASTR.
- **LP/receipt/PT-token flashloan:** no verified nsASTR lending/receipt market on Soneium; not needed.
- **Collateralized loop:** not applicable/uneconomic; the spread is one-shot and non-loopable, and
  borrow/loop costs exceed gross.
- **Non-atomic / cross-chain substitute:** bridge ASTR from Astar or buy on Kyo over separate txs;
  costs and time dominate the $0.029 edge. Best non-atomic is simply holding ASTR on Soneium already
  (no flashloan). Verdict: **unnecessary (capital is dust), fee $0, provider none**.

## 5. Minimum capital and loopability

- All-in minimum capital for the packaged atomic route (fresh from ETH treasury): 0.0040 WETH =
  $5.93117 + Soneium L2 gas ~$0.01996 + L1 deposit gas ~$0.010 = **$5.96** (fits $500 with $494
  headroom; no shortfall). If only the trade is counted with ASTR already held: 1,725 ASTR =
  $5.833 spot + ~$0.02 gas = $5.85.
- Loopability: **false**. Binding constraint is the fixed refund rate vs pool price; the first swap
  moves the pool through `0.8686257`, so the next immediate round reverts `LOSS`
  (`test_second_loop_unprofitable`). Profit per loop: 8.646 ASTR gross ($0.02924) — one shot;
  cumulative = same; decay = 100% after one execution (only re-arms if external traders push price
  back below the rate). Stop condition: built-in `LOSS`/`MIN_PROFIT` checks; second loop is
  unprofitable. Loop count: 0 repeatable loops (1 single extraction max).

## 6. Maximum profit and siblings

Optimized live size scan on Sonex fee-500 pool (fork block 32382099; full results
`evidence/live_fork_test2.log`): 1,650→8.6297; 1,700→8.6442; **1,725→8.6461 ASTR (max)**;
1,750→8.6444; 1,800→8.6301; 2,000→8.4290; 2,500→6.9210; 3,000→3.9817; ≥3,500 reverts `LOSS`.
Maximum extractable gross = **8.646092658897601995 ASTR = $0.02924** at ASTR $0.00338151.
Manager reserve (64.5k ASTR) is not the binding cap; pool depth is. Adding positive sibling pools
raises gross to 10.093 ASTR ($0.03413) but costs extra gas per swap and does not make the all-in
path positive; the primary pool single-shot is the net-best route.

### Sibling / duplicate table

| Target | Chain | Address | TVL / liquidity | Est. extractable (gross) | Status | Evidence |
|---|---|---|---:|---:|---|---|
| Sonex V3 ASTR/nsASTR fee500 (primary) | Soneium | `0xA220...45cA` | ~$683 (57.4k ASTR / 173.1k nsASTR) | 8.646 ASTR = **$0.02924** | live, fork-proven | `live_fork_test2.log`, `rpc_reads.txt` |
| Velodrome Slipstream clone ASTR/nsASTR fee100 | Soneium | `0xD756D54Ec07eb0dfd136c0D5749Cd22b67310066` | ~$528 (1,577 ASTR side) | 0.2128 ASTR = $0.00072 | live, fork-proven dust | `live_fork_test2.log`, `siblings.txt` |
| Sonus V2 ASTR/nsASTR (`swapFee()=30`) | Soneium | `0xd818B4DE18E7d657e24E7398631fE4Bc60F7810E` | ~$12 | 1.234 ASTR = $0.00417 | live, fork-proven dust | `live_fork_test3.log`, `siblings.txt` |
| Sonex V3 fee10000 (1%) | Soneium | `0xA64306cB7924936368a4fBA265e880625D3614a5` | $117 | negative (1,000 ASTR refund ~974 ASTR) | negative after 1% fee | `siblings.txt` |
| Sonex V3 fee100 / fee3000 | Soneium | `0x62f7...bfFc` / `0xba31...bB25` | zero / dust | 0 / negligible | zero liquidity / dust | `siblings.txt` |
| Sonefi V2 ASTR/nsASTR | Soneium | `0x5261ae3FC3Cc53f6Df36f37B11cf80b07FE2A366` | ~$20 | <= ~$0.0001 | 0.3%-fee test reverts/loss | `live_fork_test2.log` |
| NeemoRefundManagerNrETH + Sonex nrETH/WETH fee500 | Soneium | `0xcd032d5aAE626D97f6e6556e3f8F07B289FAC7Bd` / `0x6d8b...f61E` | WETH side 0.1859 WETH | 0 (quote 0.001 WETH → 0.001438677 nrETH → refund <0.001 WETH) | no positive route live | `rpc_reads.txt`, `siblings.txt` |
| Old/other refund managers | Soneium | `0x6114...c786`, `0xa6c5...08Bd` | 0 | 0 | inactive, zero balances | `rpc_reads.txt` |
| Astar CampaignRouter path | Astar | per dossier | n/a | 0 live | blocked ActionPaused per dossier; not re-queried | dossier / `unverified.txt` |

Duplicate/overlap check: `grep -ril "neemo\|nsASTR" extractables/` returns only EX-17; `pocs/INDEX.csv`
lists only EX-17 for Neemo; no other report overlaps.

## 7. Timing, locks and maturity

- No gate/epoch/oracle/lock: refund path is immediate and permissionless; best execution window is
  now while the pool is below the fixed rate. At block 32382099 it is live; it can disappear as soon
  as any bot trades the gap. No way to manufacture a larger gap permissionlessly; waiting is not
  economic. Maturity 0 days, no lock.
- Hypothetical dated calendar (for a fresh ETH treasury; NO-GO so not recommended):
  - T0 2026-12-22T00:22Z: preflight; bridge ~0.0041 ETH via Superbridge native (or Relay).
  - T0 + ~5–10 min: ETH arrives on Soneium; wrap/swap to 1,725 ASTR via Kyo; approve/deploy/execute
    atomic swap+refund (or use pre-positioned ASTR).
  - T0 + ~10 min: swap final 1,744.63 ASTR to 0.0039558 WETH; Relay Soneium→Ethereum (~seconds).
  - T0 + ~10–20 min: 0.00393173 ETH received on Ethereum; net **−$0.123**.
  - Native withdrawal alternative: ~7 days (≈2026-12-29) + L1 prove/finalize gas; strictly worse.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: refund manager paused/rate changed/upgraded or hidden guard | M | H (relative to $0.03) | Preflight reads active/rate/owner; atomic tx + MIN_PROFIT guard | Residual: manager owner/dev can pause/change rate before landing |
| Smart contract: pool swap revert/slippage/rounding | L | M | Fork-tested at pin; atomic helper; minProfit=8 ASTR; bounds ASTR_IN<=3000 | Residual: fork replay uses pinned state; live next-block state can move |
| Market: gap disappears / pool price moves | H (bots watch public state) | H (edge is $0.029) | Submit now/atomic; minProfit guard | Residual: extremely high chance a searcher takes it or gap vanishes |
| Execution: gas spike / tx reverted | M | M | Live gas preflight; EIP-1559 cap; guard reverts before loss | Residual: L2 base fee/priority spike can exceed $0.029 |
| MEV: copycat/priority ordering on private sequencer mempool | H | H | Direct sequencer RPC with adequate priority fee; atomic tx; no public mempool | Residual: no private builder; sequencer can reorder by priority fee |
| Bridge: Relay fee/minimum, native 7-day delay, contract risk | H (for dust) | H | Use native for deposit; do not repatriate dust; accumulate only | Residual: $0.0267 min fee > $0.029 gross; native 7-day withdrawal uneconomic |
| Regulatory/legal: token classification/KYC on-ramp | L | L | Permissionless DEX/contracts; no CEX/KYC needed | Residual: jurisdiction-specific; not material at $0.03 |
| Counterparty: Neemo admin / Sonex pool admin upgrade | L–M | H | Code hashes pinned; owner preflight; atomic execution | Residual: admin could pause/upgrade; refund manager owner not renounced |

Worst-case loss: with the packaged atomic route the trade itself cannot lose more than gas because
`LOSS` reverts; realistic worst case = L2 gas up to the forge max-fee estimate (~$0.037) + L1
deposit gas (~$0.01) + any swap round-trip if using non-atomic route (~$0.095 on $5.93) ≈ **$0.15**;
if using a non-atomic manual route and the manager pauses after the swap, up to the full ~$6 ASTR
capital could be stranded as nsASTR.

## 9. Execution package

- Files: `broadcast/README.md`, `run.sh`, `submit.sh`, `foundry.toml`,
  `src/NeemoArbExecutor.sol`, `script/NeemoArb.s.sol`, `unsigned_txs.json`,
  `calldata/execute_default.txt`.
- Default dry-run (no key, read-only sender with ASTR):
  `RPC_URL=https://rpc.soneium.org SENDER_ADDRESS=0xA0b7108f28b4449354152334E14140b7A6d2070B ./run.sh`
- Guarded broadcast: `CONFIRM_BROADCAST=YES PRIVATE_KEY` in env then `./submit.sh --broadcast`
  (script reads `PRIVATE_KEY`/`RPC_URL` from env; run.sh verifies chain 1868, active/unpaused/rate,
  balance, Quoter quote, and only passes `--broadcast` with explicit confirm).
- Preflight / expected output: `refundActive=true rate=868625700000000000 paused=false`;
  `quoted_nsASTR_out=1995849412075762439444`; `gross_profit_astr=8646092658897601995` (8.646 ASTR);
  forge simulation prints `SIMULATION COMPLETE...` and 3 txs (deploy/approve/execute), no broadcast.
- Abort conditions: wrong chain, inactive/paused manager, changed rate, insufficient ASTR, quote
  gross<=0, execute `LOSS`/`MIN_PROFIT`, gas spike. Private-mempool route: direct to Soneium
  sequencer RPC (no Flashbots/MEV Blocker for Soneium); priority fee ordering.
- Rollback/exit: execute is atomic; if deploy/approve land but execute reverts, ASTR stays in EOA
  and the helper holds nothing (revoke approval optional); if a manual non-atomic swap left nsASTR,
  retry `requestRefund` while active or sell back at a loss.
- Simulation evidence: `evidence/broadcast_dryrun.log`, `evidence/live_fork_test*.log`.

## 10. Verdict and reasoning

**NO-GO — category `no_go`.** Live state at block 32382099 has a real, permissionless, atomic
spread, and the fork reproduces it, but the economics decisively fail:
- Gross optimized ceiling **8.646 ASTR = $0.02924** at 1,725 ASTR (vs dossier 10.9268 ASTR at 2,000).
- Fresh all-in ETH-treasury net **−$0.123** (0.004 WETH $5.93117 → 0.0039558 WETH $5.86560 →
  Relay output $5.83780, minus $0.01996 L2 gas and ~$0.010 L1 deposit gas).
- Best-case packaged net even with ASTR already held and profit repatriated **−$0.017** (Relay
  minimum fee $0.0267 vs $0.0292 gross); kept on Soneium and not repatriated it is only +$0.0093
  gross-of-funding. One-shot (second loop reverts `LOSS`), no loops.
- The dossier's profit is stale and ignored acquisition/repatriation: live pool spot moved from
  0.8585 to 0.8595, optimal size fell from 2,000 to 1,725 ASTR, and max gross fell 23.4%.
- What would flip to GO: the pool gap would need to widen substantially so gross extraction clears
  $5 (roughly >$5.10 after ~$0.10 costs and fees), or manager refund rate would need to rise
  materially while pools stay shallow below it, with a deep ASTR acquisition/repatriation route
  (e.g. >$5k liquidity at <0.5% round-trip cost). Neither is true at block 32382099.
- Residual caveats for parent: `max_profit_usd` in `verdict.json` is the best-case **all-in net**
  (−$0.017) with packaged atomic helper; the gross optimized ceiling ($0.02924) is recorded in
  blockers/report. All fiat conversions use DefiLlama snapshots; live execution quotes may drift.

## 11. Evidence index

- `evidence/pinned_block_32382099.json` — raw Soneium block header (hash 0x23e281...0a2, timestamp 1797898949).
- `evidence/rpc_reads.txt` — raw chain-id, refundStatus/paused/owner/balances/supply, pool slot0/liquidity/balances,
  code hashes, pause controllers, nrETH/old managers, gas oracle, QuoterV2 and Kyo quotes.
- `evidence/siblings.txt` — all Sonex pool fees/balances, Velodrome/Sonus/Sonefi pools, nrETH pool reads/quotes.
- `evidence/defillama_prices.json`, `dexscreener_*.json` — price/liquidity snapshots (ASTR $0.0033815088 at ts 1797898985; ETH $1482.7917134 at ts 1797899005).
- `evidence/relay_quote_*.json` — Relay Soneium↔Ethereum fee/output quotes; `evidence/bridge_docs.md` — Superbridge/OP/Sonex/Kyo/mempool source notes.
- `evidence/live_fork_test.log`, `live_fork_test2.log`, `live_fork_test3.log` — Foundry fork tests at block 32382099 (positive, size scans, sibling pools, gas, negative controls).
- `evidence/fork_tests/` — exact fork test sources (`NeemoLive*.t.sol`, `ArbExecutor.sol`, `V2Executor.sol`); `prior_NeemoArbProof.t.sol` — prior dossier PoC.
- `evidence/NeemoRefundManagerNsASTR.source.sol`, `NeemoRefundManagerNrETH.source.sol` — verified source copies; source sha256 `6b5747c2ab78059e7d8d5c58cd36489a42f19f3c4593488afb1588c36de2c016`.
- `evidence/broadcast_dryrun.log` — exact `run.sh` dry-run output (3 txs simulated, no broadcast).
- `evidence/calculations.txt`, `negative_controls.txt`, `unverified.txt` — arithmetic, controls, UNVERIFIED blockers.

**UNVERIFIED blockers (exact):** Soneium private sequencer orderflow/competitor ordering (no public
mempool feed); actual bridge transfers not executed (API/doc quotes only); router acquisition/sale
transactions not fork-executed end-to-end (QuoterV2 exact view quotes used); native withdrawal
prove/finalize gas/timeline not simulated; GasPriceOracle `getL1Fee` returned a constant
1,568,181,959 wei for tested payloads so exact L1 data fee is not independently verified (<$0.001);
off-chain USD prices are snapshots; Astar CampaignRouter path not re-queried live.
