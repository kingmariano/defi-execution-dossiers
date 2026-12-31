# EX-368 — Kava Football Club — Kava EVM

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T03:59:48Z (pinned block 24,179,200; latest checked 24,180,215)
**Dossier:** `extractables/conditional/EX-368-kava-football-club-deposit-token-sandwich.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`EventCenter.depositToken(uint256,address)` (selector `0xc310b884`) still performs an unbounded
USDT→LION swap on the Kapaswap/Equilibre pair (`amountOutMin = 0` in the router call; verified live in
the fork trace) at Kava EVM pinned block **24,179,200** (2026-12-30T03:59:48Z, hash
`0x088107bb...`). The mechanism is real and fork-proven: with a **1,000 USDT victim** and a **500 USDT
front-run**, the attacker nets **+67.261779 USDT** gross at fresh live reserves (not the dossier's
84.130880, which used a shallower pool after withdrawing 2,000 USDT + `sync()`). **But the exploit is
strictly conditional on an external victim submitting a public `depositToken` transaction.** With no
victim, the same 500 USDT round trip **loses 27.543674 USDT**; manufacturing a self-victim loses
**115.616479 USDT** on 1,500 USDT initial capital. `EventCenter` emitted 0 logs in the previous 3,700
blocks (~1.7 h), Kava EVM has no private mempool/bundle, and a cross-transaction sandwich cannot use
an atomic flashloan. **Expected net now: $0. Verdict NO-GO: victim-trigger-gated, cannot manufacture
trigger profitably, no private ordering, and conditional net at the 500 USDT package size (~$62 from
an ETH treasury) only exists if a third party publicly calls `depositToken`.**

## 1. Dossier re-derivation against live state

- **Chain / contracts:** Kava EVM chain id 2222. `EventCenter` proxy
  `0xa07dEe8FF35fE2e2961a7e1006EAdA98E24aE82E` (833 B, codehash
  `0x13a09e8662be97d480bce3134e76708d34c6142af963477d0ed0069e67d7e1df`), beacon
  `0xe6cf47212b7ec22799c52e6c0ebe3f022ea3870f` → implementation
  `0x62aC688aa6A6937A2f728E9baC0c6154824E1994` (24,133 B, codehash
  `0x01d815f55a25f0ea4c92bfca429efa7300f4860086bb114b8b294e3adfe7bb67`), owner
  `0xd47d2f1543cda1284f20705a32b1362422cb652`. Selector `0xc310b884` (`depositToken(uint256,address)`)
  is present in the deployed implementation (`evidence/kava_pinned_state.json`).
  Token contracts: USDT `0x919C1c267BC06a7039e03fcc2eF738525769109c` (6 dec); LION
  `0x990e157fC8a492c28F5B50022F000183131b9026` (18 dec, 5% transfer tax verified on fork); pair
  `0xa3c6a2f6d67354f43A0b5eC9E46467822750968C` (`token0=USDT`, `token1=LION`), pair codehash
  `0xc6a03c3c6f5f71b803844b2653f99aaa5c94776bc77d457ec15d6d4c48969cb9`, fee receiver
  `0xd25004207F7b11BF0f4677c9250C059Fb45dAaD4`.
- **Live state at pin 24,179,200 (03:59:48Z):** pair `getReserves()` = **9,638,921,871 raw
  USDT (9,638.921871 USDT)** / **1,156,643,312,389,432,468,144,316 raw LION (1,156,643.312389 LION)**,
  and actual token balances equal reserves. `getAmountOut(500e6, USDT) = 56,822,808,432,389,995,396,450`
  LION; `getAmountOut(1,000e6, USDT) = 108,323,949,448,210,736,015,828` LION. Raw 20-call JSON:
  `evidence/kava_pinned_state.json`. Latest cross-check (`evidence/broadcast_dryrun.log`, block
  ~24,180,000): reserves moved slightly to 9,639.142025 USDT / 1,156,616.895137 LION; codehash
  unchanged.
- **Bug path in deployed code / fresh fork trace:** `EventCenter.depositToken(1000e6, USDT)` executes:
  1. `USDT.transferFrom(victim, EC, 1,000e6)` (no fee observed; 1,000e6 arrives),
  2. `Equilibre router 0xA7544C409d772944017BB95B99484B6E0d7B6388.swapExactTokensForTokens(1,000e6,
     **0**, [(USDT, LION, false)], EC, block.timestamp)` (trace line in `evidence/fork_trace_fee_excerpt.txt`),
  3. pair sends LION out, the pair takes a **0.4% swap fee** (`fee = amountIn*4/1000`) and sends it to
     `0xd250042...` on every swap (observed in trace), and EC credits the received LION to `userInfo`.
  Because `amountOutMin=0`, any public victim gets whatever output the pool produces after a front-run.
- **Fork reproduction at fresh pin (`evidence/fork_sandwich_fresh.log`):** `forge test --fork-url
  https://evm.kava-rpc.com --fork-block-number 24179200 -vv` -> **7/7 PASS**:
  - pin reserves and selector/codehash checks pass;
  - LION transfer tax = **5%** (`9500e18` received from `10000e18` sent to pair);
  - baseline 1,000 USDT victim credits **108,323.949448210736015828 LION**;
  - 500 USDT front-run / 1,000 USDT victim: front LION `56,822.808432...`; victim credited
    `98,394.7641629...` LION; back-run USDT `567,261,779`; attacker starting 500 USDT ends with
    **567.261779 USDT → +67.261779 USDT**;
  - no-victim control: 500 USDT → 472.456326 USDT (**−27.543674 USDT**);
  - self-deposit control (attacker deposits 1,000 USDT themselves, withdraws internal LION and sells
    everything): 1,500 USDT → 1,384.383521 USDT (**−115.616479 USDT**).
