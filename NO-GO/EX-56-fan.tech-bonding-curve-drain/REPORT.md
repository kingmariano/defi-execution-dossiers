# EX-56 — fan.tech (FanTech v0.3.0) — Mantle

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-22T01:02:52Z (Mantle block **104,885,530**; live head 104,886,341 at collection)
**Dossier:** `extractables/executable_now/EX-56-fan.tech-bonding-curve-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The bug is real and live on Mantle: `FanTech` v0.3.0 `getSellPrice` caps a sell at the entire
`pool.value` after `_getSupply` desyncs from real `supplyOf`. At live block **104,885,530** all
three vulnerable pools still have exactly the dossier state (supply=2; values 0.99491178 /
0.98897497 / 2.52634163 MNT) and codehashes are unchanged. A single atomic constructor
transaction buys/sells the three pools and returns **1.805405537960697912 MNT** gross
(**$0.34555**); after 726,921 gas at 50 gwei (**0.0363462 MNT = $0.00696**) net in-kind is
**1.769059487960697912 MNT = $0.33859**; full Relay exit to ETH costs ~7.9% and yields
**$0.31402** at pinned ETH. **NO-GO: real live bug but net extractable value is dust
(~$0.31 after exit), far below the $5 threshold, and one-shot/unloopable.** Minimum capital
9.02 MNT working + gas (~$1.73–$1.79), far below $500, but profit is capped by the three tiny
pools.

## 1. Dossier re-derivation against live state

- **Protocol / chain:** fan.tech (`FanTech v0.3.0`), Mantle mainnet (chain ID 5000).
- **Pinned block:** **104,885,530** (`0x0258c0506b99d1fa1e0da0d33b26494e3ce007ff7931182257e58fba2dbc7e27`,
  timestamp `1797901372` = 2026-12-22T01:02:52Z, baseFeePerGas `50,000,000,000` wei = 50 gwei,
  gasLimit 60,000,000, gasUsed 46,299). Chain alive; head advanced 104,885,530 → 104,886,341
  during collection (`evidence/liveness.json`).
- **Addresses / code:**
  - Proxy `0x53167401aeebFf5677C31E1DDA945628422D7Ed2`, EIP-1967 impl slot =
    `0x20Aa28a1F66A6cBd97dE8EB1907a5643Eef7A108`, admin slot = `0x6018536f5b58f6c1b550f6650f0b9127f3e59d0c`.
  - Proxy runtime 2,227 bytes, codehash `0x4d9be648c5bf39973670d9f8b481d5d0b971e6a2db2deccc6b98cde21c5dd83e`;
    impl runtime 16,043 bytes, codehash `0x16bc16a86b92048746ce3c281e8c260eebcd63fc08c2734ccf843bec5b68e18a`.
    Both codehashes identical at pinned block 104,885,530 and dossier block 104,873,971
    (`evidence/rpc_reads.json`).
  - `version() = "0.3.0"`, `owner() = 0xA6B6Fd8bC4A063805bd1174cf3902e3e6b2368E3`; contract balance
    **42,088.351151466623480533 MNT** (matches dossier). Companion Gift proxy
    `0xD42A821E584513e18cFB77e56Bf635C551dE5D63` holds 50,949.4 MNT (separate, solvent).
- **Exact bug path:** `getSellPrice(subject, amount)` derives `_supply = _getSupply(realSupply, pool.value)`;
  when `pool.value` is high relative to curve norm for `supply=2`, the loop returns a larger
  effective supply, the computed price exceeds `liquid`, and `if (price > liquid) price = liquid`
  caps the sale at the **whole pool value**. `buyShares` uses the same desynced effective supply
  to price the buy cheap. Evidence at block 104,885,530:
  - **P1** `0xd1ECf659e88d0195Dc59B5F888aFa375394642f4`: supply 2, value 994,911,782,935,272,739 wei;
    `getBuyPriceAfterFee(1)=1.98 MNT`, `getSellPrice(1)=0.8 MNT`, after buy (supply 3, value
    2.812911782935272739 MNT) `getSellPrice(1)=2.812911782935272739 MNT` (entire pool),
    `getSellPriceAfterFee(1)=2.531620604641745467 MNT` → net **+0.551620604641745467 MNT**.
  - **P2** `0x21A9fD1AE8FdC6ac2b794ecb35A8a7D618DEEC38`: supply 2, value 988,974,965,981,579,548 wei;
    same path → net **+0.546277469383421595 MNT**.
  - **P3** `0x4B4B306A8a7FFDdaa1808e462f220702c67b8DD6`: supply 2, value 2,526,341,626,595,034,275 wei;
    two buys cost 3.52 + 5.50 MNT (supply 2→3→4, value 10.808341626595034275 MNT); selling 2
    shares pays 9.727507463935530850 MNT → net **+0.707507463935530850 MNT**.
  - Total gross = **1.805405537960697912 MNT**. Fork replay at block 104,885,530 reproduces
    exactly in a single atomic constructor (`evidence/atomic_ctor_fork.log`) and via multi-tx
    helper (`evidence/fork_test.log`).
- **Is the bug still present / path reachable?** Yes. Both codehashes/slots unchanged; contract
  balance and all three pool states identical to dossier; public `buyShares`/`sellShares` with no
  role/allowlist; `tx.origin` not restricted; `buyShares`/`sellShares` can be called in one
  contract creation. Negative controls: four high-value pools S0–S3 all return negative round
  trips (-49, -36, -12.96, -7.84 MNT); repeat on P1 after drain loses 0.16 MNT; k=1,3,4,5 on P3
  lose 0.64, 1.164, 3.609, 6.703 MNT; underpay/zero-sell/admin calls revert.

**Difference table (dossier vs live):**

| Claim | Dossier (pin 104,873,971) | Live (pin 104,885,530) | Difference |
|---|---|---|---|
| Proxy/impl codehashes | 4d9be6… / 16bc16… | identical | unchanged |
| Proxy MNT balance | 42,088.351151466623480533 | identical | unchanged |
| P1/P2/P3 supply & value | 2 / 0.99491178; 2 / 0.98897497; 2 / 2.52634163 | identical | unchanged |
| Gross profit | 1.805405537960697912 MNT | identical | unchanged |
| MNT/USD | $0.187427 | $0.191395946 (DefiLlama 2026-12-22) | +2.12% |
| Gross USD | $0.33838 | **$0.34555** | +$0.00717 |
| Gas model | 1.5M gas at 50 gwei = 0.075 MNT; net $0.3243 | atomic ctor 726,921 gas = 0.03634605 MNT; in-kind net $0.33859, full exit $0.31402 | cheaper single tx; still dust |
| Exploitable pool count | text says "2 of 7,441" in Risks but lists 3 pools (P1/P2 one-buy, P3 two-buy) | all 3 pools live and profitable | dossier count typo; 3 pools |
| Source verification | verified v0.3.0 | explorer fetch 502/API key; bytecode behavior fork-verified | source fetch blocked in run |
| Siblings | other FanTech legacy contracts? not mapped | 28 old FanTech/Gift contracts/proxies live; all non-canonical FanTech balances 0 | no additional funded sibling |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Mantle:** Relay API primary. Live quotes saved in `evidence/bridge_quotes.json`:
  - `0.001 ETH` via Ethereum origin contract `0x4cd00e387622c35bddb9b4c962c136462338bc31` (selector
    `0x49290c1c`) → **7.516094127817013584 MNT** ($1.4472), impact **-2.21%**, quoted time `4`
    (Relay `timeEstimate`).
  - `0.01 ETH` → **76.501937972409701235 MNT** ($14.7303), impact **-0.47%**, time `4`.
  - Minimum quoted input = `0.001 ETH`; route deposits to relayer which swaps to native MNT on
    Mantle via `nordstern` router.
- **Gas token acquisition:** MNT is native on Mantle. Need 9.02 MNT working + 0.036346 MNT gas =
  **9.056346 MNT** (~$1.733 in MNT; ~$1.788 if acquired from ETH at the 0.001 ETH Relay rate).
  Using `0.002 ETH` (or 0.01 ETH) funds the trade with leftover MNT that is repatriated with
  profit. Fallback: canonical Mantle bridge `L1StandardBridgeProxy`
  `0x95fC37A27a2f68e3A647CDc081F0A89bb47c3012` (Ethereum) / `L2StandardBridge`
  `0x4200000000000000000000000000000000000010` (Mantle), OptimismPortal
  `0xc54cb22944F2bE476E02dECfCD7e3E7d3e15A8Fb`, L1 MNT `0x3c3a81e81dc49A522A592e7622A7E711c06bf354`,
  WMNT `0x78c1b0C915c4FAA5FffA6CAbf0219DA63d7f4cb8` (deposit minutes; withdrawal 7-day challenge).
  Alternative CEX withdrawal of MNT to Mantle.
- **Mantle → ETH:** Relay origin contract on Mantle
  `0x6328ea02d28131e58b28e55c6258258a30d90e05` (selector `0xcd6e13f7`):
  - `1.805405537960697912 MNT` → **0.000216367212789946 ETH** (~$0.320213), impact **-7.89%**,
    quoted time `5`.
  - `2 MNT` → **0.000241571866951186 ETH** (~$0.357514), impact **-7.16%**.
  - Exact quote for post-gas 1.769059487960697912 MNT hit HTTP 429; linear interpolation between
    the two live anchors gives **0.00021165952681174938 ETH ≈ $0.314018** at pinned ETH
    $1483.598444 (UNVERIFIED exact quote; bounded by anchors).
  - Fallback: swap MNT→USDC on Mantle DEX then bridge via Relay/canonical (canonical withdrawal
    7-day challenge); CEX MNT deposit/withdraw.
- **Net repatriated value after all costs:** **$0.31402** (in-kind net **$0.33859**). Cross-chain
  route exists but consumes ~7–8%; both values are dust.

## 3. Private mempool / front-running

- **Non-EVM-like L2 ordering:** Mantle is an EVM OP-stack-derived L2 with a centralized sequencer
  and **no public mempool**; there is no Flashbots Protect/MEV Blocker endpoint on Mantle.
  Mitigation: submit directly to the Mantle sequencer RPC (`https://rpc.mantle.xyz` default
  `BROADCAST_RPC_URL`) or a private/own node, and use **one atomic constructor transaction** so
  there is no intermediate exploitable state or persistent helper to copycat. Contract creation
  and drain/refund happen in the same tx; if it reverts, only gas is lost.
