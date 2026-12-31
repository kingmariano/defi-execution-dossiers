# EX-289 — Perseid Finance — Scroll

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T01:35:15Z / block 37384070
**Dossier:** `extractables/conditional/EX-289-perseid-finance-farm-harvest-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The deployed Perseid farm on Scroll still has the discontinuous reward-debt bug:
`harvest(1, staker)` paid **92,300.103... PED** then four further calls drained the
farm's entire **18,480,744.311445967855686808 PED** balance in a fresh fork at block
**37384070**. **But the payout goes only to the existing staker `to` address; a fresh
caller receives 0, and `deposit`/`withdraw` revert `"Farm: not start yet"`
(`tokenPerBlock=0`).** There is no permissionless attacker path without an existing
staker private key. Second blocker: the only PED market (iZiSwap PED/USDT
`0x47ED…fcDF`) holds just **4.817651 USDT** with zero active liquidity, so even a
cooperating staker can realize **≤$4.817651 gross (<$5)** before gas/bridge. Verdict:
**NO-GO (`no_go`)**; attacker expected net **$0**.

## 1. Dossier re-derivation against live state

- **Protocol/chain:** Perseid Finance on **Scroll** (chain id 534352), fresh pin
  block **37384070** (`0x23a6f86`, hash `0x4ebc8453564017a5161f4e134b14799e7bf84c46d7adffc2c86018240d2761d2`,
  timestamp `2026-12-30T01:35:15Z`), vs dossier pin 37304000 (2026-12-28T05:05:38Z).
  **`pocs/INDEX.csv` says chain "BSC" — wrong:** live farm code is on Scroll and BSC
  `0xC692…DCFD` has code size 0; BSC token `0x274f…286` is a separate unrelated
  `$PED`/Perseid Finance token, no farm at this address.
- **Deployed code unchanged:** Farm proxy `0xC692CA3066C84012C616989Bc7fD9659f16DDCFd`
  runtime 2,227 B `0x4d9b…d83e`; EIP-1967 implementation slot reads
  `0x55fc34Fca0756B3E2D605000E5AeacB196DC6C90`; implementation runtime 22,416 B
  keccak `0x1f5ec69ecb33afbaf53c97313923e8cbd9672f08e9b6cba8a0fd3c21b4c7ba19`
  (matches dossier); PED `0xfeC65bFB6e5BbCC9ab8aE98f62A8AaB2EA51c495` runtime 5,658 B
  `0x3b03…d3aa`, totalSupply `50,000,000e18` fixed.
- **Bug path in deployed bytecode:** `pendingRewardToken(pid,user)` returns
  `accrued - rewardDebt/5` in the `accrued <= rewardDebt` branch instead of 0; the
  repeated-harvest branch does not advance `rewardDebt`. Live first pending at pin:
  `92,300.103446639784131891 PED` for staker `0x37F3…d67A` (amount
  `896,381.299124309029192989`, rewardDebt `6,324,111.880639282821553116`).
- **Live state at fresh pin:** farm PED balance
  `18,480,744.311445967855686808 PED` (unchanged); `tokenPerBlock=0` (unchanged);
  `getPoolLength=8`; pool 1 vault `0x5b3e…A12e` holds `912,557.108596039123383207`
  PED; owner `0x938ce9…18B5`; pool 1 deposited `912,557.108596...`; 8 pool infos
  unchanged. iZiSwap pool holds `9,959,121.466009116056447461 PED` and raw USDT
  `4,817,651` = **$4.817651**; `state()` last two words (liquidity/liquidityX) = 0.
- **Fresh fork proof (`evidence/forge_fresh_poc.log`, `broadcast_dryrun.log`):**
  `test_exploit_harvest_repeated_drain` PASS at block 37384070 — 5 calls drain all
  18,480,744.311445967855686808 PED to staker; `test_fresh_keeper_gets_zero_and_gas`
  PASS — KEEPER PED before 0 / after 0, staker receives exactly pending (first call
  gas 91,590); `test_fresh_attacker_cannot_create_stake` PASS — deposit and withdraw
  revert `"Farm: not start yet"`, fresh harvest pays 0; 256 fuzz runs PASS.
- **Differences vs dossier:**

| Dossier claim (block 37304000) | Fresh live (block 37384070) | Effect |
|---|---|---|
| Chain Scroll (but INDEX.csv says BSC) | Scroll 534352 confirmed; BSC code 0 | metadata error only |
| "permissionless `harvest(1, staker)` drains ... to `to`" | confirmed; **caller gets 0; only staker `to` receives**; fresh deposit/withdraw disabled | **decisive attacker-access blocker** (dossier already notes precondition) |
| farm PED 18,480,744.311445967855686808 | unchanged | bug still live |
| pending first 92,300.103446639784131891 | unchanged | bug still live |
| iZi pool 9,959,121.466 PED / 4.817651 USDT / liquidity 0 | unchanged exact | realizable ≤$4.82 <$5 |
| nominal value ~$363,946 at $0.01969 | not cashable; only $4.82 USDT pool side, 24h volume $0 | mark is not realizable value |
| 14 nonzero stakers | not independently enumerated (UNVERIFIED count); at least documented staker has 896,381.299 PED | still requires a victim staker key |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Scroll:** Relay quote `0.001 ETH` ($1.541492) →
  **0.000959874053236407 ETH** on Scroll (out $1.479638, impact $0.061854, ETA
  ~2 min, chain 1→534352); `0.01 ETH` → 0.009946374053236407 ETH (impact $0.082664).
  Saved raw: `evidence/bridge_quotes_relay.json`. Scroll uses **native ETH** as gas
  token (no wrap needed). Fallback: official Scroll bridge
  `L1GatewayRouter 0xF8B1378579659D8F7EE5f3C929c2f3E332E41Fd6` (`depositETH`,
  L1 gas + small L2 message fee, longer proof time) or CEX withdrawal (KYC).
- **Scroll → ETH:** Relay quote `0.001 ETH` ($1.541492) →
  **0.000984528296703747 ETH** on Ethereum (out $1.517642, impact $0.023850, ETA
  ~4 min). Fallback: official `L2GatewayRouter 0x4C0926FF5252A435FD19e10ED15e5a249Ba19d79`
  withdrawal (proof/finalization delay, L1 claim gas) or CEX. USDC Scroll→Ethereum
  Relay 5 USDC → 4.948731 (fee $0.050920).
- **Profit asset PED:** no bridge/CEX route. Only PED market is iZiSwap
  `0x47ED…fcDF` with **4.817651 USDT** total and zero active liquidity; CoinGecko's
  $0.01969 mark / ~$197k "liquidity" is derived from the 9.96M PED pool balance with
  $0 24h volume. **Net repatriable value is at most $4.817651 USDT gross**, before
  any gas/bridge. Realizable value for the 18.48M PED cannot fund the $5 floor.

## 3. Private mempool / front-running

- **Scroll** is a centralized-sequencer zkEVM: there is **no public pending-tx
  mempool and no Flashbots Protect / MEV Blocker endpoint**; the sequencer orders
  transactions FCFS in a private queue. Submit directly to the official sequencer RPC
  `https://rpc.scroll.io` (used as `PRIVATE_RPC_URL` in `submit.sh --broadcast`) or
  your own node. No bundle API exists.
