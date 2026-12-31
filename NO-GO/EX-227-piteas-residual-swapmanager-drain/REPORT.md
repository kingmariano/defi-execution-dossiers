# EX-227 — Piteas — PulseChain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T01:26:25Z / PulseChain block **28435113**
**Dossier:** `extractables/executable_now/EX-227-piteas-residual-swapmanager-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The bug is live and permissionless at fresh pin **28435113**: `PiteasRouter.swap` forwards a
  caller-supplied route to the active SwapManager (`0x58aB37D0...37baA9`), which spends its own
  residual ERC-20 balances. The SwapManager still holds **786,107,203,172,191 wei PAXG**
  (0.000786107203172191 PAXG), quoting **548,508.990426960868724844 WPLS** and exiting on PulseX
  to **2,694,947 raw USDC ($2.69428)** at pin.
- **All-token fork bound:** sweeping all 30 ERC-20 residuals held by the SwapManager (Blockscout
  enumeration) yields 14 successful swaps totalling **550,959.113453507128281828 WPLS →
  2,706,982 raw USDC = $2.70631 gross** at pin (CASHX reverts on transferFrom; Atropa has no pair;
  remaining dust). **Gross ceiling < $5 before gas**, so no cost optimization or flashloan can make
  this reach $5.
- **All-in net now: $2.68** after target gas (~$0.002), bridge burn fee 0.30% (~$0.0081), Ethereum
  claim gas (~$0.004) and PulseChain burn gas; **max net $2.69**. The dossier's ~$2.79 used a stale
  reference price ($5.1839e-6/WPLS); live on-chain USDC/WPLS price is **$4.92878e-6/WPLS** and
  actual exit output is 2.694947 USDC.
- **Capital:** operating 1 wei WPLS + ~412 PLS gas (~$0.002), all-in funding via official
  PulseChain bridge minimum 50,000 WPLS (~$0.246) + Ethereum gas (~$0.005) ≈ **$0.25** << $500.
  Flashloan is **unnecessary** (exact dust numbers in §4).
- **Decisive NO-GO blocker:** maximum extractable net/gross is **$2.69–$2.71**, below the **$5**
  threshold (and active SwapManager residual is one-shot, not a time-accruing stream). What would
  flip it: PAXG residual grows ~1.86× (to ~0.00146 PAXG, worth ~$5 at ~$3,425/PAXG) or WPLS rises
  ~1.86× / additional valuable residual tokens accumulate in the active SwapManager.

## 1. Dossier re-derivation against live state

- **Chain / pins:** PulseChain, chain id 369. Dossier pin **28417220**; fresh pin **28435113**
  (`0x9777ab24367e80667295546a0b2b737e68858117e9cbbc4ab7d692bce850ea2d`, timestamp 1798593985 =
  **2026-12-30T01:26:25Z**), 17,893 blocks later. Raw reads: `evidence/pls_fresh_raw.json`,
  `evidence/residual_quotes_fresh.json`, `evidence/blockscout_sm_token_balances.json`.
- **Deployed code / storage (unchanged):**
  - `PiteasRouter` `0x6BF228eb7F8ad948d37deD07E595EfddfaAF88A6`: 7,450 B, codehash
    `0xb5258c97b5eab452bf93b61916631704898cc81bcbb2dff8524c3215a8f1454b`; storage slot1 =
    active SwapManager `0x58aB37D02696A481E2e5b5779967F3F4d237baA9`; `owner()` =
    `0x36900BA76b5aca81CD39D04e748CfdEe489aa6A4`. Verified source in
    `evidence/source_router_active.sol`: `swap(Detail,bytes)` checks `srcAmount/destMinAmount/data`,
    measures `beginBalance` of `destToken` on router, calls `srcToken.execute(msg.sender,
    swapManager, srcAmount, data)` (PiteasRouter transfers srcToken from caller to SwapManager, then
    calls `SwapManager.swap(data)`), measures `returnAmount = destToken.balanceOf(router) -
    beginBalance` and transfers only that delta to `destAccount`; `changeStatus`,
    `changeSwapManager`, `withdrawFunds` are `onlyOwner`.
  - Active SwapManager `0x58aB37D0...37baA9`: 17,875 B, codehash
    `0x92a4a63ef15f2f9f1fa21860dc3b80ce97a41964189d44076223744e361a3cfb`; slot0 owner
    `0x36900...6A4`, slot1 = 1, slot2 = `0x6bf2...a601` (= router `<< 8 | 1`, the onlyRouter gate),
    slot3 revenue `0x31415995...17dd`, slots 4–5 zero. Its route execution reads step inputs from
    its own ERC-20 balance (no equality check against router deposit), and it has max allowance to
    PulseX V2 router `0x165C3410fC91EF562C50559f7d2289fEbed552d9` (verified in trace:
    allowance `type(uint256).max`).
  - PulseX PAXG/WPLS pair `0xa4BF9a78Cc7A018440c5B04142E3FCf2EAF674Bf`: token0 PAXG, token1 WPLS,
    fresh reserves **0.058547284372404131 PAXG / 41,518,891.0700508 WPLS** (dossier trace reserve0
    0.05903924553 PAXG / 41,054,245.36 WPLS); WPLS/USDC pair `0x8eBe62D5e9D26b637673d91f56900233d6A4910d`
    reserves **10,507.600735 USDC / 2,131,887,316.81 WPLS** → price **$4.92877867e-6/WPLS**.
  - Live balances at pin: SwapManager PAXG `786,107,203,172,191`; WPLS 0; native PLS
    `11,246.113775879073830698 PLS` (unchanged by exploit; not spendable through the ERC-20 route);
    Router native PLS `6,743,769.287468059175384417 PLS` and WPLS `3.438416502595921922` (protected
    by balance-delta accounting; unchanged after exploit).
- **Bug path verified live:** `dossier` trace and fresh fork test show
  `PiteasRouter.swap(Detail{srcToken=WPLS,destToken=WPLS,destAccount=attacker,srcAmount=1,
  destMinAmount=1}, abi.encode(WPLS, quoteOut, deadline, [Step{target=PULSEX,
  data=abi.encode(residual,PAXG,WPLS)}]))` pulls 1 wei WPLS from attacker into SwapManager, then
  SwapManager calls `PulseX.swapExactTokensForTokens(residual PAXG, 1, [PAXG,WPLS], SwapManager,
  deadline)`, sends exactly `quoteOut` WPLS to Router, Router pays the measured delta to attacker.
  Fresh fork result: attacker WPLS gain = **548,508,990,426,960,868,724,843** (quote 548,508,990,
  426,960,868,724,844 minus 1 wei input), SwapManager PAXG → 0, Router WPLS delta **0**, native PLS
  unchanged. Freshest dry-run a few minutes later (block ~28435300) quoted 548,393.3205 WPLS →
  **2,713,537 raw USDC**, confirming state is live and moving slightly; pin arithmetic uses 28435113.
- **Fresh fork proofs** (`evidence/fork_test_harness.sol`, `evidence/fork_fresh_test.log`):
  3/3 tests PASS — PAXG exploit + USDC exit, all-30-token sweep (14 succeed, total
  `550,959,113,453,507,128,281,828 WPLS`, `2,706,982` USDC), and negative controls (direct
  `SwapManager.swap` from non-router reverts; unknown target reverts; Router WPLS delta 0).
- **Difference table (dossier vs live):**

| Item | Dossier | Fresh live pin 28435113 | Difference |
|---|---|---|---|
| Pinned block | 28417220 | 28435113 | 17,893 blocks later; code/slots same |
| PAXG residual in SwapManager | 786,107,203,172,191 wei | same 786,107,203,172,191 wei | unchanged |
| PAXG/WPLS pair reserves | 0.0590392455 PAXG / 41,054,245.36 WPLS | 0.0585472844 PAXG / 41,518,891.07 WPLS | -0.83% PAXG, +1.13% WPLS |
| PAXG → WPLS quote | 537,910.283844 WPLS | **548,508.990427 WPLS** | +1.97% (pair ratio moved) |
| WPLS USD reference | $5.1839e-6/WPLS (DefiLlama) | **$4.92878e-6/WPLS** on-chain USDC/WPLS pair; $4.8967e-6 DefiLlama at pin | -4.9% |
| PAXG gross value | ~$2.79 | **$2.69428** actual USDC exit ($2.694947 USDC) | -3.4% (live price + exit) |
| Other residual tokens | "<$0.05, CASHX etc. failed" | 30 tokens enum.; 14 sweepable, extra 2,450.12 WPLS = **$0.0120**; total all-token exit **$2.70631** | consistent; total gross still <$5 |
| Legacy managers | "hold no value except dust" | legacy SM1/2/3 hold 5,935 / 194,033 / 398,689 PLS + 57/141/154 tokens; **unreachable** (only active router; `changeSwapManager` onlyOwner) | dossier understated balances but conclusion (not extractable) holds |
| SwapManager native PLS | not mentioned | 11,246.11 PLS (~$0.055); unchanged by exploit, no route step to spend native balance | not extractable via this path |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → PulseChain:**
  - **Official PulseChain Bridge (OmniBridge, bridge.pulsechain.com)** — Ethereum token mediator
    `0x1715a3E4A142d8b698131108995174F37aEBA10D` and PLS mediator
    `0xe20E337DB2a00b1C37139c873B92a0AAd3F468bF` (both code size 1,222 B at Ethereum block
    26,739,951, gas price 44,858,406 wei); PulseChain side token mediator
    `0x4fD0aaa7506f3d9cB8274bdB946Ec42A1b8751Ef`, fee managers
    `0xba86ca0a...1dc4` and `0x91fd47af...6911` (code 3,941/3,941 B).
  - **Live on-chain fee reads** (`evidence/bridge_fee_onchain.json`, pin 28435254,
    `getFee(HOME_TO_FOREIGN_FEE/FOREIGN_TO_HOME_FEE, token)`): **Ethereum→PulseChain
    (FOREIGN_TO_HOME) = 0%**, **PulseChain→Ethereum (HOME_TO_FOREIGN) = 0.30%**
    (3,000,000,000,000,000 / 1e18) for WPLS, USDC and ETH; matches docs.
  - **Timing / minimum:** waits **65 Ethereum blocks (~13 min)** + validator signatures, documented
    typical **~14–19 min** (can stretch to 30 min or hours in gas spikes). Documented minimum
    **0.018 token units** per crossing except **WPLS min 50,000 WPLS** via PLS mediator. ETH min
    0.018 ETH ≈ **$27.67**; WPLS min 50,000 × $4.92878e-6 = **$0.2464**; USDC min 0.018 USDC ≈
    $0.018. (Minimums are from public bridge documentation, not re-read from contract state —
    see §11 UNVERIFIED.) Because ETH→PulseChain fee is 0%, using the PLS mediator with 50,000 WPLS
    (or USDC min if a USDC→PLS swap is done) is the cheapest gas-token acquisition; bridge docs
    note users without PLS often receive free gas PLS, but do not rely on it.
  - **Fallbacks:** CEX withdrawal of PLS to PulseChain (KYC), or a third-party bridge if supported;
    Relay returns `Destination chain 369 not supported` (tested live), Across available-routes has no
    PulseChain route. Gas token is native **PLS**.
- **PulseChain → Ethereum (repatriation):**
  - Swap WPLS→USDC via PulseX (quoted 2,694,947 raw USDC at pin; fork verified); bridge **USDC**
    back via official token mediator (burn on PulseChain, **0.30% fee** = 8,084.84 raw USDC =
    **$0.0081**), wait 65 PulseChain blocks (~11 min) + signatures, then **claim on Ethereum**
    token mediator `0x1715...` ~60k gas × 44,858,406 wei = $0.00414. Receive ~2.68686 USDC
    (≈$2.6862 at $0.999753) on Ethereum.
  - **Fallbacks:** bridge WPLS via PLS mediator (min 50,000 WPLS; 548k WPLS > min) and sell WPLS on
    Ethereum venue (thin, not recommended); keep USDC on PulseChain if bridge fails (no loss of
    principal, just not on Ethereum); CEX deposit if available. Bridge contract is upgradeable with
    single-key admin roles per docs (counterparty risk) — only bridge the small profit slice.
- **Net repatriated value:** fork PAXG-only gross $2.69428 − target gas $0.00203 − USDC bridge fee
  $0.00808 − PulseChain burn gas $0.00034 − Ethereum claim gas $0.00414 = **$2.67969**
  (≈ **$2.68**); all-token max net **$2.69168** (≈ **$2.69**). Both < $5.

## 3. Private mempool / front-running

- **PulseChain:** no documented private mempool, Flashbots Protect, MEV Blocker, bloXroute/Merkle
  bundle API, or sequencer private endpoint for PulseChain. Transactions are sent to validators via
  RPC; use a trusted/private/direct node RPC through `RPC_URL` and `bash submit.sh` (no key-bearing
  URLs in files).
- **Copycat analysis:** the exploit is a single `PiteasRouter.swap` call. A searcher who sees the
  calldata before inclusion can copy it with `destAccount` changed to themselves, spend their own
  1 wei WPLS + gas, and take the residual. Mitigations: direct/private RPC, submit immediately after
  preflight, and note our own capital at risk is only 1 wei WPLS + ~412 PLS gas (**≈$0.002**); if a
  copycat wins, our sweep either reverts (`destMinAmount=1`, already-drained PAXG yields 0 WPLS) or
  our tx is skipped, so worst-case loss is gas only.
- **Atomicity:** the exploit itself is one tx; the optional USDC exit is a second tx (if it fails,
  attacker still holds WPLS and can exit later). No `permit`/signature replay exposure.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (WPLS):** required principal is **1 wei WPLS = $4.93e-12**;
   target gas ~600k units × 687,292,980,856,916 wei/gas = **412.38 PLS = $0.00203**. Total capital
   ~$0.00203. Lenders checked live (`evidence/lender_reads.json`): **Aave V3 Pool
   `0x794a6135...14aD` absent on PulseChain (code size 0)**; **Balancer V2 Vault
   `0xBA1222...F2C8` exists (code size 24,512) holding 93.2785 WPLS** at head 28435378. A flashloan
   of 1 wei from Balancer would cost 0 fee (Balancer flashloans are fee-free) and is mathematically
   feasible, but there is nothing to borrow — the attacker already supplies 1 wei WPLS from 1 wei
   PLS, so it is **unnecessary**.
2. **Acquisition-only flashloan:** acquiring 1 wei WPLS costs 1 wei PLS ($4.93e-12) + wrap gas ~44.9k
   (~$0.00015); borrowing that is pointless and cannot pay the outer tx's PLS gas.
3. **LP/receipt/PT token flashloan:** none exists/needed; the exploit spends SwapManager residual
   ERC-20 balances, not LP/receipt/PT collateral. **Not applicable.**
4. **Flashloan + collateralized loop:** no loop — residual is a one-shot static PAXG balance; a
   flashloan adds repayment risk with zero additional value source. **Not helpful; not feasible as a
   profit loop.**
5. **Cross-chain / non-atomic variant:** execution is atomic single-tx on PulseChain; only gas
   funding uses the official bridge (non-atomic, 65-block wait). An atomic cross-chain flashloan is
   not available on PulseChain (no Aave; no cross-chain atomicity) and not required. Best funding is
   50,000 WPLS via official bridge ($0.246) or holding ~500 PLS for gas (~$0.002).
6. **Determination:** **unnecessary** (exact dust capital $0.002; even fee-free Balancer flashloan
   cannot increase the residual balance or output beyond the <$5 gross ceiling).
   `flashloan_feasible=false`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum capital:** operating principal 1 wei WPLS + ~412 PLS gas (**$0.002**); all-in
  from ETH treasury via official bridge 50,000 WPLS min = **$0.2464** + Ethereum funding tx gas
  (~$0.005) ≈ **$0.25**; fits **$500** budget easily. If user already has PLS on PulseChain,
  operating min is **$0.01** (dust). We report min_capital_usd **0.25** (all-in funding).
- **Loopability:** **not loopable** (`loopable=false`, `loops=0`, `maturity_days=0`). Once PAXG (and
  the other 29 ERC-20 residuals) are swept, the active SwapManager holds no ERC-20 value; no time
  accrual, epoch, staking, reward or referral stream exists; future residual only appears if users
  send tokens by mistake or the owner deposits, which cannot be manufactured permissionlessly.
  Profit per loop is a single fixed ≤$2.7063 gross; cumulative never reaches $5; stop condition:
  residual PAXG == 0. No maturity date.

## 6. Maximum profit and siblings

- **Optimized max at current state:** limited by the container balances. PAXG only:
  786,107,203,172,191 wei PAXG → 548,508,990,426,960,868,724,844 WPLS → 2,694,947 raw USDC
  (**$2.69428**). All 30 ERC-20 residuals enumerated by Blockscout (`evidence/blockscout_sm_token_balances.json`,
  verified on-chain at pin in `evidence/residual_quotes_fresh.json`): fork sweep of all 30 yields
  **550,959.113453507128281828 WPLS → 2,706,982 raw USDC = $2.70631 gross** (14 tokens succeed;
  CASHX `0x510c...` and `0x4C45...` revert `transferFrom`; Atropa reverts/no pair; others dust).
  Net after all costs ≤ **$2.69168**. Native PLS 11,246.11 ($0.055) is not spendable via ERC-20 route
  step and unchanged in fork; even adding it hypothetically gives ~$2.76 gross < $5.
- **Sibling / other Piteas targets table:**

| Target | Chain | Address | Value / liquidity at pin | Extractable? | Evidence |
|---|---|---|---:|---|---|
| Active SwapManager (PAXG + 29 tokens) | PulseChain 369 | `0x58aB37D0...37baA9` | PAXG $2.694 exit; all tokens $2.706 gross; native 11,246 PLS ($0.055) | Yes via Router route mismatch; **max $2.706 gross** | fresh reads + fork 3/3 PASS |
| Active PiteasRouter | PulseChain 369 | `0x6BF228...88A6` | 6,743,769 PLS ($33.2 native) + 208 token entries incl. pDAI 1e28 | No — pre-existing balances protected by beginBalance delta; withdrawFunds onlyOwner | fork: router WPLS delta 0; source |
| Legacy router | PulseChain 369 | `0x6107f669...7743` | 0 PLS; 1 M32 token | No — swap forwards to legacy_sm_0 (no value) | `pls_fresh_raw.json`, `sibling_token_balances.json` |
| Legacy SM0 | PulseChain 369 | `0x3c05730e...b4E` | 0 PLS; 1 M32 token | No | same |
| Legacy SM1 | PulseChain 369 | `0xeFc4a833...25d8` | 5,935.5 PLS (~$0.03) + 57 tokens | No — slot2 = active router; active router slot1 fixed to active SM; changeSwapManager onlyOwner | source + storage |
| Legacy SM2 | PulseChain 369 | `0x258e0bC6...A9a` | 194,033 PLS (~$0.96) + 141 tokens | No — onlyRouter active router; not called by router slot1 | source + storage |
| Legacy SM3 | PulseChain 369 | `0xFc2c4Ed...672c` | 398,689 PLS (~$1.97) + 154 tokens | No — onlyRouter active router; not called by router slot1 | source + storage |
| PiteasToken (PTS) | PulseChain 369 | `0x2A06a971...B433` | governance token, no exploit role | No | dossier/addresses; not in path |
| Other Piteas deployments (71 creations) | PulseChain only | lineage in `addresses/piteas.json` | non-core/routers; no other chain deployments | No other chain siblings found | lineage |

- **What caps total:** active SwapManager ERC-20 balances (PAXG 0.000786) and available exit
  depth; even gross exit is $2.71. Legacy managers are unreachable without owner action; router
  custody balances are delta-protected; no cross-chain Piteas deployments exist.
- **Duplicate / overlap check:** `pocs/INDEX.csv` row 228 (`EX-227,Piteas,PulseChain,28417220,...`)
  is the sole EX-227; grep of all `execution-campaign/reports/*/REPORT.md` finds no prior Piteas
  report; other PulseChain reports target different protocols (Sparkswap EX-27, Atrofarm EX-85,
  EmitZap EX-280, POWERCITY EX-291, etc.) — no duplicate target/path. No sibling creates a second GO.

## 7. Timing, locks and maturity

- **Gate:** none — `PiteasRouter.swap` is permissionless now; residual present at pin and fork
  confirmed. No oracle/epoch/keeper/victim prerequisite. Best execution window: immediately after
  preflight; the only race is a copycat sweeping the residual first.
- **Locks / maturity:** none; `maturity_days=0`, `maturity_date=""`. If funding from Ethereum is
  needed, bridge wait is ~13–30 min, but that is funding latency, not a lock on extracted value.
  No way/need to shorten a lock.
- **Dated calendar:** T0 preflight → (if unfunded) T0+~13–30 min official bridge ETH/USDC/WPLS →
  T1 wrap 1 wei PLS to WPLS + approve → T1+1 block atomic `PiteasRouter.swap` sweep → next tx
  PulseX swap to USDC (same block or next) → bridge USDC PulseChain→Ethereum (~11–30 min) → claim
  on Ethereum (~$0.004 gas) → Ethereum treasury. If already funded with PLS: T0→T0+2 blocks.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: router/SwapManager upgraded/paused or guard added | L | M | Preflight codehash + slot1 check; fork PASS; source verified | Low; owner could change manager/status, preflight catches |
| Smart contract: residual already swept by another caller | M | L | Abort if PAXG balance == 0; tx reverts safely; loss gas only | ~$0.002 |
| Market: WPLS/PAXG price move or pair liquidity shift | M | L | Live getAmountsOut quote at broadcast; 99% min USDC floor (2.0 USDC abort); exit USDC same sequence | Output varies ~±1–2%; still ~$2.7, never ≥$5 |
| Market: USDC depeg (1:1 bridged USDC) | L | L | USDC is bridged stable; price $0.99975 at pin; exit USDC instead of keeping volatile WPLS | <1% |
| Execution: gas spike / RPC failure / revert | M | L | PulseChain gas ~$0.002; trusted RPC; dry-run; tx reverts atomically; abort floor 2.0 USDC | Gas only |
| MEV/front-run: copycat modifies destAccount and steals residual | M | L | Private/direct RPC, immediate submission; only 1 wei WPLS + gas at risk; if copied tx reverts, loss gas | ~$0.002; residual lost to copier (not our funds) |
| Bridge: official PulseChain bridge delayed/upgraded/insolvent or min issue | M | M | Bridge only ~2.7 USDC profit (0.3% fee); min 50k WPLS funding; fallback CEX/keep USDC on PulseChain; split small | If bridge compromised while bridging, lose ≤$2.70 |
| Regulatory/legal: none; permissionless swap, no KYC/allowlist, self-custody | L | L | No regulated intermediary; small size | Negligible |
| Counterparty/admin: SwapManager owner `0x3690...6A4` can withdraw residual at any time; router owner can pause | M | M | Execute promptly; preflight balance; owner has not withdrawn at pin; low value | Residual could disappear; no loss to attacker beyond gas |
| Token behavior: non-standard/fee tokens (CASHX), no pair (Atropa) | M | L | Fork-tested all 30; only sweepable tokens counted; CASHX/Atropa excluded; PAXG standard | Extra $0.012 excluded already |

- **Worst-case loss:** if already funded, at most gas ~$0.002 (revert/copycat). If funding via
  bridge min 50,000 WPLS ($0.246) and abandoning/losing funds, worst-case ~**$0.25** plus Ethereum
  gas (~$0.005); if bridging the ~$2.7 profit and the bridge fails, loss capped at **≤$2.71**
  (bridge only after sweep, small slice). All far below $500.

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/foundry.toml`, `broadcast/run.sh`,
  `broadcast/submit.sh`, `broadcast/script/PiteasResidualSweep.s.sol`, `broadcast/tx_unsigned.json`.
- **Exact commands (env names only):**
  ```bash
  cd execution-campaign/reports/EX-227-piteas-residual-swapmanager-drain/broadcast
  export RPC_URL="<PulseChain RPC URL>"
  bash run.sh                 # dry-run: preflight + fork simulation, sends nothing
  # explicit broadcast only:
  export PRIVATE_KEY="<your key from secret env>"
  export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX227_NO_GO
  bash submit.sh
  ```
- **Preflight checks:** chain id 369; RPC_URL non-empty; Router codehash
  `0xb5258c97...f1454b`; SwapManager codehash `0x92a4a63e...a3cfb`; router slot1 == SwapManager;
  PAXG residual > 0; quote > 0; USDC exit quote ≥ 2,000,000 raw (2.0 USDC abort floor); live
  attacker balance ≥ 1,000 PLS for gas; confirm env + key required for live.
- **Expected output (dry-run):** preflight prints
  `SwapManager.PAXG_raw=786107203172191`; then `DRY_RUN: preflights OK... VERDICT NO-GO.` and
  `DONE: residual swept to attacker and exited to USDC.` (latest dry-run emitted 2,713,537 raw USDC
  at live head; at pin 2,694,947). Log: `evidence/broadcast_dryrun.log` (no tx broadcast).
- **Abort conditions:** wrong chain; codehash/slot mismatch; PAXG residual 0; quote 0 or USDC exit
  < 2.0; missing/wrong confirm; missing key; live balance < 1,000 PLS; RPC errors.
- **Private-mempool submission:** none exists on PulseChain; use trusted/direct RPC via `RPC_URL`
  and `bash submit.sh`; execute immediately; single-tx atomic sweep.
- **Rollback / exit plan:** if sweep reverts, 1 wei wrap/approve remain harmless (no exposure beyond
  1 wei approval to PiteasRouter and exact WPLS output approval to PulseX, both consumed on success);
  if sweep succeeds but USDC exit fails, attacker holds WPLS (can swap later via PulseX or wrap to
  PLS); no lock; revoke approvals if abandoning (1 wei/exact allowance).

## 10. Verdict and reasoning

- **NO-GO (`no_go`).** The path is live, permissionless and fork-proven, but the entire extractable
  pool is **$2.70631 gross all-token** and **$2.67969 net after all costs** (PAXG-only $2.69428
  gross) at pin — below the **$5** threshold. The dossier's ~$2.79 figure was based on a stale WPLS
  reference price; live on-chain exit is lower and still <$5.
- **Decisive blocker:** active SwapManager holds only 786,107,203,172,191 wei PAXG (all 30 ERC-20
  residuals fork-swept to at most 2,706,982 raw USDC); no time accrual/loop; flashloan cannot create
  value beyond the container's balances.
- **What would change the verdict:** active SwapManager residual grows to ≥ ~$5 (PAXG ≥ ~0.00146
  PAXG at ~$3,425/PAXG, or additional valuable tokens accumulate); WPLS/USDC price rises ~1.85×;
  or an unprivileged way is found to make the active router call the legacy managers holding
  5,935 / 194,033 / 398,689 PLS + tokens (currently onlyOwner `changeSwapManager` blocks this).
- **Residual caveats for parent:** bridge minimum amounts/times are from public docs (fee verified
  on-chain 0.30%/0%); legacy manager balances are Blockscout-sourced ERC-20 lists (not individually
  RPC-read for all 350+ tokens) but unreachable; no live broadcast executed.

## 11. Evidence index

- `evidence/pls_fresh_raw.json` — raw PulseChain RPC at pin 28435113: block header
  (`0x9777a...a2d`, ts 1798593985), code/codehashes, router/SM/legacy storage, balances, token
  symbols/decimals/balances, PulseX pairs and reserves, getAmountsOut quotes, gas price
  `687,292,980,856,916 wei`.
- `evidence/residual_quotes_fresh.json` — all 30 token balances at pin, WPLS quotes, PAXG→WPLS
  548,508,990,426,960,868,724,844 and WPLS→USDC 2,694,947 raw at pin, USDC price.
- `evidence/blockscout_sm_token_balances.json` — Blockscout enumeration of 30 ERC-20 residuals of
  active SwapManager (pin block ~28435128).
- `evidence/sibling_token_balances.json` — Blockscout token counts for router, legacy router and
  four legacy SwapManagers; native balances in `pls_fresh_raw.json`.
- `evidence/bridge_onchain_reads.json` — Ethereum/PulseChain bridge contract code sizes, gas price
  and heads; `evidence/bridge_fee_onchain.json` — on-chain `getFee` reads (0.3% home→foreign, 0%
  foreign→home) for WPLS/USDC/ETH; `evidence/source_omnibridge_fee_manager.sol` — verified fee
  manager source.
- `evidence/fork_test_harness.sol` + `fork_fresh_test.log` — fresh fork tests 3/3 PASS: PAXG sweep
  (`attacker_wpls_gain=548508990426960868724843`, `attacker_usdc_out=2694947`, SM PAXG 0, router
  delta 0), all-token sweep (`total_wpls_gained_all=550959113453507128281828`,
  `total_usdc_out_all=2706982`), negative controls (direct SM call reverts, unknown target reverts).
- `evidence/calculations.json` — exact all-in arithmetic (gross, gas, bridge fee, claim gas, net
  $2.67969, all-token net $2.69168, min capital $0.2464, threshold).
- `evidence/lender_reads.json` — Aave V3 absent on PulseChain (code 0), Balancer Vault code 24,512
  with 93.2785 WPLS; Arbitrum lender reads also recorded.
- `evidence/source_router_active.sol`, `source_router_legacy.sol` — verified PiteasRouter sources
  showing onlyOwner admin functions and delta accounting.
- `evidence/prices_llama.json` — DefiLlama current WPLS/USDC prices.
- `evidence/broadcast_dryrun.log` — `bash run.sh` dry-run output (no broadcast).
- **UNVERIFIED:** (1) official bridge minimum amounts and fill times are from public docs/UI
  (2026-10-19) not on-chain verified — fee percentages were verified live on-chain; (2) old dossier
  pin 28417220 fork was not re-run (public endpoints do not serve that archive state); fresh pin
  28435113 state + historical trace/dossier evidence used; (3) legacy manager full token lists
  (Blockscout) were not individually RPC-read because unreachable; (4) drain gas estimate is a
  600k conservative bound; fork test measured 593,251 gas inclusive of harness; no transaction was
  signed or broadcast.
