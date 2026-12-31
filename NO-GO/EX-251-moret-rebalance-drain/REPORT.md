# EX-251 — Moret — Polygon (chain id 137)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T01:41:24Z (block 99926232, hash `0x5b1843e560d2b8df554d462141b502b6ffa1854b7b3d3e58e96094e86f9fd22d`)
**Dossier:** `extractables/executable_now/EX-251-moret-rebalance-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

Moret's legacy perp vault `0x6585Dbf25CD7A5952B1017F1C5A9081593E34D59` really does pay any unprivileged caller ~14.44% of its entire USDC.e balance on every `rebalance()` call, with no caller auth, allowlist, cooldown, or state checkpoint; a fresh fork at Polygon block **99926232** re-confirms the exploit (`rebalance()` selector `0x7d7c2a1c`, `test_fresh_constructor_drain_18` PASS: 18 constructor calls drain **44,924 raw USDC.e = $0.044914**, leaving **2,886 raw**; LP `totalSupply` stays `1e18`). However the vault's entire live balance is only **47,810 raw USDC.e = $0.047799** — the maximum gross extractable value even with infinite calls is **$0.047799**, which is **104.6× below the $5 GO floor**. Gas at fresh 275 gwei / POL $0.054064 costs **$0.011891** for the optimal 18-call constructor batch (net before bridge **+$0.033023**; best separate-tx 8 calls net **+$0.016654**). Funding gas from the ETH treasury via Relay (min live quote 0.00005 ETH = $0.077417 -> 0.853 POL) and repatriating ~$0.045 USDC.e costs more than the gross, so expected net now after all-in funding/repatriation is **$0.00**. **NO-GO**, decisively because max gross < $5 by 104.6× and the vault is nearly empty; no broadcast/sign/transfer performed.

## 1. Dossier re-derivation against live state

Fresh pin: **Polygon block 99926232** (`0x5f4c0d8`), hash `0x5b1843e560d2b8df554d462141b502b6ffa1854b7b3d3e58e96094e86f9fd22d`, timestamp `1798594884` = **2026-12-30T01:41:24Z**, chain id **137**, `eth_gasPrice` `275,000,000,000 wei` (275 gwei), `baseFeePerGas` `250,000,000,000 wei` (250 gwei). Raw reads saved in `evidence/live_state_pinned.json` (collector `evidence/collect_live.py`).

Deployed code / live state at pin:
- Vault `0x6585Dbf25CD7A5952B1017F1C5A9081593E34D59`: runtime **17,995 bytes**, sha256 `0x04e20ad9e96e85a1f2c454b0b1204209f68fd4b50ef7a00f1d80506a3ca25b0a`, keccak `0x47e74288bd70866120489e36e4d7346f77c3af19cd862600192c6f4d57d31fa6`. This is a single-address runtime cluster (`lineage_clusters.json`: size 17,995, hash `d6af81e1057b`, count 1).
- Vault USDC.e balance: **47,810 raw = $0.047810** (USDC.e `0x2791Bca1f2de4661ED88A30C99A7a9449Aa84174`, 6 decimals).
- Vault LP `totalSupply()`: **1,000,000,000,000,000,000 (1e18)** — unchanged from dossier.
- Oracle `0x890428f554D69e9a3693a957c576205F35A1553B`: 20,463 bytes, sha256 `0x08b75c169b156edf6249d9bd59bdc78de5aea0c5567eaec5c463df0614908fb6`.
- Arithmetic library `0xb935ADd053e6239B11CB3EdE728419a9E7233893`: 12,533 bytes, sha256 `0xc1ff523e5eff892d28e83d1b751beceb90791d600cc56294902e2c5673516636` (full value in live JSON).
- Deployer EOA `0x015b5fd572de0a7c1478075e1710a0505184520d`: code `0x`, live nonce **0xdba = 3,514** (dossier records 336 contract creations; no new value-holding vault found in the 17 holders scan).

Exact bug path (fresh fork trace `evidence/fork_trace_call0.log`, `test/MoretPoC.t.sol`):
1. Any caller invokes `0x6585...::rebalance()` (`0x7d7c2a1c`); no `msg.sender` check. Trace at block 99926232:
   - `0xC4fCAc3609cbC0b44Fd65582932006a52e0C2fcf::getOption(0)` staticcall returns option struct;
   - `0x890428f554D69e9a3693a957c576205F35A1553B::unwindOption(0)` call returns `[Stop]` (no caller restriction);
   - `USDC.balanceOf(0x6585...)` = 47,810;
   - delegatecall `0xb935AD...::muldiv(47810, 124814053, 86400)` = `69,066,665`; delegatecall `ethmul(69,066,665, 1e14)` = **6,906**;
   - `USDC.transfer(msg.sender=0xBEEF, 6,906)`; emits `PerpRebalance(0, msg.sender)`.
2. No storage is updated for cooldown/checkpoint/caller; next immediate call reads the reduced balance 40,904 and pays 5,909; 10 calls pay **37,763 raw** ($0.037763) and leave 10,047; 40 calls pay **47,713 raw** and leave 97; 60 calls pay **47,803 raw** and leave 7 (dust due integer rounding). `totalSupply` remains 1e18 throughout, so payouts are LP principal.
3. Re-run all 17 value-holding Moret contracts at the fresh pin (`test_fresh_all17`): only `0x6585...` succeeds. The others revert: `0xD60f...`, `0x3E91...`, `0x83A2...` `>0denom`; `0x203a...`, `0x5ec0...`, `0xd327...` `Not for rebalance`; `0x33ae...`, `0xE203...`, `0x00c8...` `unwind not allowed`; `0xC4c8...`, `0x008e...`, `0x56e8...` `put expiry in the past`; `0x716d...`, `0x5241...` `ERC20: transfer amount exceeds balance`; `0x3cb4...`, `0x8A80...` `Capacity breached.` Large residual USDC.e remains in those holders ($54.64 total across 17) but is not reachable via this selector/path at pin.
4. Decompiled fresh bytecode with heimdall (`evidence/source_decompiled_0x6585.sol`, `source_abi_0x6585.json`); unresolved function bodies because struct fields/selectors are unresolved, but the fork trace above executes the deployed bytecode directly and proves the exact call/value/transfer sequence.

Difference table (dossier vs fresh pin):

| Item | Dossier (block 99811250, 2026-12-28) | Fresh live (block 99926232, 2026-12-30) | Difference / note |
|---|---|---|---|
| Vault USDC.e balance | 47,810 raw ($0.047810) | **47,810 raw ($0.047810)** | unchanged; still unclaimed |
| LP totalSupply | 1e18 | **1e18** | unchanged |
| Code hashes/sizes | vault 17,995 bytes; oracle 20,463; mathlib 12,533 | **identical** | no upgrade/patch |
| `getOption(0)` multiplier used in `muldiv` | 124,641,869 | **124,814,053** | +0.138%; rate moved from ~0.1442619 to ~0.144447 per call; first payout dossier 6,897 vs fresh **6,906**; 10-call total dossier 37,739 vs fresh **37,763** |
| 10-call payouts | 6,897, 5,902, 5,050, 4,322, 3,698, 3,165, 2,708, 2,317, 1,983, 1,697; total 37,739; left 10,071 | **6,906, 5,909, 5,055, 4,325, 3,700, 3,165, 2,708, 2,317, 1,982, 1,696; total 37,763; left 10,047** | small rate/oracle evolution; bug path identical |
| Max 40-call drain | 47,713 raw; left 97 | **47,713 raw; left 97** | exact match |
| Gas at 275 gwei / POL $0.05575 | first 140,383 + next 9*123,283 + intrinsic = 1,459,930; ~0.40148 POL ~$0.02238 | **same call gas 140,383 / 123,283; at POL $0.054064, 10 separate tx gas 1,460,570 units = $0.021772**; optimal constructor batch 18 calls = 799,826 units = **$0.011891** | dossier missed batching constructor saving; net for 10 separate calls fresh = **+$0.01599**, matching dossier ~$0.01536 but still <$5 |
| Dossier "net +$0.01536 / optimal 10-11 calls; full 40 unprofitable" | assumed separate tx | **best separate 8 calls net +$0.016654; constructor batch N=18 net +$0.033023; full 40 via separate tx negative, via constructor batch +$0.0258** | corrected optimization; still gross cap $0.0478 |
| Dossier cited Polygon gasPrice ~275 gwei, POL $0.05575 | 2026-12-28 prices | **275 gwei, POL $0.054064, ETH $1546.94, USDC $0.999779** | POL -3% vs dossier; ETH moved |
| Dossier claimed 10 calls net +$0.015 after gas, "only gas needed" | ignored ETH->Polygon funding/repatriation | **all-in min capital from ETH via Relay 0.00005 ETH = $0.077417**; Relay execution fee ~$0.031 > gross; expected net now after funding/repatriation **$0.00** | dossier overstated all-in economics |

Bug still present: yes; path permissionless and atomic, 3 fresh fork tests pass (`evidence/fork_poc_fresh.log`). No pause/guard/upgrade was introduced.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Polygon (gas token POL):**
  - Relay live quote (`evidence/bridges_raw.json`, 2026-12-30): `ETH 1 -> 137`, amount **0.00005 ETH ($0.077417)** -> **0.853258567712507813 POL ($0.046134 at POL $0.054064)**, execution fee/impact **~$0.031283 (40.4%)**; enough POL for the optimal 18-call constructor tx (needs **0.21995215 POL = $0.011891**). `0.000001 ETH` returns HTTP 400 `NO_SWAP_ROUTES_FOUND`; `0.0002 ETH ($0.309666)` -> 5.1332 POL; `0.001 ETH` -> 27.9084 POL; `0.01 ETH` -> 284.7620 POL. Relay timeEstimate null in raw response (typically seconds; not relied on).
  - Across API returned HTTP 400 `ROUTE_NOT_ENABLED` for `ETH 1 -> 137` and `USDC.e 137 -> 1` in the fresh call, so Across is not a fallback here.
  - Fallbacks: official Polygon Portal PoS bridge (RootChainManagerProxy `0xA0c68C638235ee32657e8f720a23ceC1bFc77C77`, live code 2,949 bytes; RootChainProxy `0x86E4Dc95c7FBdBf52e33D563BbDB00823894C287`, 1,696 bytes; slower checkpoint/exit), direct POL purchase on a CEX (KYC/fees, UNVERIFIED), or any private RPC funding already held. Gas-token acquisition is required only in tiny amount (0.22 POL); from ETH the fixed Relay cost is the dominant economic drag.
- **Polygon → Ethereum / ETH treasury:**
  - Victim asset is **USDC.e** (`0x2791...`, bridged USDC), not native USDC; exit via deep Polygon DEX swap is possible with negligible price impact at $0.045 (sell quote not needed; round-trip <$0.01), but cross-chain repatriation fixed cost exceeds gross.
  - Relay `137 -> 1` USDC.e 47,713/50,000/1,000,000 raw returned HTTP 429 `RATE_LIMITED` in the final raw collector run (earlier single ad-hoc quote returned a route, not captured; treat as UNVERIFIED/min-cost > dust). LiFi quote API returned rate-limit 1005 on retry (first ad-hoc call earlier returned a Squid route but raw body not saved).
  - Canonical Polygon PoS bridge remains live on Ethereum (`RootChainManagerProxy 0xA0c68C...` code 2,949 bytes); withdrawal requires burn on Polygon + checkpoint/exit proof on Ethereum + L1 claim gas; fixed L1 gas alone exceeds $0.045, so net repatriated value is negative/$0. Fallback: leave dust on Polygon or combine with a larger treasury transfer (not viable for this finding).
- **Net repatriated value:** **$0** (gross ceiling $0.047799; funding fee alone ~$0.0313 and bridge/withdraw fixed costs ≥ dust; no profitable ETH return). Expected net now after all-in funding and repatriation = **$0.00**.

## 3. Private mempool / front-running

- Polygon PoS is Bor/Heimdall EVM with a **public mempool**; there is **no canonical permissionless Flashbots Protect or MEV Blocker relay** on Polygon (those are Ethereum mainnet). `private_mempool` option: submit via your own Bor node or a trusted private/validator RPC set as `RPC_URL`; bloXroute Protect Polygon (`https://polygon.rpc.blxrbdn.com`, account/API key required; availability UNVERIFIED) is optional. Command: `RPC_URL=<private_rpc> PRIVATE_KEY=<env> CONFIRM_BROADCAST=YES_BROADCAST_EX-251 bash submit.sh` (NO-GO: do not broadcast for profit).
- Copycat analysis: the exploit is a **single atomic contract creation** (`BatchDrain` constructor loops `rebalance()` 18 times and transfers USDC.e to deployer `msg.sender`). No intra-tx state can be interleaved or sandwiched; there is no DEX swap inside the exploit. A searcher seeing the public pending tx can only call `rebalance()` first in an earlier block, reducing the remaining vault balance; our constructor does not revert on zero balance and simply transfers whatever it got (0 => no transfer), so worst-case loss is gas (~0.80M gas = **$0.0119** at pin), no principal. At $0.045 value, MEV searchers have no meaningful incentive; do not use a public mempool for larger balances.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** **Not applicable / unnecessary.** The exploit requires **zero principal** — it needs only POL for gas (`0.21995215 POL = $0.011891` optimal constructor batch at pin). There is no asset to borrow; a flashloan would add fee and repayment complexity. No lender is needed. (If one insisted: Aave V3 Polygon has deep USDC.e liquidity, but borrowing $0.045 at 0.05% fee ~$0.00002 plus gas only worsens the result; not used.)
2. **Acquisition-only flashloan:** **Not applicable / unnecessary** — USDC.e is the *output*, not an input; no token acquisition is required. Attacker needs only gas POL.
3. **LP/receipt/PT token flashloan:** **Not applicable** — exploit does not involve LP tokens, receipt tokens, or PT tokens; it calls the vault's `rebalance()` directly and receives USDC.e. There is no collateral/approval/token transfer from attacker.
4. **Flashloan + collateralized loop:** **Not applicable** — no collateral or borrow loop exists; the vault has a single finite USDC.e balance and each call pays out a geometrically decaying share; looping only consumes gas and remaining vault balance.
5. **Cross-chain / non-atomic variant:** No flashloan required; cross-chain funding of gas POL is non-atomic (Relay 1->137), min 0.00005 ETH $0.077417, and only used for gas; does not change the <$5 gross ceiling.
6. **Final determination: `unnecessary` (capital is dust/gas-only), not feasible-as-profit.** `verdict.json`: `flashloan_feasible=false`, `flashloan_provider="unnecessary: gas-only (0.22 POL = $0.0119); no principal to borrow, no lender required"`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum capital:**
  - Polygon prepared (already holds POL): only gas **0.21995215 POL = $0.011891** for the optimal 18-call constructor batch (measured fork gas 799,826 units × 275 gwei). This assumes attacker already has POL; no principal/token acquisition required.
  - From ETH treasury: minimum working Relay quote **0.00005 ETH = $0.077417** (delivers 0.8532585677 POL; execution fee ~$0.031283). Well under the **$500** budget, but gross ceiling is only $0.0478 so funding fee alone exceeds gross.
  - If using 8 separate txs (best separate-tx path): gas **1,171,908 units** = $0.017429 at pin; net before funding **+$0.016654**. Required capital same order (~$0.018 prepared).
  - No flashloan fee (unnecessary), no token acquisition, no lock.