- **Copycat analysis:** proceeds cannot be redirected — `harvest(pid,to)` computes
  pending from `to` and pays `to`; a copycat calling the same function only gives
  the staker more PED. For an actual staker, copying is harmless. There is no
  extractable MEV for a third party because the beneficiary is fixed to the staker.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (PED):** **impossible.** Required principal
   for `harvest` is zero (gas only), and the blocker is identity, not liquidity. Even
   if PED were borrowable, the borrower must have nonzero
   `userInfo[1][borrower].amount`; deposit/withdraw revert `"Farm: not start yet"`
   (`tokenPerBlock=0`), so a flashloan cannot create historical stake. Provider checks
   at pin (`evidence/lender_checks.json`): Aave V3 Scroll Pool
   `0x11fCfe756c05AD438e312a7fd934381537D3cFfe` has 1,933 B code and
   `FLASHLOAN_PREMIUM_TOTAL=5` (5 bps), but `getReserveData(PED)` returns all-zero
   config / id 0 / aToken 0 — **PED is not a listed reserve**. Canonical Balancer
   Vault address `0xBA12222222228d8Ba445958a75a0704d566BF2C8` has 1,456 B code but
   `flashLoanFeePercentage()` is empty/non-decodable and PED balance 0 (not a usable
   Balancer Vault on Scroll). Morpho Blue canonical address code 0. Uniswap V3 factory
   address `0x1F98…F984` has code but no PED market (only iZiSwap pool with $4.82
   USDT and zero active liquidity).
