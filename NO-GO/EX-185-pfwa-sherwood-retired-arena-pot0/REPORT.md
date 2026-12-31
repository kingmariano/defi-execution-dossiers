# EX-185 — PFWA Sherwood retired `SherwoodArena` pot(0) capture — Robinhood Chain (4663)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T19:53:31Z (pin block 145882698); live recheck 2026-12-24T20:44:45Z (block 145909124)
**Dossier:** `extractables/conditional/EX-185-pfwa-sherwood-retired-arena-pot0.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR
- The bug is real and live: retired `SherwoodArena` `0x097AcFfB2B247d9492983b3eb1F4a57820D1BAD1` still holds
  `4,244,046,945,969,413` wei in `pot(0)` (`0.004244046945969413 ETH`), `playerCount(0)=0`,
  `pendingFlips(0)=0`, `result(0).settled=false`. Empty-round `settle(0,100)` rolls 83% into the current
  round (`3,522,558,965,154,613` wei) and a sole `play(0.001 ETH)` + post-round `settle` + `claim` pays
  `1,690,828,303,274,214` wei prize.
- **Expected net now: $2.97** (optimal 3 rolling rounds; 0.0019256 ETH after gas, PFWA sell-back, Across
  ETH funding/repatriation and L1 gas at ETH $1541.10). **Max: $2.97.** **Min capital: $1.70** (~0.001105 ETH).
- **NO-GO because profit is below the binding $5 threshold.** Even the infinite-loop gross prize ceiling
  is only `0.002601274312729560 ETH` = **$4.01** (<$5 by ~$0.99); no loop count or pool-exit assumption can
  reach $5 at current ETH price. The live single-round path nets ~$2.2 after bridge; 3 loops is optimal.

## 1. Dossier re-derivation against live state
- **Chain / pin:** Robinhood Chain chainId **4663**, pinned block **145882698**, hash
  `0xe96b811ecc1541ddb1849fec9819a70f09d124c1374864bafb8287d7c247d23a`, timestamp `1798142011`
  (2026-12-24T19:53:31Z), baseFee `20,024,000` wei. Latest recheck block `145909124` still has
  `pot(0)=4,244,046,945,969,413` and `arena ETH=4,244,046,945,969,413`.
- **Deployed code:** `eth_getCode` size **21,788 B**, keccak256
  `0x17d4fe7feccc8418460316267d8dccb6646460e4f4d7af2cbd847854a41d586a`, exact match to Sourcify
  `runtimeMatch=match` (verified 2026-11-01, solc 0.8.26 via_ir). **The dossier's code hash
  `0x84863dafeb857cf61bafc8cec6bbad680dd6e17f6a46b3e29d6c0092fc81cdc0` is wrong**; the deployed
  runtime hash is `0x17d4fe7f...` (same 21,788 B and exact Sourcify bytecode). No proxy/upgrade.
  Deployed source has `BURN_BPS=1700`, no `withdraw` function, `_buy(..., msg.sender)` sends PFWA
  directly to the player, and `settle`/`play`/`claim` are permissionless.
- **Bug path confirmed in live fork at 145882698:** `settle(0,100)` → `buyback=721,487,980,814,800`,
  rollover `3,522,558,965,154,613` credited to `pot[currentRound()]` (currentRound **1252** at pin);
  `play{value:0.001 ether}(0,0,0)` buys `27,569,360,692,692,031,807,953` raw PFWA (27,569.36 PFWA) and
  makes caller sole player; after `roundEnd(1252)+SETTLE_DELAY` (end `1,798,142,400`, delay 900s),
  `settle(1252,100)` yields top1 `1,409,023,586,061,845` + king `281,804,717,212,369` =
  `1,690,828,303,274,214` wei; `claim(1252)` passes while caller holds PFWA; selling all PFWA through
  HookrRouter returns `878,028,390,552,369` wei. Next-round rollover `1,232,895,637,804,115` wei.
- **Reconciliation differences (dossier vs live):**

| Item | Dossier | Live at fresh pin 145882698 | Difference |
|---|---|---|---|
| Runtime code hash | `0x84863daf...` | `0x17d4fe7f...` (Sourcify exact, 21,788 B) | dossier hash wrong; bytecode unchanged/verified |
| Pin / round | block 145282557, currentRound 1234 | block 145882698, currentRound 1252 (latest 1253) | +600,141 blocks; round advanced |
| pot(0) / ETH balance | 4,244,046,945,969,413 wei | 4,244,046,945,969,413 wei | unchanged (still live at block 145909124) |
| playerCount(0) / pendingFlips(0) / result(0).settled | 0 / 0 / false | 0 / 0 / false | unchanged |
| Round-1 prize | 1,690,828,303,274,214 wei | 1,690,828,303,274,214 wei | exact match |
| PFWA bought by 0.001 ETH | 27,550.7541 PFWA | 27,569.3607 PFWA | +18.61 PFWA (pool price/tax state moved) |
| PFWA exit value | not counted in dossier ETH net | 0.000878028390552369 ETH via HookrRouter | new live sell proof; 12.2% round-trip cost |
| Net | dossier +0.000690828 ETH gross over stake / +$0.998 after gas | full loop +0.001568857 ETH before gas; 3-loop net **$2.97** after all costs | dossier treated stake as fully spent and did not analyze loops/exit/bridges |

## 2. Cross-chain funding and repatriation (ETH treasury)
- **ETH → Robinhood Chain (primary, fast):** Across SpokePool Ethereum
  `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Robinhood SpokePool
  `0xD29C85F15DF544bA632C9E25829fd29d767d7978`, native ETH, live quote 0.00108 ETH:
  fee `4,684,083,514,803` wei (0.000004684 ETH), output `1,075,315,916,485,197` wei (0.001075316 ETH),
  fill ~2s, min deposit `324,363,598,619,508` wei (0.0003244 ETH), max 128,487.7 ETH. For 0.0011 ETH:
  fee `4,685,482,243,136`, output `1,095,314,517,756,864`. Primary works for our size ($1.70 capital).