- **$500 budget:** fits trivially (min all-in $0.0774 from ETH; prepared $0.0119); capital is not the blocker.
- **Loopability: false, loops=0.** The vault has a finite **47,810 raw** balance and pays a constant fraction (`floor(balance * 124,814,053 / 86,400 / 10,000)` ≈ 14.44%) to caller per call; remaining balance decays geometrically (~0.8556x per call). There is no time accrual, no new deposits, no epoch/reward stream, and no way to repeat for new value once the 47,810 raw is consumed. Cumulative curve (fresh fork `fork_payout_curve.log`): 10 calls 37,763 raw; 18 calls 44,924 raw; 20 calls 45,696 raw; 40 calls 47,713 raw (left 97); 60 calls 47,803 raw (left 7); asymptote 47,810 raw = $0.047799. Stop condition: net marginal payout < marginal gas (N≈18 optimal in one constructor; separate txs optimal N=8) or vault balance dust. Binding constraint: vault balance (47,810 raw), not capital/gas.

## 6. Maximum profit and siblings

- **Optimized size:** For a single contract-creation `BatchDrain(n)` at fresh pin, gas model from fork: `gas ≈ 229,213 + 30,517*n (+~22k tx/intrinsic)`; measured constructor drain N=18: **799,826 gas**, gross **44,924 raw = $0.044914**, gas cost **0.21995215 POL = $0.011891**, net before funding/repatriation **+$0.033023**. Larger n adds tiny payouts for ~$0.00046/call gas; N=18 is optimal; N=40 gross 47,713 raw ($0.047701) with 1,472,043 gas ($0.021946) net +$0.025755; N=60 net +$0.0167; N=100 net negative. Best separate-tx path is N=8: gross 34,076 raw ($0.034076), gas 1,171,908 units ($0.017429), net +$0.016654. Dossier's 10-call net +$0.01536 is approximately correct for its 10 separate calls (fresh +$0.01599), but it missed the constructor-batch improvement and ignored bridge/funding costs.
- **Maximum extractable net at current state:** prepared Polygon-funded best case **+$0.033023** before funding/repatriation; from ETH treasury all-in expected net now **$0.00** after funding/repatriation; **gross absolute ceiling = 47,810 raw = $0.047799**, i.e. **104.6× below $5** (`5 / 0.047799 = 104.605`). Even infinite calls cannot reach $5. Realizable value after exit = $0.
- **Sibling table:**