- **Still reachable?** Yes: implementation codehash unchanged, `depositToken` executes on fork, no
  pause/guard; the blocker is economic/trigger, not code removed.
- **Difference table (dossier vs live):**

| Item | Dossier claim | Live pin 24,179,200 | Difference |
|---|---|---|---|
| Pin block/time | 24,157,200 / 2026-12-28 17:09:54 UTC | 24,179,200 / 2026-12-30 03:59:48 UTC | +22,000 blocks (~10.8 h) |
| Pair reserves before PoC | ~10,150.76 USDT / 1,098,320.91 LION | **9,638.921871 USDT / 1,156,643.312389 LION** | pool drifted via swaps; both balances = reserves |
| Pair swap fee | not stated | **0.4%** sent to `0xd250042...` per swap (trace) | Newly identified drag on both victim and attacker |
| Baseline victim 1,000 USDT | 119,597.346082 LION | **108,323.949448 LION** | Dossier's PoC withdrew 2,000 USDT from pair + `sync()` reducing USDT reserve to ~8,150, giving more LION per USDT |
| Front-run 500 USDT LION out | 63,241.913027 LION | **56,822.808432 LION** | Same altered-reserve effect |
| Sandwiched victim LION | 106,891.121482 | **98,394.764163** | Live victim loses 9,929.185 LION vs baseline |
| Attacker conditional profit | **+84.130880 USDT** | **+67.261779 USDT** | Dossier overstates fresh live profit by $16.87 |
| No-victim loss | 27.328142 USDT | **27.543674 USDT** | consistent; confirms victim funding |
| LION tax on attacker sell | 5% | **5.000%** verified | matches |
| Self-trigger | not tested in dossier | **−115.616479 USDT** on 1,500 USDT | self-manufacture is a clear loss |
| Flashloan | "no flash loan required because capital must bridge the victim transaction" | confirmed: no Kava EVM lender; pair swap cannot hold LION across txs | agrees with conclusion; exact provider proof added |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Kava:** Stargate Finance V2 native USDT pool route (LayerZero V2 OFT/Pool): Ethereum USDT
  pool `0x933597a323Eb81cAe705C5bC29985172fd5A3973` (23,741 B code, **2,540,581.802160 USDT** live)
  → Kava USDT pool `0x41A5b0470D96656Fb3e8f68A218b39AdBca3420b` (23,741 B code, `token() = USDT`,
  **147,077.042002 USDT** live; endpoint IDs 30101 / 30177). Fee = Stargate pool fee + LayerZero
  messaging fee; **exact live quote is UNVERIFIED** (no public quote API captured); budget ~$0.50–$2
  for $100–$500 size. Time 1–5 min. Minimum amount UNVERIFIED; test with a small transfer first.
  Fallbacks: **Axelar** axlUSDT on Kava `0x7f5373AE26c3E8FfC4c77b7255DF7eC1A9aF52a6` then swap;
  **Squidrouter** Kava router `0xEa749Fd6bA492dbc14c24FE8A3d08769229b896c`; CEX withdrawal to Kava
  EVM. **Celer cBridge is not usable:** live API returned `{"code":500,"msg":"chain forbidden"}` for
  chain 2222 on 2026-12-30.