- **ETH → Robinhood (fallback):** canonical Arbitrum Orbit Delayed Inbox on Ethereum
  `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D`, `depositEth()` selector `0x439370b1`, ~10 min, L1 gas
  only (~150k gas at 0.1635 gwei ≈ 0.0000245 ETH); min effectively L1 gas; failure mode sequencer/L1
  inclusion delay; manual redemption within 7 days if L2 leg fails. Gas token on Robinhood Chain is
  native ETH, so **no gas-token acquisition swap is needed** — bridge ETH itself.
- **Robinhood Chain → ETH (primary):** Across Robinhood SpokePool
  `0xD29C85F15DF544bA632C9E25829fd29d767d7978` → Ethereum SpokePool
  `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`, native ETH, live quote 0.0030721088 ETH: fee
  `21,950,750,028,304` wei (0.000021951 ETH, 0.714%), output `3,050,158,067,156,947` wei, fill ~6s,
  min `324,363,598,619,508` wei. (0.003 ETH quote: fee 0.000025484 ETH, output 0.002974516 ETH.)
- **Robinhood → ETH (fallback):** canonical 7-day challenge withdrawal via Robinhood Outbox
  `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9` + L1 claim gas; Relay/LiFi/0x alternatives; CEX only
  after selling PFWA/ETH on-chain. Failure modes: Across relayer liquidity/quote change, sequencer
  downtime; split/small size.
- **Net repatriated value:** start on Ethereum with `0.00108 ETH` bridge input + ~150k L1 gas
  (`0.00002452 ETH` at 0.1635 gwei) = **0.00110452 ETH ($1.70)**. After 3 loops, target-chain ETH =
  `0.00305211 ETH`; bridge back output `0.003050158 ETH`; subtract L1 gas and initial input →
  **net `0.001925636 ETH` = $2.97** at $1541.10/ETH. Fixed L1 gas is ~$0.038; bridge fees total
  ~$0.040; both included.

## 3. Private mempool / front-running
- Robinhood Chain (Arbitrum Nitro Orbit L2) has a centralized sequencer and **no public pending-tx
  mempool and no verified Flashbots Protect / MEV-Blocker / bloXroute private endpoint on chain 4663**.
  Submit through the official sequencer RPC `https://rpc.mainnet.chain.robinhood.com/` or a trusted
  private RPC/own node; FIFO sequencing.