- **Copycat analysis:** a searcher cannot see pending transactions in a public mempool. If the
  transaction is observed by sequencer operators, copycatting would require reordering same tx
  contents; because there is no separate helper call and profit needs 9.02 MNT capital for a
  one-shot ~$0.31 result, economic incentive is negligible. Do not split deployment and drain
  into two txs (that would leave a callable helper); the shipped script/constructor is one tx.
- **EVM private RPC note:** Mantle base fee is 50 gwei; public/sequencer submission is standard.
  If using a private RPC provider for Mantle, it must support chain 5000; no public Flashbots
  endpoint exists for Mantle.

## 4. Flashloan feasibility

- **Atomic flashloan of required asset:** **unnecessary (capital is dust)**. Required working
  capital = 9.02 MNT (~$1.73) + 0.036 MNT gas; well under the $500 budget and self-funded.
  Mantle lending providers (e.g. Lendle/Aave-style pools) would add a fee and a repayment path
  with no benefit; no provider was tested because capital is dust and the whole sequence already
  executes in one constructor tx. Exact hypothetical Aave V3 0.05% fee on 9.02 MNT = 0.00451 MNT
  (~$0.00086) plus gas.
- **Acquisition-only flashloan:** not applicable; MNT is acquired via Relay ETH→MNT or existing
  balance; flash-borrowing MNT to post as msg.value and refund in same tx would still require a
  contract and add fee, unnecessary.