- **Gas token KAVA acquisition:** bridge USDT via Stargate, then swap a small amount (~0.2–0.5 USDT)
  to WKAVA on Equilibre USDT/WKAVA pair `0xbe87f2e81aa16238445651fabf62ae097498c200` (pin reserves:
  154.358014 USDT / 5,755.460409 WKAVA; router `0xA7544C409d772944017BB95B99484B6E0d7B6388`) and call
  `WKAVA.withdraw(uint256)` (`0xc86c7C0eFbd6A49B35E8714C5f59D99De09A225b`, selectors `0x2e1a7d4d` /
  `0xd0e30db0`) to get native KAVA; or use Squidrouter cross-chain swap. Kava gas price at pin = 1 gwei;
  a ~1–2M gas front/back+deploy costs ~0.001–0.002 KAVA ≈ **$0.00003–$0.00005** (KAVA $0.02698).
- **Kava → ETH (profit repatriation):** after back-run the profit is already native Kava USDT; bridge
  USDT back via Kava Stargate pool `0x41a5b047...` → Ethereum pool `0x933597a3...` (same fee/time
  estimate, 1–5 min); fallbacks Axelar/Squidrouter/CEX. Any leftover KAVA gas is negligible. If
  bridged from ETH treasury, fixed round-trip cost ~$5 assumed in economics (UNVERIFIED exact);
  conditional 500 USDT front / 1,000 USDT victim net ≈ **$67.26 gross − $5 ≈ $62.26** if from ETH, or
  ~$67.26 if already funded on Kava.
- **Net repatriated value:** **$0 now** (no victim). Conditional only: see §6.

## 3. Private mempool / front-running

- **Kava EVM has no private mempool, bundle relay, or Flashbots-style endpoint.** It is a Cosmos
  SDK/CometBFT chain with ~1.7–2 s blocks; public RPC submissions gossip to validator mempools. There
  is no documented Kava private transaction endpoint analogous to Flashbots Protect/MEV Blocker.
- **Mitigation:** use your own/dedicated low-latency Kava RPC or direct validator submission, pre-sign
  both legs, monitor pending txs via your own node, and do not broadcast a front leg without an
  observed victim tx in the next block. There is no way to make the front+victim+back ordering atomic
  or private against validators/copycats.
- **Copycat analysis:** a searcher seeing the 500 USDT front leg can (a) copy the front-run ahead of
  you, worsening the victim's price and taking part of the spread, or (b) back-run your front leg
  before the victim, leaving you with LION and a loss. Standalone front-run without a victim loses
  27.54 USDT per 500 USDT (plus LION exposure if the back tx fails). The only reason a victim is
  exploitable is the public `depositToken` tx with `amountOutMin=0`; a victim using a private path or
  a frontend with minOut eliminates the opportunity.

## 4. Flashloan feasibility