- **Copycat/front-run analysis:** `settle(0,100)` is one-shot and permissionless; once it lands, the
  rollover sits in the current round pot. Any actor can then `play` before the round ends and compete
  for top1/king (0.1 ETH = 100 points buys more points than our 1 point). A copycat that plays first
  can take 48% of the pot; if it plays second with ≥1 point, it becomes top1/king and we fall to
  top2 (20% of pot) or worse. Mitigation: execute `settle(0)+play` together in the last seconds of a
  round (atomic/adjacent bundle if available) so no player can join that round; submit privately, not
  via a shared public RPC. For subsequent loops, delay `settle(previous)` until the end of the next
  round and play atomically in that same transaction/block. Even if copied, our loss is bounded by the
  0.001 ETH stake + gas (~$1.70 max).

## 4. Flashloan feasibility
- **1. Atomic flashloan of required asset:** Required asset is native ETH **0.001 ETH stake + gas**
  on Robinhood Chain (~0.001052 ETH ≈ $1.62). **No verified Aave V3 / Balancer V2 / Morpho / Euler
  deployment on Robinhood Chain (4663)** was found in public docs/address book — label
  `UNVERIFIED` for any exotic lender; do not invent one. More decisively, the path is **non-atomic**:
  `play` can only be settled after `roundEnd(round) + SETTLE_DELAY` (900s) and claim needs the round
  to end; a flashloan cannot span a round boundary/hours. A flashloan is therefore **unnecessary**
  (capital is dust, $1.70 under the $500 budget) and cannot be atomic. Even a zero-fee flashloan
  cannot raise the infinite-loop gross prize ceiling above **$4.01**.
- **2. Acquisition-only flashloan:** No token acquisition is required beyond the 0.001 ETH native
  stake; PFWA is bought inside `play` with that ETH and sold for 0.000878 ETH after claim. Borrowing
  0.001 ETH to fund the stake cannot be repaid atomically because the exit is >15 min/1h away; on
  target chain a non-atomic 0.00108 ETH Across bridge takes ~2s and costs 0.000004684 ETH.
- **3. LP/receipt/PT token flashloan:** Not applicable. SherwoodArena has no LP/receipt/PT token;
  the only token is PFWA (the game token) and the stake is native ETH. No PFWA lending market exists
  on chain 4663.
- **4. Flashloan + collateralized loop:** No lending/borrowing market or collateral venue exists for
  this arena's accounting claims; no loop leverage available.
- **5. Cross-chain / non-atomic substitute:** Best funding is the live Across ETH route above
  (0.00108 ETH input, ~2s, output 0.001075316 ETH) or canonical Delayed Inbox ~10 min; exploit then
  spans round end + 900s settle delay per loop (~1h per additional loop). This is captured in
  `bridge_route_eth_to_chain` / `bridge_route_chain_to_eth`.
- **Final determination:** **unnecessary** for the live path (dust capital $1.70, non-atomic round
  gate, no verified lender on 4663); no flashloan can turn the $4.01 gross ceiling into >=$5.
  `verdict.json`: `flashloan_feasible=false`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability
- **All-in minimum capital:** On target chain: 0.001 ETH first play + measured gas through first loop
  (settle(0) 159,515 gas + loop1 2,322,552 gas = 2,482,067 gas; at base fee 20,024,000 + 1,000,000
  priority = 21,024,000 wei → 0.000052183 ETH) = **0.001052183 ETH ($1.62)**. Add Across inflow fee
  (0.000004684 ETH) and L1 deposit gas (~0.00002452 ETH) → **0.00108 ETH bridge input + L1 gas =
  0.00110452 ETH = $1.70**. Comfortably fits the $500 budget; proceeds from loop 1 fund later loops.
  (Dossier did not state minimum capital; its PoC used 0.01 ETH test capital.)
- **Loopability:** true, but capped at **3 loops** by economics and decay. Each `settle` sends 17% to
  burn and 35% of the single-player pot rolls to the next round (48% paid as prize). Per-round net
  before gas: loop 1 `+0.001568857 ETH`, loop 2 `+0.000469818 ETH`, loop 3 `+0.000085155 ETH`, loop 4
  `-0.000049477 ETH` (PFWA round-trip loss `0.000121972 ETH` exceeds prize `0.000072494 ETH`).
  Cumulative 3 loops before gas `0.002123830 ETH`; measured total gas 6,993,700 → 0.000147036 ETH →
  `0.001976794 ETH` on-chain; after bridge in/out + L1 gas = **$2.97**. Stop rule: stop when next
  prize < PFWA round-trip loss + gas (round 1254 / loop 3 last profitable). Binding constraint:
  finite pot0 and 35% rollover decay, not capital.