- **LP / receipt / PT token flashloan:** no LP token is required; the exploit calls FanTech
  directly with native MNT.
- **Collateralized loop:** not applicable; no collateral position; one-shot state transition.
- **Non-atomic substitute:** none needed; constructor executes atomic buy/sell/refund.
- **Proof:** `evidence/atomic_ctor_fork.log` single constructor tx gas 726,921, net
  +1.805405537960697912 MNT; `evidence/fork_test.log` multi-function replay and negative controls.

## 5. Minimum capital and loopability

- **All-in minimum capital:** working 9.02 MNT (exact sum of P1 1.98 + P2 1.98 + P3 3.52+5.50
  MNT; proceeds from earlier pools reused) + gas 0.03634605 MNT = **9.05634605 MNT** =
  **$1.73335** valued in MNT; from ETH via Relay at 0.001 ETH→7.516 MNT rate = **$1.78763**
  including acquisition impact. Fits $500 easily.
- **Loopability:** **false / one-shot**. After each pool's `sellShares`, supply increases and
  pool value collapses; repeat test P1 loses 0.16 MNT; k=1/3/4/5 on P3 lose 0.64/1.164/3.609/
  6.703 MNT; sampled high-value pools S0–S3 all negative. Binding constraint: only 3 vulnerable
  pools, total gross 1.8054 MNT, no repeatable loop. Cumulative profit = single pass only.
- **Decay/stop condition:** no loop; stop after one atomic tx; abort if any pool state/value
  changed from preflight or constructor `profit below 1 MNT` reverts.