- **1) Atomic flashloan of required asset (USDT 500):** **impossible / not available on Kava EVM.**
  At pinned block 24,179,200, canonical lender addresses have **zero code**:
  Aave V3 Pool `0x87870Bca...` = 0 bytes, Aave PoolAddressesProvider `0x2f39d2...` = 0, Balancer V2
  Vault `0xBA122222...` = 0, Uniswap V3 factory `0x1F98431c...` = 0, Uniswap V2 factory = 0, Morpho Blue
  `0xBBBB...` = 0, Euler = 0 (`evidence/flashloan_providers.json`). Kava lending markets are Cosmos SDK
  modules, not EVM flashloan callers. The Kapaswap pair has a `swap(...,bytes)` callback selector but
  a flash swap must repay in the same transaction; it cannot hold LION across the victim's separate
  tx, so it cannot implement a cross-tx sandwich. Even if a USDT flashloan existed, repayment would
  require selling LION in the same tx, undoing the price move before the victim buys.
- **2) Acquisition-only flashloan:** not feasible for the same reason: borrow USDT → buy LION → must
  repay USDT in same tx; cannot retain LION inventory into the victim tx. With no lender on Kava,
  impossible.
- **3) LP / receipt / PT token flashloan:** there is a tokenized pair LP, but no lender/market on
  Kava to flash-borrow it; borrowing LP tokens would not give the USDT/LION inventory needed to move
  the pair price across transactions. Not applicable.
- **4) Flashloan + collateralized loop:** no EVM money market on Kava at pin to post collateral or
  borrow USDT/LION; no loop can span the external victim transaction; a loop cannot manufacture the
  victim. Not applicable.
- **5) Cross-chain / non-atomic substitute:** the only workable funding is **own USDT capital bridged
  to Kava via Stargate** (or acquired on Kava) and held across the victim tx:
  `USDT capital = front size (default 500 USDT) + ~$5 fixed bridge/gas reserve`; no flashloan.
- **6) Final determination: impossible for atomic flashloan (cross-transaction victim sandwich;
  zero Kava EVM lender code at pin), non-atomic own-capital required.** `flashloan_feasible=false`,
  `flashloan_provider` record, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum capital:**
  - Package default (500 USDT front + ~$5 bridge/gas reserve from ETH treasury): **~$505**; exceeds
    the $500 wallet budget by **~$5** at the default size. If already funded on Kava with USDT/POL:
    **500 USDT + ~$0.001 gas** = ~$500.
  - Smaller sizes: front 495 USDT + $5 fixed = **$500 exactly**, conditional gross at live pin
    **$66.647568** (net ~$61.65 after $5 fixed). Minimum front for **>$5 gross** is **35 USDT**;
    minimum front for **>$5 net** after $5 fixed is ~**70 USDT** (gross $10.16 → net ~$5.16;
    all-in ~$75). So the $500 budget is not the sole reachable size; the binding constraint is the
    external victim.
- **Budget comparison:** fits ≤$500 at front ≤ ~$495; default 500 front is ~$5 over only because of
  fixed bridge/gas reserve. Capital is far below the conditional opportunity size; victim dependence
  makes expected net now $0.
- **Loopability:** **not loopable (0 loops).** Each profitable event requires a new third-party
  victim `depositToken` call; there is no time-accruing stream, epoch, premium, or compounding. A
  single victim event consumes the price impact and the attacker must re-arm with fresh inventory
  around the next victim. Competition/copycats and victim behavior control frequency; no decay curve
  applies. Stop condition: no observed public victim or projected profit < costs (e.g., victim ≤
  ~250 USDT at 500 front is negative). `loopable=false`, `loops=0`, `maturity_days=0`.

## 6. Maximum profit and siblings

- **Live conditional profit (victim 1,000 USDT, fresh pin):**
  - front **500 USDT** → back USDT 567.261779 → **profit 67.261779 USDT** (gross; 16.8% return on
    front capital in two txs). From ETH treasury net ≈ **$62.26** after ~$5 fixed; prefunded net ≈
    **$67.26**.
  - Front sizing sweep from `evidence/calculations.json`: 100 → $14.45; 250 → $35.16; 450 → $61.07;
    490 → $66.03; 495 → $66.65; 500 → $67.26; 1,000 → $123.54; 5,000 → $356.56; 10,000 → $436.66.
  - **Unconstrained conditional maximum** for victim 1,000: front ~**14,775 USDT** → **$450.30**
    profit (capital $14,775 >> $500; capital-gated). Because the pool is only ~9.6k USDT deep, larger
    fronts eventually reduce profit; maximum at live pool ~$450 for a 1,000 USDT victim, larger if
    victim larger.
  - Victim-size sensitivity at 500 front: victim 100 USDT → **−18.43 USDT**; 250 → **−4.62**;
    500 → +18.83; 1,000 → +67.26; 2,000 → +170.25; 5,000 → +527.17. Small victims do not even cover
    the front/back round-trip tax+fee.
  - Every additional front leg adds price impact; pair charges 0.4% fee exported to
    `0xd250042...`, LION charges 5% on attacker's LION transfer to pair. Profit is funded entirely by
    victim's worse execution.