## 6. Maximum profit and siblings
- **Optimized size:** single pot0; cannot scale beyond `4,244,046,945,969,413` wei. Best strategy =
  3 loops; max net **$2.97** (0.001925636 ETH). Gross infinite-loop prize ceiling =
  `0.002601274312729560 ETH` = **$4.01**; even ignoring all stake losses/gas/bridges it is <$5, so no
  larger size or loop count can make this a GO.
- **Live-liquidity cap / exit:** HookrRouter ETH/$PFWA pool swap on fork sold all 27,569 PFWA for
  `0.000878028 ETH` (actual output; no market/orderbook alternative verified better). PFWA price
  impact/tax costs ~0.000122 ETH per 0.001 ETH play. Bridge caps and gas do not bind; pot size does.
- **Sibling table (live at latest block in `evidence/siblings_live.json`):**

| Target | Chain | Address | TVL / live balance | Estimated extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| Retired SherwoodArena (EX-185 target) | Robinhood 4663 | `0x097AcFfB2B247d9492983b3eb1F4a57820D1BAD1` | 0.004244 ETH pot(0), 0 PFWA | **$2.97** net after 3 loops/bridge | live, pin+latest | raw_rpc_robinhood_pin145882698.json; fork logs |
| Current SherwoodArena | Robinhood 4663 | `0x817063839b465823180BedC11601681A42E7d92f` | 0.001675 ETH; current round61 pot 0.000488 ETH, 0 players, unsettled; no expired unclaimed prizes | ~$0.10 (single capture 0.000234 ETH prize minus PFWA loss/gas) | live sibling, separate; not fork-tested | siblings_live.json |
| SherwoodV21 WIF hook | Robinhood 4663 | `0x45aC5C394f4fD8194fC4868c63A75d606a8A20CC` | 0.005245 ETH; round25 unsettled pot 0.000797 ETH (0 players); expired unclaimed prizes sweepable via `sweepUnclaimed(19,20,21,23,24)` = 0.004359 ETH | est ~$3.4 single-round net (pot ~0.00502 ETH → 0.00241 ETH prize; 13.5h wait); multi-loop crosses 20h rounds and likely <$5 after stake/gas/WIF exit | live separate opportunity; sweep static call succeeds; WIF exit not fork-tested | siblings_live.json; eth_call sweepUnclaimed(19) success |
| S1 hook | Robinhood 4663 | `0x0C9DDD9E45817252D56f70ec015A4E828212a0cc` | 0.0005227 ETH | <$1 (no verified empty-pot path) | legacy hook, negligible | siblings_live.json |
| S2 hook | Robinhood 4663 | `0xc33c907127b94303F578d6Be551C36F45939e0cC` | 0.0001512 ETH; round87 pot 1.13e12 wei | <$1 | live hook, negligible | siblings_live.json |
| Retired/current vaults, Pons, HoodRand | Robinhood 4663 | `0x77BC...`, `0xE0bF...`, `0x9C5d...`, `0xbE51...` | 0 / 0 / 0 / 0.00006 ETH | $0 (vaults/adapter 0; HoodRand 0.00006 dust) | no path | siblings_live.json |
- **Duplicate/overlap check:** searched all `extractables/` and prior `EX-01…EX-83` reports for
  `0x097AcFfB...`, `0x45aC5C...`, `SherwoodArena`, `PFWA Sherwood`; only EX-185 and the separate
  EX-43 `SherwoodVault` fee-undercharge report (different contract `0xf540...0736`; no overlap). No
  prior report covers the retired Arena pot(0) path. Sibling V21/current Arena are not separate EX
  dossiers and are flagged here for parent.

## 7. Timing, locks and maturity
- **Gate:** none privileged; only time gate is `roundEnd(round) + SETTLE_DELAY` (900s) and the current
  round boundary. At pin round 1252 ended `1,798,142,400` (20:00:00Z) → first settle/claim window
  opened 20:15:01Z; round 1253 ends 21:00:00Z, round 1254 22:00:00Z. No oracle/keeper/victim.