| Target | Chain | Address | Live USDC.e raw / USD | Est. extractable via rebalance | Status | Evidence |
|---|---|---:|---:|---:|---|---|
| Moret early perp vault | Polygon | `0x6585Dbf25CD7A5952B1017F1C5A9081593E34D59` | **47,810 / $0.04781** | **44,924 raw ($0.044914) at N=18; ceiling $0.047799** | **Vulnerable; only exploitable value holder** | live_state_pinned.json, fork_poc_fresh.log, fork_trace_call0.log |
| Early perp | Polygon | `0xD60f09581A1438C1E20Bd8CA208eC800A9BC50f7` | 1,000,000 / $1.0000 | 0 | `rebalance()` reverts `>0denom` | test_fresh_all17 |
| Early perp | Polygon | `0x3E9143070fAD24F694EbD6b2243b7fAE58be3e41` | 91,501 / $0.0915 | 0 | reverts `>0denom` | test_fresh_all17 |
| Early FI | Polygon | `0x203AE59E02769F591F2C11F114Ad038A3f842324` | 184 / $0.00018 | 0 | reverts `Not for rebalance` | test_fresh_all17 |
| Early FI | Polygon | `0x5ec0A85f13ee1E4ee3bd3aaeDca69B1Be82A0bfb` | 424 / $0.00042 | 0 | reverts `Not for rebalance` | test_fresh_all17 |
| Early perp | Polygon | `0x33ae9fb21dc9e3fd47da33c1f7aaa15cb8e73d62` | 7,676 / $0.00768 | 0 | reverts `unwind not allowed` | test_fresh_all17 |
| Early perp | Polygon | `0xE203aC0Dec8cF45974778A7ceA90d993C3afC449` | 2,092 / $0.00209 | 0 | reverts `unwind not allowed` | test_fresh_all17 |
| Early perp | Polygon | `0x00c804D7d7672Fee2DEFE603894E3e1c19D39911` | 10,840,427 / $10.84 | 0 | reverts `unwind not allowed` | test_fresh_all17 |
| Early FI | Polygon | `0xC4c871555C013e56405F88E70c1Ca2774a2ce689` | 9,500,645 / $9.50 | 0 | reverts `put expiry in the past` | test_fresh_all17 |
| Late perp 2xS | Polygon | `0x008eF9aa624F2B31fF90ED311A0349Bf71273CEd` | 13,359,561 / $13.36 | 0 | reverts `put expiry in the past` | test_fresh_all17 |
| Other 7 holders | Polygon | list in live_state_pinned.json | 28 to 10,743,001 raw | 0 | revert capacity/balance/denom/expiry | test_fresh_all17 |
| Moret protocol TVL | Polygon only | DefiLlama `moret` | `$0` latest (TVL 0 since Feb 2023; only Polygon chain) | 0 | no cross-chain deployments | DefiLlama API check |
| Same-family deployments | Polygon | 239 runtime clusters / 336 creations from deployer `0x015b...` | 17 holders scanned, only 0x6585 exploitable | 0 | no other vulnerable value holder | lineage_clusters.json, all_contract_balances.json (dossier artifacts re-verified with live scan) |

