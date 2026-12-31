# EX-115 — OpenWorld Farm — Arbitrum One

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH (bug/fork-proven; economics verified) · **State checked at:** block 536,380,000 (2026-12-24T19:44:13Z)
**Dossier:** `extractables/executable_now/EX-115-openworld-farm-whitelist-bounty.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

OpenWorld Farm's 16 Arbitrum worker proxies have **unauthenticated `setReinvestorOk`/`setRebalanceeOk` setters** (missing `onlyOwner`). Any EOA can self-whitelist and call `reinvest()`/`rebalance()` to collect caller bounties paid from worker LP fees with zero principal. The bug is live at fresh pin 536,380,000 (all 16 worker implementation slots match the dossier; all unpaused; 15 reinvest / 11 rebalance calls succeed on fork) and requires only gas.

**Expected net now: $3.59** — live fresh-pin gross across all 16 workers is **$3.897634**; optimising to the 8 positive-net reinvest-only calls gives **$3.834653 gross − $0.205945 L2 gas − ~$0.04 swap/bridge-to-ETH = $3.588708 net**. Every rebalance bounty is below its gas cost; second immediate calls pay 0 (no atomic loop). Because expected net is **below the $5 GO floor** (and gross $3.83 is only ~$1.4 short), the verdict is **NO-GO (`no_go`)**, not because the bug is false but because current extractable value is sub-threshold. `min_capital` is only **~$0.52** (Across min deposit + gas); no flashloan/principal is needed.

## 1. Dossier re-derivation against live state

- Chain: Arbitrum One, chain id **42161**. Fresh pin **536,380,000**, hash `0xb4299559611dfbd315d1f281f33f642a413fe984c03db2dab043b93c84583c35`, timestamp **1798141453**, base fee **20,016,000 wei**, L1 block 0x1977251. Dossier pin 536,000,000 (hash `0x577ef857...`, ts 1798035989, base fee 20,036,000) → fresh delta 380,000 blocks / 105,464 s (~29.3 h).
- All 16 worker proxies (code size **1,159 B** each) and 5 interest-bearing vault proxies (1,159 B) are live with **identical EIP-1967 implementation slots** to the dossier (`evidence/fresh_state_raw.json`, `evidence/vaults_pin_raw.json`). Worker implementation cluster code size is 14,983 B (e.g., W2 impl 0xf0d71b63f025b022fa1d2b2be089c2ab44c415ff).
- Live state for all 16 workers: `owner()` is protocol owner `0x0932d85EF9e9071A19e3278706DB061bCDe0d17d` (W10/W11 owned by deployer `0x7789f7618ac8d977547deb3ac8880ff17dfe00b9`; W13 owned by oibOPEN vault) and `operator()` is the relevant oib vault; **none is the attacker**; all `paused()==false`; all `okReinvestors(attacker)==false`, `okRebalancees(attacker)==false` at pin.
- Bug path confirmed on deployed bytecode at fresh pin: `setReinvestorOk(address[],bool)` selector `0x239e050f` and `setRebalanceeOk(address[],bool)` selector `0x44c4126a` succeed from unprivileged `0xBEEF`; `reinvest()` (`0xfdb5a03e`) and `rebalance(int24,int24,uint256)` (`0x38cfc17f`) revert before whitelisting (`0103`/`0104`) and pay the caller after whitelisting. All other privileged functions tested (`setStrategyOk`, `setTreasuryConfig`, `setTWAPConfig`, `setWithdrawLockTime`, `setPositionId`, `pause`, `unpause`) revert `Ownable: caller is not the owner`; `work`/`liquidate` revert `0102` (operator-gated). Profiler/ABI selectors in `evidence/explore_fork.log` and `fresh_state_raw.json`.
- Fresh-pin fork PoC (`PoCFinalTest.testPoC_selfWhitelist_reinvest_rebalance_allWorkers`, block 536,380,000): **PASS**, gas 30,131,573; 15 reinvest successes, 11 rebalance successes; pre-whitelist reverts and owner/operator assertions pass. Token totals: USDC `894,120` raw (0.894120), USD₮0 `1,359,282` raw (1.359282), WETH `1,066,308,163,443,362` wei (0.001066308), ARB `12,034,569,306,180,262` wei (0.012034569), WBTC `16` raw (0.00000016), DAI `258,816,181,116,185` wei (0.0002588). At historical prices (ETH $1,534.07, ARB $0.105662, BTC $48,333, USDC $0.99977, USDT0 $0.99955, DAI $0.99982) total gross = **$3.897634**.
- Dossier difference table (`evidence/reconciliation.json`): dossier gross $3.852927 at block 536,000,000 vs fresh **$3.897634** (+1.16% drift; W2 reinvest USDC 827,614 → 833,419 raw); dossier gas 30,111,403 vs fresh PoC 30,131,573; base fee 20,036,000 → 20,016,000; ETH $1,511 → $1,534. Dossier net ~$2.94 after L2 gas vs fresh all-worker net $3.045 before L1/exit; optimized reinvest-only net **$3.588708** after exit/bridge. Dossier's "L1 data fee a few cents" is overstated: NodeInterface `gasEstimateL1Component` returns 630 L1 gas × 2,727,572 wei ≈ **$0.000003** (`evidence/nodeinterface_l1fee_raw.json`). Dossier did not report that second reinvest/rebalance calls pay 0; fork `ExploreTest` shows no same-state loop and extreme rebalance ticks revert. Legacy suite/0xec458 GMX vault are different code/products, not same-bug siblings.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Arbitrum:** Gas token is native ETH (same asset; no gas-token swap needed). Fast route **Across** live quote (`evidence/across_quotes.json`): `0.01 ETH` ($15.34) → Arbitrum native ETH, `estimatedFillTimeSec=2`, `totalRelayFee=0.000005453016347501 ETH` (~$0.0084, 0.055%); `0.02 ETH` → fee 0.000006440516347501 ETH; `limits.minDeposit=0.000323762901951642 ETH` (~$0.50), spoke pool L1 `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Arbitrum spoke `0xe35e9842fceaCA96570B734083f4a58e8F7C5f2A`. Fallback: canonical Arbitrum One bridge (L1 Delayed Inbox `0x4Dbd4fc535Ac27206064B68FfCf827b0A60BAB3f`, L1 gateway/router `0x8315177aB297bA92A06054cE80a67Ed4DBd7ed3a`, ~10–15 min standard, L1+L2 gas), or Relay/LI.FI aggregator. Minimum capital ~$0.52 covers Across min deposit + fee; only $0.206 gas is consumed by the optimized reinvest sweep (dust remains on Arbitrum).
- **Arbitrum → ETH:** Bounty tokens are already liquid on Arbitrum: WETH can be unwrapped to ETH; USDC/USD₮0 (~$2.2 of gross) swap to WETH/ETH on deep Uniswap v3 pools at ~0.01–0.05% fee (<$0.01 slippage/fee; Arb gas ~$0.01), then bridge native ETH back via Across live quote: `0.003 ETH` → Ethereum ETH, `estimatedFillTimeSec=6`, `totalRelayFee=0.000014511110422792 ETH` (~$0.0223, 0.48%). Fallback: Relay/LI.FI; canonical 7-day bridge not economic for ~$3.6; CEX withdrawal not economic. Net repatriated ≈ gross $3.834653 − gas $0.205945 − swap/bridge ~$0.04 = **$3.588708**.
- Funding cost is immaterial (<$0.02) and capital fits $500 by >900×.