- **Best execution window:** call `settle(0)+play` in the last block(s) of the current round to
  minimise the copycat window; then `settle+claim+sell` immediately after `roundEnd+900s`; roll next
  loop at subsequent round ends. Rolling 3-loop calendar from pin: T0 settle0+play → 20:15:01Z claim
  loop1 (sell PFWA) → 21:15:01Z claim loop2 → 22:15:01Z claim loop3 → Across back to Ethereum ~6s.
  At recheck 20:44Z the same rolling schedule is ~3.5h total; all waits <24h (maturity_days 0.10).
- **Locks >24h:** none for target. No way to shorten settle delay (900s is constant, `SETTLE_DELAY`
  has no setter); loop decay cannot be bypassed. Maturity date for the 3-loop optimal exit from pin:
  `2026-12-24T22:15:01Z` (rolling; +1h per extra loop).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract (revert/state change/code upgrade) | L | M | Exact Sourcify bytecode hash checked in script; permissionless functions immutable; preflight result(0)/pot/playerCount | If another actor settles first, pot0 rolls and opportunity shrinks; codehash abort protects |
| Market (ETH price / PFWA exit slippage) | M | L | Live ETH $1541.10; PFWA sell fork-tested at size; even zero-loss PFWA exit ceiling $4.01 <$5 | ETH/PFWA price move can only lower or not raise above $5 ceiling |
| Execution (gas/RPC/revert/boundary miss) | M | M | Stage 1+2 script preflights; run near round end; base fee 20.024 gwei, measured 6.99M gas ~$0.23; retry/bump | If settle0 lands but play lands next round, rollover sits in old round; recover by settling that round later or lose to competitor |
| MEV/front-running/copycat | M | M | No public mempool; submit private/sequencer RPC; atomic-timed near round end; cap stake 0.001 ETH ~$1.54 | Competitor can play 0.1 ETH in same round and take top1/king; we receive top2/3 or lose stake/gas (~$1.70 max) |
| Bridge (Across failure/quote change) | L | M | Live quote 0.00108→0.0010753 ETH ~2s, min 0.000324 ETH; canonical Delayed Inbox fallback ~10 min; return Across ~6s or 7-day Outbox | Relayer/sequencer downtime; funds remain on Robinhood Chain, recover via fallback |
| Regulatory/legal (gaming/prize, sanctions) | L | M | Public permissionless game, no mixer/KYC; read-only package; do not operate if prohibited | Jurisdiction-specific gaming/prize rules; no sanctions exposure observed |
| Counterparty/admin (owner/operator) | L | L | Arena immutable; owner/operator cannot pause settle/play/claim for retired Arena; only operator buyback/refundDiceRequest | Owner could change nothing on retired arena code; operator can only buyback reserve |
| Token behavior (PFWA transfer tax/exit) | M | M | Fork-tested buy/sell through HookrRouter: 27,569 PFWA → 0.000878 ETH; hold PFWA until claim satisfies heldToClaim | PFWA pool liquidity/tax could worsen; stake already capped at 0.001 ETH |
| No-victim / probability of trigger | H | H | Dossier called conditional; live state verified pot0 already exists (no victim needed) | Actually trigger is permissionless once round ends; only competition/time risk remains |

- **Worst-case loss:** starting capital 0.0011045 ETH ($1.70) on Ethereum; max loss if opportunity
  disappears after bridge/play = stake 0.001 ETH + gas ~0.000147 ETH + bridge fees ~0.000071 ETH ≈
  **$1.88**; if copied and we finish 2nd, prize ~0.000704 ETH still > stake? Net could be ~-$0.30; in
  the worst case `claim` fails/stake lost, loss ≤ **$1.70** plus already-counted L1 gas (~$0.04).

## 9. Execution package
- Files: `broadcast/README.md`; `broadcast/foundry.toml`; `broadcast/script/Ex185Capture.s.sol`;
  `broadcast/submit.sh`; `broadcast/run.sh`; `broadcast/unsigned_txs.json`.