- **What caps total:** victim `depositToken` size, pair depth (~9.6k USDT), 0.4% pair fee, 5% LION
  tax, and the requirement to be adjacent in ordering without private mempool. Dossier's 84.13088 is
  **not** reproducible on the fresh pool: it came from the PoC's artificial withdrawal of 2,000 USDT
  from the pair + `sync()` making reserves shallower.

### Sibling / duplicate table

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status / evidence |
|---|---|---|---|---|---|
| EventCenter `depositToken` (primary) | Kava 2222 | `0xa07dEe8F...` (impl `0x62aC...`) | pair 9,638.92 USDT / 1,156,643 LION | **$0 now**; conditional +$67.26 gross at 500/1,000 | live; 7/7 fork tests; `kava_pinned_state.json` |
| Match factory / 14,248 Match proxies | Kava 2222 | factory `0xa4100067...`, impl `0xC33Bd5d6...` | match contract dust/liability; supporting fuzz suite no drain | $0 verified | same deployer `0xd47d...`; not re-fuzzed in this package; `siblings_duplicates.json` |
| LION token / pair fee receiver | Kava 2222 | LION `0x990e...`; fee `0xd250...` | LION 5% tax; pair fee 0.4% | n/a (frictions) | trace; no token bug claimed |
| Other EventCenter/factory siblings cross-chain | n/a | none found | n/a | 0 | `siblings_duplicates.json` |
| Other EX dossiers / reports | all 416 INDEX | — | — | no duplicate | only EX-368 matches Kava Football/EventCenter; no existing EX report overlap |

## 7. Timing, locks and maturity

- **Gate:** a third-party user must submit a public `EventCenter.depositToken(amount, USDT)` tx with
  a large-enough amount (victim ≥ ~300 USDT for 500 front at live reserves; 1,000 USDT gives
  $67.26). No oracle print, epoch, keeper role, or admin action is involved. The attacker cannot
  manufacture the trigger profitably (self-deposit loses 115.62 USDT), and any user could also call
  `depositToken` with a different token or via `depositTokenAndBet` which exposes `minAmountOut`.
- **When?** Unknown/unscheduled. `EventCenter` emitted **0 logs in Kava blocks 24,175,500..24,179,200**
  (3,700 blocks ≈ 1.7 h at ~1.7–2 s blocks). Public RPC cannot prove no pending victim exists;
  monitoring pending txs on a dedicated node is required. There is no permissionless way to make a
  victim appear.
- **Locks >24 h:** none in the exploit path; `maturity_days=0`, `maturity_date=""`. No vesting,
  epoch, or reward lock. Funds are liquid USDT/LION.
- **Dated calendar (conditional):** T0 monitor public mempool for `depositToken(amount, USDT)` from
  a victim; T0+Δ observe pending victim and submit own 500 USDT front tx (same/adjacent block);
  T_victim victim tx lands; T_victim+1 back-run tx sells all LION to USDT; T+minutes bridge USDT
  Kava→Ethereum via Stargate. If no victim arrives: do not broadcast front; if front lands alone,
  immediately back-run (realise ~−$27.54 per 500 USDT).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: EventCenter impl/beacon upgrade or pause/guard change | L | H | Codehash checks (proxy + impl) at pin; abort if codehash changes | Low, admin-controlled |