## 3. Private mempool / front-running

- Arbitrum One is an Arbitrum Nitro L2 using a sequencer; **no Flashbots Protect / MEV Blocker / private builder relay is verified for chain 42161**. Transactions sent directly to the sequencer RPC do not sit in a public Ethereum-style mempool, but calldata is visible once sequenced and copycats can call the same public setters/reinvest. Mitigation: submit directly to Arbitrum sequencer (`RPC_URL`/`PRIVATE_RPC_URL` env only), pre-sign and send promptly, or batch the 8 workers in one executor-contract tx to shrink the window; the exploit requires zero principal, so a copycat race can only take the same unpaid bounties and does not risk principal. Worst case loses gas (~$0.21 optimized / ~$0.85–$0.93 all-worker).

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** **unnecessary — no asset is required.** The caller bounty is paid in WETH/USDC/USD₮0/ARB/WBTC/DAI by the worker to `msg.sender`; the only capital is native ETH for gas. Gas cannot be flashloaned (paid from sender ETH balance before/irrespective of loan repayment); a WETH flashloan would add a repayment leg and cannot reduce gas. Exact capital: optimized 8-worker sweep uses **6,707k gas** (call gas + 16×21k tx overhead) × 20,016,000 wei = **0.00013426 ETH = $0.205945**; all-16 sweep measured fork gas 30,131,573 calls + overhead = **~$0.85–$0.93**.
2. **Acquisition-only flashloan:** not applicable; attacker acquires no token/position — tokens are paid as caller bounties.
3. **LP/receipt/PT token flashloan:** not applicable; no LP/receipt/PT token is needed or held.
4. **Flashloan + collateralized loop:** not applicable; no principal at risk, no loop. Second immediate reinvest/rebalance calls succeed but pay **0** (fork `ExploreTest`); repeating requires new fee accrual.
5. **Cross-chain / non-atomic substitute:** fund native ETH on Arbitrum from Ethereum via Across/Relay/canonical bridge ($0.50 min deposit; no lock); no flashloan involved.
6. **Determination:** **unnecessary (zero-principal, gas-only)** with exact numbers; `flashloan_feasible=false` in `verdict.json` means no flashloan is used/needed (not that no lender exists). `flashloan_provider` records none required; `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- Minimum upfront capital: **~$0.52** (Across min deposit 0.00032376 ETH ≈$0.50 + ~$0.008 fee; optimized gas $0.206 is paid from that ETH; no token principal, no lock). Fits the $500 budget with >900× headroom. Zero-principal caller bounty means no bridge/swap capital is needed except gas.
- Maximum net now: optimized reinvest-only on workers indices **0,1,2,3,4,5,11,12** (W0 0x7f9c…, W1 0x7b4E…, W2 0xd9d2…, W3 0x4eD4…, W4 0xcE4A…, W5 0xF1Ac…, W11 0x75F8…, W12 0x629b…). Per-worker gross/net: 0 $0.217959/$0.192496; 1 $0.833228/$0.806030; 2 $1.081491/$1.058220; 3 $0.601375/$0.574461; 4 $0.031957/$0.006976; 5 $0.754002/$0.726324; 11 $0.283149/$0.260139; 12 $0.031492/$0.004062. Total gross **$3.834653**, gas **$0.205945**, net before exit **$3.628708**, net after exit/bridge **$3.588708**.
- All-16 sweep: gross $3.897634, measured call gas 30,131,573 (27.8M measured loop gas + tx overhead; $0.853 with overhead) → net before exit $3.045; rebalances and low-bounty workers are net negative because each rebalance costs ~1.15–1.45M gas ($0.038–$0.041) while paying $0.0000–$0.0066. Skip them.
- **Loopability: false / 0 current loops.** `testDoubleCallsW2` at head: `reinvest2 ok` and `rebalance2 ok` but paid 0 tokens; `testExtremeRebalanceW2`: ranges at current pool tick or far away revert, only normal `t±100` works; no same-state repeat. Profit grows only with new Uniswap fee accrual/time; stop condition: skip any worker whose new pending bounty ≤ its gas cost (~$0.025–$0.040). No lock/maturity (0 days).

## 6. Maximum profit and siblings

- Live-liquidity/state-capped maximum = **$3.588708 net** (8 reinvest-only calls, exit/bridge included), determined by current pending LP fees and gas. All 16 worker calls were exercised on a fresh fork; gross all-worker $3.897634; no deeper LP drain via arbitrary tick (reverts) or amountOutMinimum=0 sandwich material enough to reach $5 (normal worker swaps are tiny in deep pools; extreme ticks revert). Dossier's secondary sandwich note is at most dust and UNVERIFIED beyond trace; not counted.
- Sibling table:

| Target | Chain | Address | TVL / gross pending | Est. extractable net now | Status | Evidence |
|---|---|---|---:|---:|---|---|
| Worker W0/W1/W2/W3/W4/W5/W11/W12 (optimized) | Arbitrum 42161 | `0x7f9c…`, `0x7b4E…`, `0xd9d2…`, `0x4eD4…`, `0xcE4A…`, `0xF1Ac…`, `0x75F8…`, `0x629b…` | gross $3.834653 | **$3.588708** | live, missing onlyOwner; fork-proven | `fresh_state_raw.json`, `calculations.json`, `fork_fresh_poc.log` |
| Remaining 8 workers (0x6A69,0x570c,0xcF7D,0x2dA7,0x0000,0x234a,0x4614,0x01E4) | Arbitrum | see `fresh_state_raw.json` | gross $0.062981 | $0 (gas > bounty; skip) | same impl/state; low/zero fees | `calculations.json` per_worker_economics |
| 5 oib vaults (oibWETH…oibUSDCe) | Arbitrum | `0xA9e6…`, `0xb466…`, `0x50a3…`, `0x1Ca8…`, `0x71Cf…` | vault TVL ~$441–469 | $0 from this bug | impl slots unchanged; no caller-bounty function identified | `vaults_pin_raw.json` |
| Legacy v1 proxies / 0xec458 GMX-fork perp vault | Arbitrum | e.g., 0x66e041… (6.3366 USDCe), 0x3dfaf… (0.0098 USDCe), 0xec458… (~$275 mixed) | ~$281 legacy tokens | $0 from this bug | different impls (0x2e4bb0/0xf7a1d604; GMX vault); no missing onlyOwner setReinvestorOk path | `fresh_state_raw.json`, reconciliation |
| Cross-chain deployment | other chains | none found | — | 0 | addresses map only Arbitrum; no sibling cluster | `addresses/openworld-farm.json` |

- Duplicate/overlap: `pocs/INDEX.csv` has only EX-115 OpenWorld Farm; prior EX-01–EX-83 reports and other campaign repos have no overlap. Legacy address scan used Multicall3 over all 162 legacy/peripheral addresses; 4 nonzero found, none sharing this code path.

## 7. Timing, locks and maturity

- No oracle/epoch/keeper/victim gate: bounties are pending in worker LP positions and claimable immediately by any unprivileged EOA. Fee accrual is continuous with Uniswap trading volume; there is no lock or cooldown on `reinvest`/`rebalance` beyond the whitelist setter (which anyone can call).
- Maturity: **0 days**, no maturity date. Execution calendar: T0 fund ETH on Arbitrum if needed (Across ~2 s); T0+seconds call `setReinvestorOk([caller],true)` + `reinvest()` on the 8 positive workers (or one batch); T+~1 min swap stables→ETH + Across back (~6 s); total <5 minutes. Re-evaluate/stop: if new bounty per worker ≤ gas, stop; current state one pass only (second call pays 0). If fee accrual later raises gross > ~$5.5–$6, re-run analysis (what would flip verdict).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: worker/vault proxy upgrade, pause, owner removes whitelist before tx | M | L | Recheck impl slots/owner/paused/code at fresh pin; fresh address each time; race owner cannot prevent fresh addresses | Owner can censor specific address; cannot fix setter while live |
| Smart contract: reinvest/rebalance revert (`0103`/`0104`/`0110`/`0111`/`SPL`) on some workers | M | L | Skip reverting/low-bounty workers; test fork; submit optimized 8 only | Wasted gas if state/ticks drift; bounded ~$0.02/worker |
| Market: token price moves between claim and swap/bridge (WETH/ARB/USDC) | L | L | Immediate swap/bridge; stablecoins dominate $2.25 of gross; small size | Price risk <$0.05 |
| Execution: RPC/sequencer failure, nonce, key handling, partial sweep | M | L | Dry-run script; preflight code/state; read key only from env; retry remaining workers | Gas loss only; no principal |
| MEV/front-running: copycat sees public setters/reinvest and races bounties | H | L | Direct sequencer, pre-sign, optionally single batch executor; zero principal | Copycat may take bounties; lose only gas |
| Bridge: Across/Relay failure/delay/counterparty risk on ETH in/out | L | L | Across live quote failover Relay/LI.FI/canonical bridge; small amount; verify receipt | Bridge loss limited to <$1 |
| Regulatory/legal: sanctions/KYC/withdrawal restrictions; DeFi bounty characterization | L | L | Self-custody; small value; no CEX needed; legal review if large | Negligible at <$4 |
| Counterparty/admin: owner/deployer keys, vault operators, upgradeable proxies | L | M | No admin path used; monitor; no principal deposited | Admin could upgrade/pause to stop future claims |
| Token behavior: USDC/USD₮0/USDT blacklist or fee-on-transfer (standard tokens; no fee) | L | L | Use standard tokens; swap promptly; check balances | Freeze risk only on ~$2.25 stables |
| Economics/threshold: net now $3.59 < $5 GO floor | H | H | Re-evaluate only when cumulative fee accrual raises gross >~$5.5–$6.0; skip negative rebalances | Current NO-GO |

**Worst-case loss:** gas only — optimized **$0.206** (all-worker ~$0.853–$0.93) plus bridge funding fee <$0.02; no principal deposited or borrowed. If a batch executor contract is deployed, deployment gas adds a few dollars and is not justified at $3.6 gross; use EOA txs.

## 9. Execution package

- Files: `broadcast/OpenWorldReinvest.s.sol` (self-contained Foundry script; reads `PRIVATE_KEY` via `vm.envUint`, `WORKER_SET` default `optimized` / optional `all`, `INCLUDE_REBALANCE` default 0; verifies chain id 42161, non-privileged caller, worker not paused; loops optimized worker indices 0,1,2,3,4,5,11,12 calling `setReinvestorOk([caller],true)` then `reinvest()`; `vm.startBroadcast(pk)` only inside run), `broadcast/run.sh` (dry-run default; `--broadcast` delegates to submit), `broadcast/submit.sh` (requires `CONFIRM_BROADCAST=YES` and `PRIVATE_RPC_URL`), `broadcast/foundry.toml`, `broadcast/unsigned_txs.json` (16 unsigned setter+reinvest templates for optimized workers; no signatures/keys), `broadcast/README.md`.
- Commands (run from `execution-campaign/reports/EX-115-openworld-farm-whitelist-bounty/broadcast`):
  ```bash
  export RPC_URL=https://arb1.arbitrum.io/rpc   # public Arbitrum RPC; env var, no key in files
  export PRIVATE_KEY=<dummy key for dry-run or real key only in your shell>
  ./run.sh --dry-run                            # sends nothing; simulates 16 txs for 8 workers
  WORKER_SET=all INCLUDE_REBALANCE=0 ./run.sh --dry-run   # optional full 16 reinvest-only simulation
  CONFIRM_BROADCAST=YES PRIVATE_RPC_URL=<direct Arbitrum sequencer RPC> ./submit.sh --broadcast
  ```
- Preflight: chain id 42161; caller not owner/operator; worker not paused; code present; dry-run logs show 8 workers / 16 txs simulated with gas limits ~69k setter, ~700–900k reinvest and `SIMULATION COMPLETE` (`evidence/broadcast_dryrun.log`). Abort on wrong chain, privileged sender, paused/upgraded worker, or if expected net < $5 (current NO-GO). Private mempool: no verified private relay on Arbitrum; use direct sequencer RPC or optional batch executor. Rollback/exit: each whitelist/reinvest is independent; if a worker reverts skip it; swap WETH/USDC/USD₮0 to ETH and bridge via Across; no funds locked.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive verified blocker: **expected net now $3.588708 < $5 GO floor** (gross $3.897634 all-worker / $3.834653 optimized; gas $0.205945 optimized; exit/bridge ~$0.04). Bug is live, unprivileged, fork-proven at fresh pin 536,380,000 (all 16 workers tested) and capital requirement is only ~$0.52, but profit is below threshold; every rebalance is net negative; second calls pay $0; no loop. Dossier's $3.852927 gross / ~$2.94 net was approximately correct but also below $5, and its "L1 fee a few cents" is negligible. What would flip verdict: new LP fee accrual / trading volume increasing claimable gross to >~$5.5–$6 (net ≥$5) at a later pin; re-run fresh fork + this package, or if owner whitelists/another bug amplifies value. Residual caveats: no verified private mempool relay; source of current worker impls unverified but fork executes deployed bytecode; owner can censor an address (fresh address bypasses); secondary sandwich dust not counted.

## 11. Evidence index

- `evidence/fresh_state_raw.json` — fresh pin 536,380,000 block/hash/timestamp/base fee, all 16 workers' code size/keccak, EIP-1967 impl slot, owner/operator/paused/ok-mapping/pending/token/pool/tick raw calls.
- `evidence/fork_fresh_poc.log` — fresh-pin PoCFinalTest PASS (30,131,573 gas; 15 reinvest/11 rebalance; token totals).
- `evidence/explore_fork.log` — head-fork supplementary tests: per-worker gas, double-call zero payout, extreme rebalance reverts.
- `evidence/calculations.json` — exact per-worker/token/USD, optimized selection, gas, exit/bridge, net $3.588708.
- `evidence/across_quotes.json`, `evidence/nodeinterface_l1fee_raw.json`, `evidence/vaults_pin_raw.json`, `evidence/prices.json`, `evidence/reconciliation.json`, `evidence/unverified.md`.
- `evidence/broadcast_dryrun.log` — guarded 16-tx dry-run at chain 42161; no broadcast. UNVERIFIED: private mempool relay, unrelated legacy/GMX contract risks, secondary sandwich quantification, future fee accrual.