2. **Acquisition-only flashloan:** impossible/unnecessary — no on-chain market or
   transferable token for a farm stake; `userInfo` keys to address and is not
   transferable; vault shares are gated to the farm and do not confer userInfo.
3. **LP/receipt/PT token flashloan:** not applicable — no receipt/LP token represents
   pool-1 stake.
4. **Flashloan + collateralized loop:** impossible — no borrowable stake/collateral
   market; cannot loop an existing address's userInfo.
5. **Cross-chain / non-atomic variant:** not a valid attacker path. An attacker could
   only persuade an existing staker off-chain to call `harvest` and share proceeds;
   that requires victim cooperation/private key, is not permissionless, and the total
   realizable exit is ≤$4.817651 USDT.
6. **Final determination:** **impossible** (`flashloan_feasible=false`,
   `flashloan_provider=none — PED reserve absent`, `flashloan_fee_usd=0`).

## 5. Minimum capital and loopability

- **All-in minimum:** 0 principal (harvest moves no assets); gas only — measured
  first call 91,590 gas, 5-call upper bound ~460,000 L2 gas at 120,107 wei =
  ~$0.000085, Scroll L1 data fee `getL1Fee(100 bytes)=150,207,056,628 wei` ×5 ≈
  $0.001157 at ETH $1,541; total **~$0.00124** (recorded min_capital_usd=$0.01 with
  buffer). If funding from an ETH treasury via Relay 0.001 ETH quote = **$1.5415**.
  Both fit $500; capital is not the blocker.
- **Loopability:** the bug is repeatable within one farm balance (5 calls) but the
  stream is bounded by the **single finite farm balance** and, decisively, is not
  permissionless: attacker cannot obtain a beneficiary stake. No cumulative curve
  reaches $5; even if attacker had a staker key, gross exit is capped at $4.817651
  USDT and gas/bridge only lowers it. Loopable=false, loops=0 (no attacker path).
  Time-based waiting/epochs do not unlock fresh deposits (`tokenPerBlock=0`).

## 6. Maximum profit and siblings

- **Attacker maximum extractable:** **$0** (expected and max) — no staker key means no
  payout; caller gets 0. Best cooperative staker theoretical gross ≤ **$4.817651**
  USDT (entire iZi pool USDT balance), net <$5 after gas/bridge.
  `expected_profit_now_usd=0`, `max_profit_usd=0` (attacker).
- **Sibling table:**

| Target | Chain | Address | Liquidity/TVL | Est. extractable | Status | Evidence |
|---|---|---|---|---:|---|---|
| Same farm other pools 0–7 | Scroll | Farm `0xC692…DCFD` | single farm PED balance 18.48M; vault pool1 912,557 PED | $0 attacker (same single balance; staker-gated) | live, same bug branch applies to any nonzero userInfo; single balance | `live_state_fresh.json` |
| Pool-1 vault PED custody | Scroll | `0x5b3e…A12e` | 912,557.1086 PED | $0 | withdraw/deposit only callable by farm; no public drain | dossier/recon; code check |
| Old farm `0xD21De5dDEa60039100A67876932A6Aa418155013` | Scroll | impl `0x1845a832…`, MMT reward | 4.842M MMT, ~$75 pool | $0 | no repeated-harvest bug per dossier PoC (UNVERIFIED re-run); different token/contract | dossier recon |
| Vesting contracts `0x2B17…68f0` (5M PED) / `0x66Ff…d102` (500k MMT) | Scroll | — | 5M PED / 500k MMT | $0 | owner/beneficiary only; claim reverts per dossier (not re-run) | dossier recon |
| BSC `$PED` token `0x274f…286` | BSC | — | separate token, no farm at 0xC692 | $0 | unrelated/no farm code on BSC (0 B) | `live_state_fresh.json` bsc_crosscheck |
| Duplicate EX check | all 416 pocs + existing EX reports | — | none | — | only EX-289 references these addresses | `pocs/INDEX.csv` grep |

- **What caps total:** beneficiary identity (staker key) and the $4.82 USDT exit
  pool. No bridge/legal route can convert 18.48M PED into >$4.82.

## 7. Timing, locks and maturity