- Commands (copy-pasteable; env names only):
```bash
cd execution-campaign/reports/EX-185-pfwa-sherwood-retired-arena-pot0/broadcast
export RPC_URL="https://robinhood-rpc.publicnode.com"   # use private/trusted RPC to broadcast
STAGE=1 bash submit.sh                                   # DRY RUN (no key; preflight+Plan)
export PRIVATE_KEY="<your key from env>"                 # never commit/echo
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX185 STAGE=1 bash submit.sh  # actual (NO-GO economics)
STAGE=2 ROUND=<round_played> bash submit.sh              # DRY RUN stage 2
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX185 STAGE=2 ROUND=<round_played> bash submit.sh
```
- Preflight/abort: chain id 4663; Arena codehash `0x17d4fe7f...`; stage1 pot(0)>0, round0 unsettled,
  playerCount(0)=0, pendingFlips(0)=0, timestamp>=roundEnd(0)+900; stage2 timestamp>=roundEnd(ROUND)+900,
  ROUND valid; public RPC guard; `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX185` required. Dry-run log:
  `evidence/broadcast_dryrun_stage1.log` (Plan emitted, no tx).
- Fork simulation evidence: `evidence/fork_test_CaptureFresh.t.sol` + `fork_test_capture_one.log` +
  `fork_test_loops_negative.log` (all PASS at block 145882698; negative controls claim-before-settle
  and settle-before-end revert, double settle reverts).
- Private-mempool submission: Robinhood chain has no public mempool/private relay; use the
  sequencer/trusted RPC, and run near round end; no Flashbots/MEV-Blocker endpoint on 4663.
- Rollback/exit: if `settle(0)` succeeds but `play` reverts, rollover sits in that round's pot and
  can be rolled later; if `play` succeeds but `claim`/sell fails, keep PFWA (needed for claim),
  claim within 7 days, then sell; revoke PFWA approval to HookrRouter after sale.

## 10. Verdict and reasoning
- **NO-GO (`no_go`)**, confidence HIGH. Decisive verified blockers: (1) actual max net after all
  costs is **$2.97** (0.001925636 ETH) using the optimal 3 rolling rounds, PFWA exit quote
  0.000878028 ETH/round, 6,993,700 gas at 21,024,000 wei, Across in/out fees and L1 gas; (2) even the
  gross infinite-loop prize ceiling is **0.002601274312729560 ETH = $4.01**, below the $5 GO floor at
  $1541.10/ETH; (3) no scaling/loop count/lender can break that ceiling; all live siblings are also
  below $5 individually and are not part of this dossier.
- What would change the verdict: ETH price above ~$1922 making the gross ceiling >=$5 (still need
  costs) or a second stranded pot/funded sibling with a higher balance; neither exists at the pin.
- Residual caveats for parent: dossier's runtime code hash is wrong (actual `0x17d4fe7f...`); dossier
  under-analyzed PFWA exit, loops, bridge costs, and currentRound; sibling V21 has expired unclaimed
  prizes 0.004359 ETH via `sweepUnclaimed` (separate opportunity, ~13.5h wait, WIF exit UNVERIFIED).

## 11. Evidence index
- `evidence/raw_rpc_robinhood_pin145882698.json` — raw eth_getBlockByNumber, eth_getCode, eth_getBalance,
  eth_call responses at pin 145882698 (hash/timestamp/basefee/codehash/pot/round/results/adapter).
- `evidence/fork_test_CaptureFresh.t.sol` — fork harness at block 145882698 (capture, 3 loops, negatives).
- `evidence/fork_test_capture_one.log`, `evidence/fork_test_loops_negative.log` — PASS logs, gas, exact
  prize/sell outputs at pin.
- `evidence/siblings_live.json` — live sibling balances/rounds/pots/unsettled state (latest block
  145904819/check; target still live at block 145909124).
- `evidence/prices_bridge.json` — Across ETH quotes, DefiLlama/Coinbase/Binance ETH prices, timestamps.
- `evidence/calculations.json` — exact loop arithmetic, gas, bridge, repatriation, infinite ceiling.
- `evidence/broadcast_dryrun_stage1.log` — guarded submit.sh dry-run (no broadcast).
- `broadcast/*` — guarded package/README/unsigned tx templates.
- **UNVERIFIED:** existence/liquidity of any general flashloan lender on Robinhood Chain 4663 (none
  found; irrelevant because capital is $1.70 dust and non-atomic); WIF exit quote/liquidity for the
  V21 sibling (not fork-tested; not counted in EX-185); full historical logs of who previously played
  round 0 (only current on-chain state/pot verified; no archive log query needed).