- **Duplicate/overlap:** `pocs/INDEX.csv` (416 rows) contains only EX-251 for Moret/rebalance; no EX-01…EX-223 report covers Moret (`grep` over execution-campaign/reports found none). No sibling GO/duplicate. Total capped by vault balance $0.0478 and exit/funding fixed costs.

## 7. Timing, locks and maturity

- No gate, epoch, oracle print, keeper, or victim action is required: `rebalance()` is permissionless at any block; fresh pin 99926232 succeeds immediately in fork test. `getOption(0)`/`unwindOption(0)` are live static/state calls that succeed as of pin. No pause/upgrade found.
- **Locks > 24h:** none for the attack itself; execution is one transaction (Polygon block ~2s). Maturity days = 0; maturity date = "".
- **Dated calendar (if it were economic, which it is not):**
  - T0 = 2026-12-30T01:41:24Z (pin; state verified; current)
  - T0+0s: preflight codehash/balance/gas guard; deploy `BatchDrain(18)` single tx from EOA (expected block inclusion within seconds on Polygon PoS; base fee 250 gwei/gasPrice 275 gwei)
  - T0+~2–10s: constructor loops 18 `rebalance()` calls and transfers 44,924 raw USDC.e to deployer; vault left 2,886 raw; LP supply unchanged 1e18
  - T0+minutes: optional exit — USDC.e on Polygon is liquid but fixed bridge/repatriation costs exceed $0.045; economically leave dust or combine with larger treasury; no wait improves value (no time accrual; vault only decreases)
  - no maturity/exit gate; stop immediately (do not repeat); chain state is one-shot.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: `rebalance()` calls `getOption(0)`/`unwindOption(0)` oracle/vault and reverts if oracle/option state changes | L | M | Preflight codehash/chainid; fork test at pin; abort if revert/fork changes | Low; state static at pin |