- **Gate:** owner must authorize/whitelist staker? No — any existing staker can call;
  but attacker must possess that staker key. Fresh deposits are disabled
  (`tokenPerBlock=0`), and owner could re-enable `setTokenPerBlock`/`setStartTimestamp`
  only as privileged owner (`0x938ce9…18B5`), which we do not control. No
  permissionless trigger can manufacture a stake or a new PED buyer.
- **Locks/maturity:** no lock on harvest; calls settle atomically. No >24h maturity
  would help: waiting does not change the $4.82 exit cap or grant a stake.
  `maturity_days=0`, `maturity_date=""`.
- **Dated calendar:** none applicable (NO-GO). If a staker cooperates: T0 preflight
  at pin → 5 harvest txs (~5 blocks) → PED in staker wallet → iZiSwap PED→USDT at
  best ≤$4.82 (zero active liquidity) → bridge USDT to ETH (fee ~$0.05). No step
  yields ≥$5.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: farm implementation upgraded/fixed or PED token changed | L | H | Preflight checks EIP-1967 impl slot `0x55fc…` and code; abort on change | Owner could upgrade anytime |
| Smart contract: harvest revert/underflow when balance insufficient | L | L | Loop stops when farm balance 0; fork-tested 5 calls | none; dust gas only |
| Market: PED exit liquidity only $4.82 and zero active liquidity | H | H | Treat realizable as ≤$4.82; do not mark at CoinGecko $0.01969 | Decisive <$5 blocker |
| Execution: RPC failure/nonce/ordering, one of 5 calls fails mid-drain | M | L | Atomic per call; stop condition; retry; own sequencer RPC | Gas dust only |
| MEV/front-running: copycat harvest | L | L | Payout fixed to staker `to`; no third-party profit | none |
| Bridge: Relay/Scroll bridge delay/failure, USDT depeg | L | M | Fallback official Scroll L2GatewayRouter or CEX; tiny amount | ≤$4.82 at risk for staker |
| Regulatory/legal: CEX KYC/sanctions, securities/token classification | M | M | On-chain only; legal review; PED dead/illiquid | Reputational/legal > upside |
| Counterparty/admin: owner EOA `0x938c…` can pause/upgrade/sweep | H | H | Preflight code/slots; small time window; no funds deposited | Owner-controlled protocol, no recourse |
| Victim-cooperation: requires an existing staker private key / victim action | H | H | None permissionless; do not pursue | Decisive NO-GO blocker |
| Token behavior: PED non-standard/fixed supply, pool zero liquidity | M | H | Live balance/state reads; cap by actual USDT | Cannot sell large PED |

- **Worst-case loss:** for a fresh attacker key, 0 funds at risk if they stop at
  preflight; if they waste gas on a 5-call simulation, <$0.002 L2+L1 gas. If funding
  via bridge minimally, ~$1.54 quote could be spent and mostly recovered; no
  principal is ever locked by harvest. A cooperating staker risks leaving PED
  unsellable (worth $0 realized if no USDT buyer) and pays gas.

## 9. Execution package

- `broadcast/script/Exploit.s.sol` — Foundry script with `DRY_RUN=true` default:
  on a fork at block 37384070 it simulates the documented staker via `vm.prank` to
  prove the 5-call drain, plus negative controls: fresh caller gets 0, fresh
  deposit/withdraw revert `"Farm: not start yet"`. Broadcast mode reads `PRIVATE_KEY`
  from env, requires `CONFIRM_BROADCAST=true`, chain 534352, impl slot unchanged,
  `tokenPerBlock=0`, and **requires the signer itself to have `userInfo[1].amount >0`**
  (otherwise aborts with `EX289 NO-GO: beneficiary has zero stake; fresh deposits
  disabled`).
- `broadcast/submit.sh` / `run.sh` — guarded launcher: dry-run default; broadcast
  requires `--broadcast` + `CONFIRM_BROADCAST=YES_BROADCAST_EX-289` + `PRIVATE_KEY`
  + `PRIVATE_RPC_URL` chain 534352 + preflight farm PED>0/tokenPerBlock=0.
  `broadcast/unsigned_txs.json` gives 5 unsigned `harvest(1, staker)` reference tx
  templates (replace signer/nonce with an existing staker account only).
  `broadcast/README.md` has exact commands, addresses, expected output, abort
  conditions, explorer links and rollback.