| Smart contract: depositToken path changes/reverts or tax/fee settings change | M | M | Fork trace/preflight pair reserves; EC/LION codehash; abort if reserves/profit below threshold | Low |
| Market: LION price/pool depth moves or victim amount too small | H | H | Live reserves check; victim-size sensitivity (victim ≤250 at 500 front negative); require victim ≥~300; abort if <$5 net | Decisive conditional risk |
| Execution/MEV: Kava no private mempool; copycat races front/back ordering | H | H | Dedicated validator/RPC, pre-sign, low latency, abort without observed victim | Cannot eliminate; front-run loss ~$27.54/500 if no victim |
| Execution: bridge/Ethereum L1 gas failure or delay | M | M | Stargate pools verified with liquidity; fallbacks Axelar/Squidrouter/CEX; small transfer test first | Fee quote UNVERIFIED; ~$5 reserved |
| Counterparty/admin: EventCenter owner `0xd47d...` can upgrade/pause or frontends add minOut | M | H | Monitor codehash and frontend; no role needed now; exit if change | Admin can close path |
| Token behavior: LION 5% transfer tax and pair 0.4% fee exported per swap | H | M | Modeled in exact fork trace and calculations; profit formula includes both; self-deposit control negative | Known drag; reduces spread |
| Regulatory/legal: sandwich/MEV classification, sanctions, KYC | L | M | Permissionless on-chain pair, no KYC; small notional; legal review if needed | Low but non-zero |
| Worst-case loss: no victim front leg holds ~$500 LION inventory exposed; immediate unwind loss ~$27.54 + gas; if back tx fails/stuck, LION can be sold manually at market (5% tax) or held; self-trigger loses $115.62 on $1,500 | M | H | Never broadcast front without observed victim; atomic two-leg pre-sign; immediate back-run with minOut; abort checks | Bounded by front capital + LION price/back failure |

## 9. Execution package

- **Files:** `broadcast/src/KavaSandwich.sol` (operator-gated front/back helper), `broadcast/script/Sandwich.s.sol`
  (guarded Forge script with dry-run default), `broadcast/test/KavaFreshFork.t.sol` (7 fork tests at
  block 24,179,200 incl. baseline, 500/1,000 sandwich, no-victim, self-deposit and tax/pair controls),
  `broadcast/unsigned_tx.json` (unsigned deploy/approve/front/back templates), `broadcast/submit.sh`,
  `broadcast/run.sh`, `broadcast/README.md`, `broadcast/foundry.toml`, `broadcast/remappings.txt`,
  vendored `broadcast/lib/forge-std/`.
- **Env vars (names only):** `PRIVATE_KEY`, `KAVA_RPC_URL`/`RPC_URL`, `STEP_CODE`, `HELPER_ADDRESS`,
  `USDT_IN`, `MIN_USDT_OUT`, `CONFIRM_BROADCAST`, `ACKNOWLEDGE_VICTIM_DEPENDENCY`, `VICTIM_TX_HASH`.
- **Exact commands:** dry-run `cd .../EX-368-kava-football-club-deposit-token-sandwich/broadcast;
  set -a; . ../../../../.env; set +a; export RPC_URL=<Kava RPC>; export PRIVATE_KEY=<from env>;
  ./run.sh --dry-run`. Broadcast only after observing a public victim tx and with explicit
  `CONFIRM_BROADCAST=YES ACKNOWLEDGE_VICTIM_DEPENDENCY=YES VICTIM_TX_HASH=0x... ./submit.sh --broadcast`
  per step (`deploy` → `front` → wait victim → `back`). `submit.sh` and the script double-check chain
  id 2222, EventCenter impl codehash, and the confirmation envs.
- **Preflight / expected output / abort conditions:** `broadcast/README.md`; dry-run output in
  `evidence/broadcast_dryrun.log` (7/7 PASS; script logs `chain_id: 2222`,
  `pair_reserve_usdt_raw6: 9638921871`, `DRY-RUN: no signature/broadcast`). Abort on wrong chain,
  codehash mismatch, missing victim/confirmation envs, or if projected profit < costs. Do not send
  front leg without observed victim.