| Smart contract: vault upgraded/paused or another caller drains before us | L | H | No proxy/upgrade observed (17,995-byte immutable runtime); preflight checks balance/code; loss gas only | Low; value already tiny |
| Market: USDC.e depeg or exit DEX/bridge fee/slippage | L | L | USDC.e ~$0.9998, deep Polygon liquidity; sell size $0.045 negligible; do not bridge dust | Low; fixed bridge min dominates |
| Execution: Polygonscan/Bor tx gas spike, nonce/RPC failure, constructor gas > limit | M | M | GasLimit 1,200,000 vs ~800k fork; preflight aborts if gasPrice >1000 gwei; use private RPC; retry with fresh nonce | Low; worst-case gas loss ~$0.012–0.03 |
| MEV/front-run: copycat calls permissionless `rebalance()` first or public mempool ordering | M | M | Single atomic constructor tx; no intra-tx interleave; no DEX swap; private/validator RPC optional; loss bounded to gas | Low; vault balance only $0.0478 |
| Bridge/funding: Relay/Across fixed fee ($0.031 on 0.00005 ETH) and min quotes exceed gross | H | H | Do not fund/bridge for this finding; prepared Polygon-funded path only; leave dust | High; economic blocker |
| Regulatory/legal: unauthorized extraction of LP principal / jurisdiction restrictions | M | M | NO-GO; do not broadcast; no funds moved; legal review before any action | N/A for NO-GO |
| Counterparty/admin: Moret deployer/admin could pause/change oracle or vault; LP holders bear loss | L | M | No admin functions needed for rebalance; state verified; value dust; LP supply unchanged means LP holders lose $0.0478 | Low |
| Token behavior: USDC.e blacklist/transfer restriction (if blocked) causes transfer revert | L | L | Preflight fork sim proves transfer from vault to attacker succeeds at pin; USDC.e standard proxy; abort on revert | Low |
| Chain/state: Polygon reorg or future state change invalidates tx | L | L | Single recent tx; preflight fresh; no principal | Low |