- **Exact dry-run command:** `cd broadcast && ./submit.sh --dry-run` (or
  `DRY_RUN=true forge script script/Exploit.s.sol:ExploitScript --fork-url "https://scroll-rpc.publicnode.com" --fork-block-number 37384070 --gas-limit 30000000 -vv`).
  Verified in `evidence/broadcast_dryrun.log` and `evidence/submit_dryrun.log`:
  `fresh_caller_PED_after: 0`, `fresh_deposit_withdraw_revert: true`,
  `calls_used: 5`, `staker_gain: 18480744311445967855686808`.
- **Simulation evidence:** `evidence/forge_fresh_poc.log` (4/4 PASS at fresh pin,
  including 256 fuzz runs) and `evidence/live_fork_test.sol` source.
- **Private-mempool submission:** no public mempool; use official Scroll sequencer
  RPC `https://rpc.scroll.io` as `PRIVATE_RPC_URL`; no bundle API. Broadcast aborts
  for any key without existing stake.
- **Rollback/exit:** each harvest is atomic and sends PED directly to `to`; a failed
  later call leaves already-paid PED with staker, no funds stuck in script. No
  collateral/flashloan to unwind; worst-case gas dust <$0.01.

## 10. Verdict and reasoning

- **Verdict: NO-GO (`no_go`), confidence HIGH.** Two independent verified blockers:
  1. **Attacker access:** `harvest(1, to)` pays only the existing staker `to`; a fresh
     address gets 0, and `deposit`/`withdraw` revert `"Farm: not start yet"`
     (`tokenPerBlock=0`). No permissionless way to acquire a userInfo stake;
     flashloans cannot create historical state; no strikable token. Requires victim
     private key — not an attacker path.
  2. **Exit liquidity:** the only PED market holds **4.817651 USDT** with zero active
     liquidity (`state()` liquidity/liquidityX=0); 18.48M PED cannot realize ≥$5 even
     for a cooperating staker. Gross cap $4.817651 before gas/bridge.
- **What would flip the verdict:** (a) an attacker-controlled existing staker key
  (not something to assume), plus (b) a live PED exit market with >$5 USDT liquidity
  and active liquidity; or owner re-enabling `tokenPerBlock`/deposits *and* a fresh
  PED buyer with >$5 exit — none exists. Also a different contract version with
  permissionless receiver `to` redirect would be a new finding.
- **Residual caveats:** 14-staker count, old farm, vesting, vault insolvency are
  dossier claims not re-enumerated/re-run (UNVERIFIED); none affects the decisive
  blockers. No broadcast/sign/transfer; no keys used.

## 11. Evidence index

- `evidence/live_state_fresh.json` — raw JSON-RPC at Scroll block **37384070**:
  block header/hash/timestamp, code sizes/hashes, EIP-1967 impl slot, PED balances,
  userInfo/pending tokens, tokenPerBlock, 8 pool infos, iZiSwap state/balances,
  Aave Scroll premium/reserve(PED), negative eth_calls, BSC cross-check. RPC
  `https://scroll-rpc.publicnode.com` (keyless, public).
- `evidence/forge_fresh_poc.log` — fresh fork test at pin 37384070: 4 tests PASS
  (drain, fresh-attacker cannot stake, keeper gets zero + gas, 256 fuzz runs).
- `evidence/live_fork_test.sol` — fork test source for that log.
- `evidence/broadcast_dryrun.log`, `evidence/submit_dryrun.log` — Foundry script
  dry-run at pin with `vm.prank` staker proof and fresh-caller/deposit controls.
- `evidence/calculations.json`, `calculations.md` — exact drain, gas/L1 fee,
  iZiSwap balances/state, Relay quotes, min capital, max extractable.
- `evidence/bridge_quotes_relay.json` — raw Relay quotes for ETH↔Scroll and USDC.
- `evidence/lender_checks.json`, `negative_controls.json` — flashloan hypotheses
  (Aave PED reserve absent, Balancer non-functional, Morpho absent) and controls.
- `evidence/reconciliation.md`, `unverified.md` — dossier/INDEX differences and
  UNVERIFIED notes (staker count 14, old farm, etc.).
- Pinned block/hash: Scroll **37384070** /
  `0x4ebc8453564017a5161f4e134b14799e7bf84c46d7adffc2c86018240d2761d2`
  (2026-12-30T01:35:15Z). No broadcast, sign, approve or fund movement occurred.
