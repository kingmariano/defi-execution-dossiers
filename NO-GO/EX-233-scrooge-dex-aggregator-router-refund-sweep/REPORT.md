# EX-233 — Scrooge DEX Aggregator — Robinhood Chain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T02:15:00Z
**Dossier:** `extractables/executable_now/EX-233-scrooge-dex-aggregator-router-refund-sweep.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The whole-balance refund bug is **real and still live** at fresh Robinhood Chain block **149466882** (hash `0x11414068…8240`, ts 2026-12-30T01:39:29Z): ScroogeRouter codehash `0xd72b21b3…14a0` unchanged, owner/feeRecipient/pendingOwner/ponsFactory/allowlist unchanged, router native balance 0, all 53 stranded token balances identical to the dossier pin, and fresh `eth_call` `swap(amountIn=0)` succeeds **53/53**. Fresh fork (latest state) 3/3 PASS incl. swap, swapMany, Multi and seeded-ETH latent branch.
- **Economics fail badly after live exit check:** dossier marked 53 tokens at API prices ($0.517839 nominal) and claimed top-8 net $0.2267. Live Scrooge API sell quotes return **$0.177206 total** across 36/53 tokens (17/53 return HTTP 400 “no route”, despite API marks); top token 0xA1e87F50… (11e18) quotes only **0.000002369861855338 ETH = $0.003661** (definitive API mark $0.079716). Top-8 live exit sum $0.097263 − gas $0.040714 = $0.05655. Optimal 16-token/2-batch local sweep: gross **$0.146044** − gas **$0.081428** = **$0.064616**. All-53 net is **−$0.107791**.
- **Bridge/repatriation kills it:** even gross $0.1772 is below the $5 floor by 28×; optimal local net $0.0646 is below by 77×. Getting ETH to Robinhood and back (canonical Arbitrum bridge L1 gas + 7-day claim, or Relay/Across fee/minimum) costs more than the entire pot; ETH-treasury realizable value ≈ **$0**.
- Flashloan **unnecessary**: `amountIn=0`, `msg.value=0`, no approval/transferFrom of caller funds (required principal exactly 0 wei). No loop: fixed one-time pot; sweep zeroes router balance. **NO-GO.**

## 1. Dossier re-derivation against live state

- **Deployed code:** Robinhood Chain id 4663; ScroogeRouter `0x7668b4F9E949E392DC3A1B562bf03086Fd35bb82` is 10,601 B with keccak `0xd72b21b3dce1128f5114ab617a1f5ca62e5093b893e5eb97613ad1e1c5a614a0` at fresh block 149466882 (unchanged). Views: `owner()` `0xd2dd276fa11947fdf3abba35344ddf3b6ba751dc`; `feeRecipient()` `0xd21ba2ac73e7e825f929d4b2f70228e806f439ae`; `pendingOwner()` 0; `ponsFactory()` `0x7ed598bcef8bd9edd8c97a195c6d13f40801ec7e`; `MAX_FEE_BPS`=100; `TARGET_DELAY`=86400; `MAX_LEGS`=16; `targets(V2 router 0x89e5db8b…9eba)`=true; `targets(Kyber 0x6131b5fa…37b5)`=true; `targets(MancerAdapter 0x11758645…473e)`=false. Router native balance 0.
- **Bug path (deployed source in dossier evidence):** `ScroogeRouter.swap()` computes `uint256 left = IERC20(s.tokenIn).balanceOf(address(this)); if (left != 0) _push(s.tokenIn, msg.sender, left);` instead of the caller's unused input delta. With `amountIn=0`: `_pull(tokenIn, msg.sender, 0)` needs no balance/allowance; `_approve(tokenIn, target, 0)`; allowlisted V2 router target call `data=0xc45a0155` (`factory()` view) succeeds; `received=0`, `fee=0`, `userOut=0 >= minOut`; `left` = entire pre-existing router balance, pushed to `msg.sender`. Same whole-balance pattern in `swapMany` and wrappers (ScroogeMulti/MultiBuy/Partner/Schedules/CandyRouters); native branch pushes entire `address(this).balance` (currently 0). Payer-bound `_pull(msg.sender)` means victim approvals are not spendable (dossier 1,000-run fuzz + fresh code review; not re-fuzzed).
- **Fresh state:** 53/53 router token balances unchanged from dossier pin; summary `evidence/pins.json`, raw `evidence/live_fresh_reads.json`. Fresh batch `eth_call` checks all 53 tokens × 8 auxiliary contracts (Multi, Partner, MultiBuy, Schedules, 4 CandyRouters) = 0 native and 0 tokens each. Fresh `eth_call` swap succeeds for all 53 tokens at block 149466882. Fresh fork (`evidence/fork_fresh.log`) used latest-state fork (RPC refused historical state for exact block 149466882) and PASS 3/3: codehash/allowlist/router ETH 0, sweep of 0xA1e87F50… (11e18) and 0x0EF3fc… (36e18) via swap/swapMany, 2-token Multi sweep, latent seeded-ETH sweep. Exact-block eth_call proves state at 149466882.
- **Elysium sibling:** router `0x42645831687C3F442ca692E09135650188A2D499` at block 33353041 has identical codehash `0x5b0064a5…0c0d` and native balance 0 (`evidence/elysium_fresh.json`); token inventory not re-enumerated at fresh pin (dossier said 0 at block 32,508,086) — UNVERIFIED but no value observed.

### Dossier vs live differences
| Dossier claim | Fresh live | Difference/reconciliation |
|---|---|---|
| Pin 147932523, baseFee 20,000,000 wei | Fresh 149466882, hash `0x1141…8240`, ts 2026-12-30T01:39:29Z, baseFee 20,124,000, gasPrice 20,132,000 wei | Code/owner/allowlist/53 balances unchanged |
| 53 balances match Blockscout, nominal $0.517839 | 0/53 changed; live exit quotes sum $0.177206 (36/53 quoted; 17 HTTP 400 no route) | Nominal API marks overstate cash by ~2.9×; 17 tokens ($0.187 nominal) have no route → $0 |
| Top token 0xA1e87F50… 11e18 = $0.079716, liquidity $5.39M (evidence file) | API price still $0.0072469 but live liquidityUsd $1.2158; live sell quote → 0.000002369861855338 ETH = $0.003661 (KYBER) | Dossier liquidity mark stale/overstated; realizable ~22× lower |
| Top-8 nominal $0.267997, net $0.226657 | Top-8 live exit sum $0.097263; gas $0.040714; net $0.05655 | Dossier omitted exit discount; corrected |
| Top token net $0.073487 | Quote $0.003661 − single gas $0.006134 = **−$0.002473** | Even largest token is net-negative alone |
| 7/7 CI + 1000 fuzz PASS at pin | Fresh exact-block eth_call 53/53 success; fresh latest fork 3/3 PASS; exact-block fork unavailable (RPC historical state pruned) | Bug still live |
| Aux all 0 balances | Verified all 53 tokens × 8 aux = 0; native 0 | Same |
| Verdict EXTRACTABLE HIGH | Max gross $0.1772, optimal local net $0.064616, all-in bridge negative | **NO-GO** |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Robinhood:** canonical Arbitrum bridge (Robinhood Chain docs verified 2026-12-30): Ethereum Delayed Inbox `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D` `depositEth()`; deposit ~10 min; costs L1 gas + L2 retryable submission cost. Faster routes: Relay/Across intents (seconds, fee/minimum), LayerZero/Stargate or Chainlink CCIP (minutes); fallback CEX withdrawal. ETH is the native gas token, so one deposit funds both gas and working capital.
- **Robinhood → Ethereum:** canonical route: ArbSys precompile `0x0000000000000000000000000000000000000064` `withdrawEth` (or L2 Gateway Router `0x1E324B9316138CA9a73F960213621AD1aaf01B89` for ERC-20s) → **7-day challenge period** → claim via Ethereum L1 Outbox `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9` (L1 gas order $0.5–$2 at current Ethereum prices, plus proof/node call). Faster partner routes Relay/Across cost a fee/minimum; fallback CEX deposit/withdraw fixed fees.
- **Net repatriation:** total realizable exit value $0.1772 (before gas); any bridge leg (fee/minimum) or canonical L1 claim gas exceeds it; Relay/Across quotes for <$1 typically return AMOUNT_TOO_LOW or fixed fee > value. Even the optimal local net $0.0646 cannot be repatriated economically. ETH-treasury net ≈ **$0** (negative if gas/fee counted).

## 3. Private mempool / front-running

- Robinhood Chain is an Arbitrum Orbit L2 using ETH gas; no verified Flashbots Protect/MEV Blocker/bloXroute private relay for chain 4663. Submit through the sequencer/direct RPC (`RPC_URL` env; private/sequencer endpoint if available). Robinhood docs (Dec 2026) note an optional priority fee can be added for earlier ordering; do not set by default. Arbitrum sequencing does not expose a public pending-tx pool; included tx ordering is observable in the sequencer feed. Copycat: calldata is permissionless and identical for any caller (`amountIn=0`, target V2 factory view); if a copycat can observe before inclusion it can sweep the same router balance first. Bound loss = current pot gross $0.1772 (top token $0.00366; optimal subset $0.1460). No approvals/allowances exposed (amountIn=0), so no victim allowance front-run.

## 4. Flashloan feasibility

Exact arithmetic: required upfront principal = **0 tokens and 0 ETH** (`amountIn=0`, `msg.value=0`); `_pull(tokenIn, msg.sender, 0)` needs no balance/allowance. Fresh `eth_call` at block 149466882 succeeds 53/53 from `0x…bEEF`; fresh fork latest state from zero-balance attacker PASS 3/3. Full workbook `evidence/flashloan_analysis.md`:

1. **Atomic flashloan of required asset:** not needed and strictly value-destructive. Required borrow = 0; any loan X incurs fee f>0 and same-tx repayment X+f; no acquisition, only already-held router dust. Exact: principal $0, flashloan fee $0, net = exit − gas. No lender invented/called.
2. **Acquisition-only flashloan:** not applicable/not needed: attacker acquires no token/position; router already holds all 53 balances. Borrow=0.
3. **LP/receipt/PT token flashloan:** not applicable: no LP/receipt/PT token involved; no staking/lock.
4. **Flashloan + collateralized loop:** not applicable: no yield/loop; one-time pot, 53 balances unchanged from pin, zero after sweep; looping adds fees.
5. **Cross-chain/non-atomic substitute:** none needed: each sweep is atomic single-tx on Robinhood. Only gas funding and repatriation are cross-chain, with fixed costs > pot.
- **Final determination:** unnecessary — capital exactly $0, fee $0 (live eth_call + fork proof).

## 5. Minimum capital and loopability

- **All-in minimum capital:** local operating gas at fresh gasPrice 20,132,000 wei & ETH $1544.89: single swap 197,221 gas = $0.006134; 8-token Multi batch 1,309,052 gas = $0.040714. Optimal 16-token/2-batch local sweep gas = **$0.081428** (`min_capital_usd`=0.0814); all-53 7-batch gas $0.284996. Robinhood docs state L1 data fee is bundled in estimated gas; any extra L1 component worsens net. Cross-chain funding adds bridge/Relay fee or L1 deposit gas (order $0.5–$2) > pot.
- Fits $500? Yes (no shortfall), but net after funding is negative.
- **Loopability:** not loopable. 53 fixed stranded balances; sweep zeroes router; future accidental transfers are not a guaranteed stream/epoch/yield. `loops=0`, `loopable=false`, no decay/cumulative curve; stop after one optimized batch. Binding constraint = live exit liquidity and fixed stranded balance.

## 6. Maximum profit and siblings

- **Optimized size/liquidity:** 36/53 tokens have live sell quotes; sum all quoted exit **$0.177206**. Optimizing subset by gas: 16 tokens in two 8-token `ScroogeMulti.multiSwap` batches gross **$0.146044**, gas **$0.081428**, net **$0.064616** (best local net); single top token net −$0.002473; top-8 batch net $0.056549; all-53 batch net −$0.107791. Max gross exit upper bound $0.1772 (before gas); max local net $0.0646. Both far below $5.
- **Sibling table:** `evidence/siblings_duplicates.md`. Robinhood auxiliaries (Multi `0xCCfD…`, Partner `0x405A…`, MultiBuy `0x72F9…`, Schedules `0xCD59…`, 4 CandyRouters `0xC545…/0xE72d…/0x3ED6…/0xb5f7…`): all 0 native + 0 of all 53 tokens; latent same bug but zero value. Elysium router `0x4264…` same codehash, native 0 (token inventory not re-enumerated; UNVERIFIED; dossier 0). Sibling ScroogeStaking/OTC hold product balances but no aggregator path reaches them.
- **Duplicates:** `pocs/INDEX.csv` only EX-233 for Scrooge; no prior Scrooge report in EX-01..EX-223. EX-220 Guave analogous router dust sweep (different protocol; NO-GO), not duplicate.
- **Cap:** 53 fixed stranded balances; no mint/yield; realizable ≤$0.177 gross.

## 7. Timing, locks and maturity

- No oracle/epoch/keeper/victim gate; trigger is permissionless single call now. Best window = before another sweeper; no timing edge. Router balances unchanged from dossier pin (nobody has swept).
- Locks: none on-chain. If one did repatriate, canonical withdrawal locks funds for 7-day challenge period + L1 claim; partner bridges have shorter time but fixed fees/minimums. No maturity (`maturity_days=0`).
- Dated calendar: T0 fresh preflight (codehash/balances/allowlist/dry-run) → same block sweep (single or batch) → swap to ETH via quoted venue → bridge/CEX (uneconomic; abort). No gate to manufacture.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: owner upgrades/fixes router or sweeps tokens via `sweep()` | L | H | Preflight codehash, owner, pendingOwner, allowlist, balances right before tx; abort mismatch | Owner can rescue dust at any time; low likelihood but total loss |
| Smart contract/token behavior: non-standard or malicious tokens revert/return false | M | L | Fresh eth_call succeeded 53/53; fork tested top tokens & Multi; skip tokens whose dry-run fails | Some tokens could alter behavior/burn; value tiny |
| Market/exit: API price marks vs actual DEX liquidity; 17 tokens no route | H | H | Live sell quotes for all 53: 36 quoted $0.177; 17 HTTP 400 no route counted $0; skip tokens where quote≤gas | Decisive: realizable $0.177 vs $0.518 nominal |
| Execution: gas/L1 data fee spike, nonce/RPC failure, wrong chain | M | M | Fresh gasPrice/chain-id checks; batch 8 tokens; dry-run first; skip sub-gas tokens | Gas paid on revert; bounded <$0.01/tx |
| MEV/front-running: copycat replays zero-input swap from public feed | M | M | Direct sequencer/private RPC where available; optional priority fee; atomic single tx; bound loss $0.177 | No verified private relay on Robinhood |
| Bridge/cross-chain: deposit/withdraw fee, 7-day claim, minimum amount, bridge failure | H | H | Do not bridge $0.18; route table verified; fallback Relay/CEX; abort if fee/min ≥ gross | Decisive: ETH-treasury net ≤$0 |
| Regulatory/legal: sanctions/KYC/CEX exit, token nature (copycats/airdrops) | L | L | DEX-only or no action; no CEX for dust; record-keeping | Negligible for $0.18 |
| Counterparty/admin: feeRecipient/venue allowlist changes, Kyber route outage, router owner | M | M | Preflight allowlist/feeRecipient; live quote venue confirmed; execute immediately after fresh reads | Owner can delist venue; value tiny |
| Latent native ETH exposure: future forced/accidental ETH balance can be swept | L | L | Current router ETH=0 verified; monitor if future ETH arrives; no seeded deal counts as live value | Latent only, not current extractable |

- **Worst-case loss:** gas spent on failed/reverted sweep or batch ≤$0.006 (single) to $0.041 (8-batch), plus any ETH bridged to Robinhood for gas/funding ($0.5–$2) that cannot be economically withdrawn; no principal, no approval, no flashloan liability. Upside capped at $0.0646 local net / $0.1772 gross exit.

## 9. Execution package

- Files: `broadcast/README.md` (commands/env/addresses/explorer/abort/private route/rollback), `broadcast/unsigned_txs.json` (53 unsigned zero-input swap tx at block 149466882), `broadcast/foundry.toml`, `broadcast/script/SweepScrooge.s.sol` (`vm.startBroadcast(pk)`, reads `PRIVATE_KEY`/`TARGET`/`CALLDATA`/`EXPECTED_CHAIN_ID`/`CONFIRM_BROADCAST` from env; refuses unless YES), `broadcast/run.sh` (default dry-run `cast call`; guarded broadcast), `broadcast/submit.sh`. Evidence: `evidence/live_fresh_reads.json`, `evidence/pins.json`, `evidence/scrooge_exit_quotes.json`, `evidence/economics_fresh.json`, `evidence/elysium_fresh.json`, `evidence/fork_fresh.log`, `evidence/dossier_reconciliation.md`, `evidence/siblings_duplicates.md`, `evidence/flashloan_analysis.md`, `evidence/bridges_and_exit.md`, `evidence/broadcast_dryrun.log`.
- Commands: see `broadcast/README.md`. Preflight: chain id 4663, codehash 0xd72b…14a0, owner/feeRecipient/ponsFactory unchanged, targets(V2)=true, router ETH=0, token balance >0; dry-run returns success. Abort on any mismatch/revert; skip tokens with no exit quote or quote ≤ gas.
- Simulation evidence: `evidence/fork_fresh.log` 3/3 PASS (latest-state fork; exact-block historical state unavailable), `evidence/live_fresh_reads.json` 53/53 eth_call success at block 149466882. Private-mempool submission: set `RPC_URL` to Robinhood sequencer/private endpoint env, `CONFIRM_BROADCAST=YES`, run `submit.sh`; never keys in files/CLI.
- Rollback/exit: each swap atomic; revert leaves state unchanged (gas only). If lands, tokens at broadcaster; no second tx needed; exit via quoted Kyber/Scrooge route to ETH (36 tokens) or write off no-route tokens; bridge/CEX uneconomic.

## 10. Verdict and reasoning

**NO-GO** (`no_go`). Bug is genuine and live (fresh codehash/balances/eth_call 53/53, fresh fork 3/3), but max realizable exit value is **$0.177206** gross (below $5 by 28×), optimal local net is **$0.064616** (below $5 by 77×), and all-53 net is **−$0.107791**. Repatriation via canonical Arbitrum 7-day bridge/L1 claim or Relay/Across fee/minimum exceeds the pot, so ETH-treasury realizable value ≈$0. No capital required (flashloan unnecessary, principal $0), no loop/time accrual, no gate to manufacture.
What would change verdict: a single large accidental real/ETH deposit into the router (e.g., >$5 of liquid USDG/ETH) creating a pool whose exit and bridge costs leave >$5; or materially different token inventory with deep liquidity. Dossier overstatement: nominal API marks $0.517839 and top-8 net $0.2267 ignored live exit quotes ($0.1772 total; top token $0.00366) and bridge/L1 fees. Residual caveats for parent: exact-block fork unavailable at 149466882 (RPC historical state pruned) — used exact-block eth_call + latest-state fork; Elysium token inventory at fresh pin not re-enumerated (dossier 0; native 0 verified); 17/53 tokens have no exit quote (counted $0).

## 11. Evidence index

- `evidence/live_fresh_reads.json` — raw block header/hash/ts/baseFee/gasPrice, codehash, router views, targets, 53 balances + 53 sweep eth_call calldata/results, aux 53-token balances, V2 pair checks, block raw.
- `evidence/pins.json` — compact fresh pins (Robinhood 149466882; Elysium 33353041).
- `evidence/scrooge_exit_quotes.json` — live API token marks + sell quotes for all 53 tokens (36 quoted, 17 no route), ETH price.
- `evidence/economics_fresh.json` — gas/token valuation math, optimized subset, totals.
- `evidence/elysium_fresh.json` — Elysium router codehash/native/block.
- `evidence/fork_fresh.log` — fresh Foundry fork 3/3 PASS.
- `evidence/dossier_reconciliation.md`, `evidence/siblings_duplicates.md`, `evidence/flashloan_analysis.md`, `evidence/bridges_and_exit.md`, `evidence/broadcast_dryrun.log`.
- UNVERIFIED: exact-block fork at 149466882 (historical state not served; exact-block eth_call and latest fork used), Elysium fresh token inventory (dossier 0; native 0 verified), Robinhood L1 data fee exact component beyond bundled gas estimate (docs say bundled; any extra worsens net), quote venue availability at execution time.