- **Worst-case loss** (including gas/bridge): prepared attacker loses gas **~$0.0119–$0.0174** (0.22–0.32 POL at pin) if tx reverts/drained; from ETH treasury, funding 0.00005 ETH ($0.0774) loses **~$0.0313** in Relay execution fee plus gas ~$0.0119 even if exploit succeeds (gross $0.0449 partially offsets), and returning value is uneconomic; absolute worst case lose the **$0.0774** funding transfer if route fails/reverts (Relay refund handles unused, but no profit). No collateral/principal is locked or at risk; exploit is atomic.

## 9. Execution package

- Files (all under `broadcast/`): `README.md` (commands/env/addresses/abort/private route/rollback), `run.sh` (default dry-run: preflight + fork test; `--broadcast` delegates to `submit.sh`), `submit.sh` (requires `CONFIRM_BROADCAST=YES_BROADCAST_EX-251`, `PRIVATE_KEY`, `RPC_URL`; re-runs preflight then `forge script ... --broadcast`), `preflight.py` (read-only chainid/codehash/balance/gas checks), `src/BatchDrain.sol` (constructor-only N-call drain + USDC sweep to deployer), `script/Exploit.s.sol` (`vm.startBroadcast` with `PRIVATE_KEY` from env), `test/MoretPoC.t.sol` (fresh fork proof + negative controls), `unsigned_tx.json` (unsigned contract-creation tx chainId 137, gasLimit 1,200,000, creation bytecode for `BatchDrain(18)`), `foundry.toml` (out/cache in `/tmp/ex251-*`), vendored `lib/forge-std/` (unlisted).
- Exact commands:
  - Dry-run: `cd execution-campaign/reports/EX-251-moret-rebalance-drain/broadcast && bash run.sh --dry-run` (no key). Expected: preflight OK at latest (vault 47,810 raw, supply 1e18, code hashes match), 3 fork tests PASS (`attacker_gain_raw 44924`, `vault_left_raw 2886`, 10-call 37,763, negative controls revert).
  - Guarded broadcast (not recommended): `export PRIVATE_KEY=...; export RPC_URL=<private/validator Polygon RPC>; export CONFIRM_BROADCAST=YES_BROADCAST_EX-251; bash run.sh --broadcast`.