## 6. Maximum profit and siblings

- **Maximum extractable at current state:** 1.805405537960697912 MNT gross; after gas in-kind
  **1.769059487960697912 MNT = $0.33859**; after full Relay exit **≈$0.31402**. No size
  optimization improves it: the only positive sequences are P1 k=1 (0.5516), P2 k=1 (0.5463),
  P3 k=2 (0.7075); all other k and all sampled high-value pools are negative. What caps total:
  live pool values / three-pool set; contract holds 42,088 MNT overall but 1,250.77 MNT above
  summed `pool.value` is not reachable by this bug (likely fees/untracked accounting; see
  UNVERIFIED).
- **Sibling table:**

| Target | Chain | Address | TVL / value | Estimated extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| FanTech P1 (subject) | Mantle | `0xd1ECf659e88d0195Dc59B5F888aFa375394642f4` | pool.value 0.9949 MNT | +0.55162 MNT | live vulnerable | `rpc_reads.json`, `fork_test.log` |
| FanTech P2 | Mantle | `0x21A9fD1AE8FdC6ac2b794ecb35A8a7D618DEEC38` | pool.value 0.9890 MNT | +0.54628 MNT | live vulnerable | same |
| FanTech P3 | Mantle | `0x4B4B306A8a7FFDdaa1808e462f220702c67b8DD6` | pool.value 2.5263 MNT | +0.70751 MNT | live vulnerable | same |
| High-value sampled pools S0–S3 | Mantle | `0x41bB…`, `0x2236…`, `0x0D13…`, `0x36D2…` | 1608 / 819 / 336 / ? MNT | ≤0 (negative) | not exploitable | `fork_test.log` |
| 28 legacy FanTech/Gift proxies/impls (lineage) | Mantle | `siblings.json` | all non-canonical FanTech proxies balance **0**; Gift separate 50,949.4 MNT | 0 | no funds/no sibling exploit | `evidence/siblings.json` |
| Other chains / duplicate EX | — | DefiLlama fan.tech only Mantle; EX-51 is fan.fun (HyperEVM, different protocol) | — | 0 | no duplicate/sibling | `pocs/INDEX.csv`, DefiLlama |

## 7. Timing, locks and maturity

- **Best execution window:** immediately (2026-12-22 UTC). No oracle/epoch/report/keeper gate;
  `buyShares`/`sellShares` permissionless; state only changes if someone trades these subjects.
- **Locks >24h:** none; maturity **0 days**; capital returned in same constructor tx.
- **Dated calendar:** 2026-12-22 T0 — preflight all codehashes/pool states; T0+1 tx — single atomic
  constructor tx via Mantle sequencer; T0+1–5 s — Relay MNT→ETH exit; 2026-12-22 same day — ETH
  in treasury. No wait/queue.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: state changed between preflight and execution / buy price shifts | M | L | `_checks()` exact supply/value/buy-price; constructor reverts if profit <1 MNT; dry-run fork proof | L |
| Smart contract: admin upgrade/pause (proxy owner EOA/ProxyAdmin `0x6018…`) | L | M | codehash+impl slot preflight; owner key not attacker-controlled; single tx immediate | L |
| Market: MNT/USD price moves, lowering already-dust USD profit | M | L | MNT/USD $0.1914; even 2.77× price needed for $5; no leverage | L |
| Market: exit swap/bridge impact or depeg | M | L | Live Relay exit quotes measured (-7.9% / -7.2%); in-kind MNT option; small amount | L |
| Execution: RPC/sequencer failure or nonce error | L | L | Preflight nonce/chain-id; direct sequencer; atomic revert keeps funds except gas | L |
| MEV/front-running/copycat | L | L | Mantle no public mempool; single atomic constructor tx; no persistent helper | L |
| Bridge: Relay route/counterparty failure, canonical 7-day fallback | L | L | Relay quote live; canonical Mantle bridge fallback; hold MNT in kind; amount tiny | L |
| Regulatory/legal: permissionless interaction with dormant social token pools | L | L | Public on-chain calls, no KYC/allowlist/sanctions path; value dust | L |
| Counterparty: protocol owner/treasury upgrade or pool activity | L | L | codehash checks; pool state checks; execute immediately | L |
| Economic gate: profit <$5 threshold | **H** | **H** | Cannot mitigate; decisive NO-GO; only larger/new vulnerable pools or much higher MNT price could flip | **H** |