- **Simulation evidence:** `evidence/fork_sandwich_fresh.log`, `evidence/fork_trace_fee_excerpt.txt`,
  `evidence/broadcast_dryrun.log`, `evidence/calculations.json`.
- **Private-mempool route:** none exists on Kava EVM (`README` explains; use direct validator/low-latency
  RPC and pre-signed back-run; never public mempool without an observed victim).
- **Rollback / exit plan:** if front lands without victim, immediately call `backRun(minOut)` (loss
  ~27.54 USDT per 500 USDT at pin). If back reverts, retry from operator; helper holds LION, no
  external admin; can sell LION manually on pair (5% tax). If front reverts, only gas lost
  (~0.2–0.5M gas at 1 gwei ≈ $0.00001). If a victim never appears, skip; do not self-deposit
  (proven loss $115.62).

## 10. Verdict and reasoning

- **NO-GO (category `no_go`, confidence HIGH).** The bug is live at fresh block 24,179,200 and the
  conditional sandwich is fork-proven, but **expected profit now is $0** because there is no victim
  trigger. The required victim is an external public `EventCenter.depositToken` caller; the attacker
  cannot manufacture one profitably (self-deposit control loses **$115.62**; no-victim control loses
  **$27.54** per 500 USDT), and Kava has no private mempool/bundle to safely front-run. The dossier's
  conditional $84.13 is overstated for live reserves: fresh live 500/1,000 profit is **$67.261779**
  gross (~$62.26 net from ETH treasury), because the dossier PoC withdrew 2,000 USDT from the pair
  and synced before attacking. Also, the pair's 0.4% fee export and LION 5% tax were verified.
- **What would flip the verdict:** an observed public victim `depositToken` tx with amount large
  enough (≥~300 USDT at 500 front; 1,000 USDT yields +$67.26 gross) and ability to land adjacent
  front/back txs; then it becomes a one-off conditional execution (not a GO at current state). If
  victim volume were repeatedly observable and sized, it still would remain victim/ordering-gated,
  not a permissionless GO. If a frontend exposes an unprotected batch of victims or victim uses
  public mempool with large size, monitor and execute privately; otherwise no action.
- **Residual caveats:** Stargate fee quote/minimum UNVERIFIED (assumed ~$5 round-trip fixed; fee
  small relative to $67 conditional but relevant at small sizes); EventCenter verified source not
  available via public API (behavior re-proven on fork with codehash/selectors); supporting full
  fuzz suite not re-run.

## 11. Evidence index

- `evidence/kava_pinned_state.json` — 30 raw JSON-RPC calls at block 24,179,200 (header/hash/time,
  pair reserves/tokens/balances/getAmountOut, token metadata, EC proxy/impl/beacon codehash, selector
  presence, Stargate/Equilibre pools, recent EC logs 0).
- `evidence/fork_sandwich_fresh.log` — 7/7 fork tests at pin (baseline, sandwich, no-victim,
  self-deposit, tax, transfer controls).
- `evidence/fork_trace_fee_excerpt.txt` — trace excerpt showing router `amountOutMin=0` flow, 0.4%
  fee transfer to `0xd250042...`, LION 5% tax transfer.
- `evidence/usdt_transfer_behavior.log` — direct USDT transfer control (no USDT fee).
- `evidence/broadcast_dryrun.log` — guarded dry-run tests + script preflight (no broadcast).
- `evidence/calculations.json` — exact reserve/fee/tax model, sweep table, victim sensitivity,
  budget/min-capital arithmetic.
- `evidence/flashloan_providers.json` — Kava code sizes at canonical lenders (all zero) and note.
- `evidence/bridge_routes.json` — Stargate ETH↔Kava pool addresses/liquidity, gas-token route,
  fallbacks (Celer chain forbidden).
- `evidence/defillama_prices.json` — raw KAVA/USDT prices used.
- `evidence/siblings_duplicates.json` — 416-row INDEX duplicate check + siblings.
- `evidence/UNVERIFIED.md` — exact unverified items/blockers (EC source API, victim frequency,
  Stargate quote, Kava private ordering, full fuzz suite).