- Preflight checks/abort: chainId==137; runtime bytes/sha256 of vault/oracle/mathlib exact; vault USDC >0; gasPrice <=1000 gwei; warn if totalSupply !=1e18 or balance changed. Abort if any fail. `submit.sh` never prints key; no key in commands/files.
- Simulation/fork evidence: `evidence/fork_poc_fresh.log`, `fork_payout_curve.log`, `fork_batch_optimization.log`, `fork_constructor_and_optimization.log`, `fork_trace_call0.log`, `dryrun.log`, `economics_raw.json`, `calculations.json`, `live_state_pinned.json`, `bridges_raw.json`.
- Private-mempool submission command: set `RPC_URL` to own Bor node or bloXroute Protect Polygon/private validator RPC (requires account; UNVERIFIED) and run `submit.sh`; never public mempool for more than gas you can lose.
- Rollback/exit plan: single contract-creation tx; if it reverts nothing moves (only gas); if it succeeds, helper receives USDC.e and immediately transfers all to deployer in constructor, leaving zero in helper and no owner/withdraw function. Exit dust: keep on Polygon or swap; do not bridge ($0.045 gross < bridge minimum/fee). No approvals were granted (`BatchDrain` makes no approve calls).

## 10. Verdict and reasoning

**NO-GO (`no_go`)** — decisive verified blocker: **maximum gross extractable value is the vault's entire balance 47,810 raw USDC.e = $0.047799** (fresh pin 99926232; fork-proven 40 calls 47,713 raw left 97; 18-call constructor 44,924 raw; LP supply 1e18 unchanged), which is **104.6× below the $5 GO floor**. Even the best-case prepared Polygon-funded net is **+$0.033023** after gas ($0.011891), and from the ETH treasury the minimum Relay funding quote (0.00005 ETH = $0.077417, ~$0.031 execution fee) plus repatriation fixed costs make expected net now **$0.00** (realizable value after exit = $0). The bug is real and live (permissionless, repeatable, fork-pass), not a false positive, but the vault is ~$0.048 and one-shot. What would change verdict: vault USDC.e balance rises above $5 (new deposits/donation/victim funding) or another Moret holder becomes exploitable with >$5 reachable; then re-run preflight/fork and optimize N. Residual caveats: Relay 137→1 and LiFi quotes rate-limited on final run (earlier single call existed; cost order-of-magnitude > gross); private bloXroute endpoint availability UNVERIFIED; `getOption(0)` multiplier moves slightly with oracle/option state (fresh rate used; payout still bounded by vault balance). No broadcast/sign/transfer performed.