- **Worst-case loss:** single atomic tx reverts on any failure or profit <1 MNT, so principal is
  not at risk; worst-case loss = gas (~0.036 MNT ≈ $0.007) plus bridge/ETH gas if funding from
  ETH (~$0.05–$0.10). If overdrawn/partial execution impossible in one tx. Up to 9.056 MNT
  (~$1.73) is transiently locked only within the tx.

## 9. Execution package

- Files: `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`,
  `broadcast/foundry.toml`, `broadcast/src/FanTechDrain.sol`,
  `broadcast/script/EX56FanTechDrain.s.sol`, `broadcast/tx.json`, `broadcast/calldata.txt`.
- Commands: dry-run `RPC_URL="${RPC_URL}" BLOCK_NUMBER=104885530 ./run.sh --dry-run` (or latest);
  broadcast `CONFIRM_BROADCAST=YES_I_UNDERSTAND ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_PROFIT_BELOW_5USD ./submit.sh`
  with `PRIVATE_KEY`, `RPC_URL`, `BROADCAST_RPC_URL` in env.
- Preflight checks: chain 5000; proxy/impl codehash & EIP-1967 impl slot; exact P1/P2/P3 supply,
  value, buy prices; broadcast attacker MNT ≥ 9.1; dual confirmation gates.
- Expected dry-run output: `dry_run_net_mnt_wei 1805405537960697912`,
  `dry_run_net_usd_1e18_approx 345547300851626687`; script gas output ~857k includes fork/log
  scaffolding, actual constructor tx gas **726,921** measured in `atomic_ctor_fork.log`.
- Private route: Mantle sequencer via `BROADCAST_RPC_URL` default `https://rpc.mantle.xyz`.
- Rollback/exit: constructor reverts atomically if args/state/profit check fail; deployed contract
  never persists; funds only spent as failed-tx gas. If successful, caller receives 9.02 MNT
  budget + 1.8054 MNT profit in same tx; then Relay MNT→ETH or hold MNT.

## 10. Verdict and reasoning

**NO-GO — `no_go`.**
- Bug is live and confirmed at block **104,885,530**, exactly matching dossier's three pools and
  1.805405537960697912 MNT gross; single atomic tx fork-proven with independent negative controls.
- Decisive blocker: **net value is dust** — **$0.31402 after full Relay exit** (or **$0.33859**
  in-kind after gas) vs **$5** campaign threshold (needs ~16× more; MNT price would need ~$2.7+ or
  ~16× larger vulnerable pool TVL).
- One-shot/unloopable: 3 pools only; repeat/other sequences negative; 28 legacy FanTech/Gift
  deployments have zero balance.
- What flips the verdict: a new/larger pool reaching the same supply/value desync with >~$5
  extractable after exit, or a repeatable loop/trigger; also if MNT price or pool TVL rises ~16×
  before execution. Not present now.
- Residual caveats: full 7,441-subject rescan not rerun (RPC `eth_getLogs` 400; see UNVERIFIED);
  Mantle explorer source fetch blocked (bytecode proof used); exact Relay quote for post-gas
  amount interpolated after 429. Complete guarded broadcast package is included despite NO-GO.

## 11. Evidence index

- `evidence/rpc_reads.json` — raw block header, code, EIP slots, balance, version/owner, all
  P1/P2/P3 + S0–S3 pool calls at block 104,885,530; pinned vs latest code equality.
- `evidence/code_hashes.json` — proxy/impl codehashes pinned vs latest, EIP-1967 slots, source-fetch
  status; runtime bytecode in `proxy_runtime.hex`, `impl_runtime.hex`.
- `evidence/fork_test.log`, `evidence/fork_test_source.sol` — full 7-test fork suite at 104,885,530
  (positive pools, k variants, atomic multi-tx, negative controls, repeat).
- `evidence/atomic_ctor_fork.log`, `evidence/ActualCtor_test.sol`, `evidence/FanTechDrain_actual.sol`
  — exact single construction tx gas 726,921 and net 1.805405537960697912 MNT.
- `evidence/broadcast_dryrun.log` — `run.sh --dry-run` output.
- `evidence/bridge_quotes.json`, `evidence/funding_exit_routes.md` — Relay ETH↔Mantle quotes,
  canonical fallback addresses, gas token and exit math.
- `evidence/calculations.json` — exact gross/gas/net/exit/min-capital arithmetic.
- `evidence/siblings.json` — old proxy balances, Gift separation, duplicate check.
- `evidence/UNVERIFIED.md` — full-subject live rescan, explorer source, exact Relay quote, 1,250 MNT
  accounting difference with exact blockers.