## 11. Evidence index

- `evidence/live_state_pinned.json` — raw Polygon RPC reads at block 99926232 (header, chain id, gasPrice, code hashes, 17 USDC balances/supplies, deployer nonce, raw `eth_call`).
- `evidence/collect_live.py` — read-only collector (reproducible).
- `evidence/collect_economics.py`, `evidence/economics_raw.json`, `evidence/calculations.json` — exact gas/payout/pricing arithmetic and optimization table.
- `evidence/collect_bridges.py`, `evidence/bridges_raw.json` — Relay 1→137 quotes (0.00005/0.0002/0.001/0.01 ETH, 0.000001 fail), Relay 137→1 rate-limit, Across `ROUTE_NOT_ENABLED`, Polygon PoS root contract code check.
- `evidence/fork_poc_fresh.log` — fresh fork test at pin (10 calls payout 37,763; 40 calls 47,713; all 17 holders only 0x6585 succeeds; LP supply unchanged).
- `evidence/fork_payout_curve.log` — 60-call payout curve/new balances.
- `evidence/fork_batch_optimization.log`, `evidence/fork_constructor_and_optimization.log` — constructor batch N=20/40/60/100/200 gas, N=18 constructor drain, 8/10 call comparisons.
- `evidence/fork_trace_call0.log` — full `-vvvv` trace showing getOption(0), unwindOption(0), muldiv/ethmul, transfer 6,906 and event.
- `evidence/source_decompiled_0x6585.sol`, `evidence/source_abi_0x6585.json` — heimdall decompilation of live runtime code at pin (selector 0x7d7c2a1c preserved; unresolved struct/selector details).
- `evidence/dryrun.log` — `bash run.sh --dry-run` output (preflight + 3 fork tests PASS).
- **UNVERIFIED blockers:** Relay 137→1 live USDC.e bridge quote got HTTP 429 on final collector run (earlier ad-hoc route existed; canonical Polygon PoS bridge and L1 gas clearly exceed $0.045 gross); LiFi quote rate-limited 1005; bloXroute protected Polygon endpoint availability requires account; exact `getOption(0)` semantic source not verified on-chain beyond heimdall unresolved + live trace; no other UNVERIFIED dependency affects the <$5 NO-GO blocker because gross ceiling alone is $0.047799.
