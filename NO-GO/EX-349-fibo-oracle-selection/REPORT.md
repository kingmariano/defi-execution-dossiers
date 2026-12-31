# EX-349 — Fibo — Base

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-30T03:51:35Z (Base block 77061601)
**Dossier:** `extractables/conditional/EX-349-fibo-oracle-selection.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The Pyth non-unique update selection bug is present in the live verified
`BinaryPredictionMarketUSDC` implementation (`0xaA00...be39`, codehash
`0xce9c0c35...80ef`, source byte-identical to dossier) and the historical fork test at Base
block `47428450` still passes 2/2 (real signed Pyth blobs settle Down; a second same-timestamp
close update flips Up and pays **+0.485 USDC** on a 3 USDC pool). But at the fresh pin (Base
block **77061601**, hash `0x98af...cebf`), the **only market** (`marketCount=1`) has been
round state frozen since block **47929754** (`2026-06-28T12:14:15Z`, **184.65 days**), `currentEpoch=6144`
and `latestCreatedEpoch=6145` are both `Cancelled(NoBets)`, `settlementEpoch=6146` points to
a non-existent round (`executeRoundTransition` reverts `NoProgress`), and there is **no live
victim pool**. Permissionless `executeRoundLockAndAdvance` (fork-verified) only creates empty
rounds; the attacker cannot manufacture a counterparty, and self-betting both sides loses the
5% fee. **Expected net now = $0; max extractable at current state = $0. NO-GO.**

## 1. Dossier re-derivation against live state

- **Chain / pin:** Base mainnet chain ID **8453**; fresh pin block **77061601** (hash
  `0x98af904e11c7cb8c1b7b464851adf2e1c79da8c366e32f5b4afb6a530b31cebf`, timestamp
  `1798602695` = 2026-12-30T03:51:35Z, baseFee `5,036,760` wei = 0.00503676 gwei, gasLimit
  40M). Dossier pin was 76410937; live head advanced ~650k blocks. Raw data in
  `evidence/base_block_77061601.json`, `evidence/fibo_state_77061601.json`,
  `evidence/fibo_rpc_raw_77061601.json`.
- **Addresses / code:**
  - Market proxy `0x2ddFbB97f2fb00E3BFf66CE42863d831861BB57B`: 130-byte EIP-1967/UUPS
    proxy, runtime codehash **`0xd3336001...a50d`**; EIP-1967 impl slot =
    `0xaA00CD3e6456FB500781a87705Dd67F48B72be39`.
  - Implementation `0xaA00...be39`: 18,478 bytes, codehash **`0xce9c0c35...80ef`**
    (matches dossier), verified source exact match to local workdir source (sha256
    `e9b65cef...b2b`; `evidence/fibo_verified_source_hash.json`,
    `evidence/BinaryPredictionMarketUSDC.verified.sol`).
  - Factory `0xD6c2509b8bD73BcDda35D784Ad7a8B65685c3b22`: code 2,772 bytes, hash
    `0xb5f838...3d14`, owner `0x0f88...1Fa50`, `marketImplementation` = same impl,
    **`marketCount()=1`**, `getMarkets()=[0x2ddF...b57b]`.
  - Collateral USDC `0x833589...2913`; Pyth proxy `0x8250...487a` (impl slot
    `0x30dc7d7ce20d5fe2b365cf23901ea327eb28a86f`, version `1.4.6`, codehash
    `0x5de9d38e...4d45`, `priceFeedExists(ETH/USD)=true`, `getUpdateFee` fields 0).
- **Bug path (deployed source verified):**
  - `_parsePriceAt()` (lines 712-727) calls `pythContract.parsePriceFeedUpdates{value:
    feePaid}(updateData, ids, targetAt, targetAt)` — the non-unique parser — then requires
    `uint64(p.publishTime) == targetAt`; it never enforces `prevPublishTime < targetAt` and
    never uses `parsePriceFeedUpdatesUnique`. Both `parsePriceFeedUpdates` (selector
    `0x4716e9c5`) and `parsePriceFeedUpdatesUnique` (`0xaccca7f9`) exist in live Pyth impl.
  - `executeRoundTransition(lockUpdateData, closeUpdateData)` and
    `executeRoundLockAndAdvance(lockUpdateData)` are permissionless and accept caller-supplied
    `bytes[] updateData`. With multiple genuine Pyth updates sharing the same integer
    `publishTime` (400 ms Pythnet cadence), the caller chooses which update is firstmatched
    and can flip the close price across the lock price. Real same-second consecutive updates
    were verified on Base: tx `0x0da8c53c...c99c` at block 47428733 has ETH/USD
    `publishTime=1781646809`, `prevPublishTime=1781646809`
    (`evidence/fibo_pyth_duplicate_tx_evidence.json`).
  - Historical fork rerun (`evidence/fibo_historical_test.log`): 2/2 PASS at block 47428450
    against deployed proxy + deployed Pyth proxy; real signed blobs lock at 179,320,000,000
    and close 179,275,420,822 → Down; mock-Pyth selection flips to Up, attacker claims
    1,485,000 on a 3 USDC pool (initial totalUp=1, totalDown=1, attacker +1 Up), profit
    +0.485 USDC at 1% historical fee snapshot.
- **Live state reads:**
  - `currentEpoch=6144`, `settlementEpoch=6146`, `latestCreatedEpoch=6145`,
    `treasuryAccrued=4,573,828` (4.573828 USDC), `bettingPaused=false`,
    `publicBetCutoff=10`, `sessionModeEnabled=false`.
  - Config: `roundDuration=120`, `lockOffset=20`, `feeBps=500` (5%), `minBet=1,000,000`
    (1 USDC), `maxBetPerWalletPerRound=0`, `maxTotalPoolPerRound=0`,
    `advanceRoundCount=1`, `oracleCancelGrace=3600`, treasury `0x5110...7ADd`.
  - USDC balance of market **13,983,172 = 13.983172 USDC**. Of this, 4.573828 USDC is
    `treasuryAccrued` (withdrawable only by owner); remaining **9.409344 USDC** is
    original bettors' claimable winnings/refunds (`claim` is keyed to `msg.sender`;
    `claimable(attacker,1)=0`; no transferable position token).
  - Round 6144 and 6145: both `status=4` (Cancelled), `cancelReason=1` (NoBets),
    `totalUp=totalDown=totalPool=0`. Round 6146: all zero `status=0` (None).
  - Round 1: `status=3` Settled, `result=2` Down, `totalUp=1,000,000`,
    `totalDown=1,000,000`, `totalPool=2,000,000`, `distributable=1,980,000`,
    `winningSideTotal=1,000,000`, `paidOutSum=0` (winner never claimed). Only that original
    bettor can claim.
  - Last round-state event found in scan around the transition timestamp: block **47929754**, timestamp **1782648855** (`2026-06-28T12:14:15Z`),
    `RoundTransitionProgress(epoch=6145, status=4 Cancelled, currentEpoch=6144)`. Dormancy
    at pin = 15,953,840 s = **184.65 days**. Event counts for 47,899,750-48,029,750
    (`evidence/fibo_activity_last_logs_summary.json`) show normal round flow then stop.
- **Live fork negative controls (`evidence/fibo_live_test.log`, 2/2 PASS at block 77061601):**
  - `executeRoundTransition(empty, empty)` reverts `NoProgress` (settlementEpoch=6146 round
    status None).
  - `withdrawTreasury(1)` from attacker reverts (onlyOwner).
  - `claimable(attacker,1)=0`; `betUp(6144,1e6)` reverts (cancelled round).
  - `executeRoundLockAndAdvance(empty)` is permissionless: first call sets
    currentEpoch=6145, latestCreated=6146; second sets currentEpoch=6146, latestCreated=6147,
    creates Open round 6146 with totalUp=0/totalDown=0. No counterparty can be created.
- **Dossier comparison table:**

| Claim | Dossier | Live @ 77061601 | Difference |
|---|---|---|---|
| Market state | currentEpoch 6144, settlementEpoch 6146, latestCreatedEpoch 6145; rounds 6144/6145 Cancelled(NoBets) | same | unchanged |
| USDC custody / treasury | 13.983172 USDC; 4.573828 treasuryAccrued | same | unchanged |
| Config | 120s, lockOffset 20, fee 500 bps, minBet 1 USDC, cutoff 10, advance 1 | same | unchanged |
| Dormancy | ~183 days since last keeper tx at dossier inspection | 184.65 days since last log at pin | time advanced; still dormant |
| Codehash | proxy `0xd3336001...`, impl `0xce9c0c35...` 18,478 bytes | exact same | unchanged |
| Factory siblings | not stated | `marketCount=1`, only market 0x2ddF... | no other market |
| Pyth impl source | describes non-unique semantics | source unverified on BaseScan; impl v1.4.6 has both selectors; historical deployed-Pyth test passes | mechanism confirmed; source UNVERIFIED |
| Victim pool | no live victim pool | confirmed zero pools; 9.409344 USDC non-treasury is original bettor claims | unchanged |
| Historical PoC | 2/2 pass at 47428450 | rerun 2/2 pass | confirmed |

## 2. Cross-chain funding and repatriation (ETH treasury)

Quotes are live Across v3 API responses at `quoteBlock` 26740900
(`evidence/fibo_bridge_quotes.json`); Base is Ethereum L2 (chain 8453), treasury chain 1.

- **ETH → Base:** Across v3 native ETH: Ethereum SpokePool
  `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Base SpokePool
  `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64`; 0.01 ETH quote: fee
  `2,865,356,908,913 wei` = 0.00000286536 ETH (~$0.00442), output 0.009997135 ETH, fill
  **2 s**, minDeposit `0.00032393 ETH`, `isAmountTooLow=false`. Fallback canonical
  `L1StandardBridge 0x3154Cf16ccdb4C6d922629664174b904d80F2C35` →
  `L2StandardBridge 0x4200000000000000000000000000000000000010` (~minutes, L1 gas).
- **Base → ETH (profit USDC):** Across v3 USDC: Base SpokePool `0x09aea...EC64` →
  Ethereum SpokePool `0x5c7B...35C5`; 1 USDC quote: fee **0.014142 USDC** (1.41%), output
  0.985858 USDC, fill **7 s**, minDeposit 0.500147 USDC. 2 USDC from Ethereum→Base quote
  fee 0.002857 USDC (0.14%), output 1.997143 USDC, fill 1 s. Fallback canonical withdrawal
  `L2StandardBridge`/`OptimismPortal 0x49048044D57e1C92A77f79988d21Fa8fAF74E97e` (~7-day
  challenge), or CEX; or CCTP for USDC.
- **Gas token acquisition:** ETH is Base native gas token; bridge/swap small ETH (0.01 ETH
  quote above) to ETH on Base, then swap to USDC; gas at pin is cheap (~0.005 gwei).
- **Net repatriated value:** only relevant if a victim pool existed; for 1 USDC winning
  payout, Across fee ~1.4% + L1/Base gas ~$0.03; currently $0 extractable.

## 3. Private mempool / front-running

- Base is an OP Stack L2 with a centralized sequencer and **no public mempool**;
  Flashbots Protect / MEV Blocker are Ethereum-mainnet services with no documented Base
  endpoint. Submit directly to the Base sequencer (`https://mainnet.base.org` or a private
  provider/own node). The sequencer orders transactions and RPC operators see submissions.
- Copycat analysis: the vulnerable selection happens at `executeRoundTransition` and the
  caller-supplied Pyth update data is visible in the tx; a searcher seeing a pending
  settlement could submit their own update for the same timestamp and race to claim. The
  bet must land before `lockAt` (public cutoff 10 s before lock; `publicBetCutoff=10`), and
  close settlement occurs 20 s after lock. Mitigation if a live pool ever appears: direct
  sequencer/private submission, single atomic transition tx with chosen close update,
  pre-signed txs, small size; worst-case loss bounded by stake + gas.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (USDC):** **Impossible atomic.** The exploit
   requires placing a bet **before** `lockAt`, then settling after `closeAt` = `lockAt + 20 s`
   (roundDuration 120, lockOffset 20) in a later transaction, then claiming in another tx.
   A flashloan must be repaid in the same transaction; USDC is locked in the market's
   internal `BetInfo` accounting until settlement. Exact live lender checked: Uniswap V3
   Base USDC/WETH 0.05% pool `0xd0b53D9277642d899DF5C87A3966A349A798F224` holds
   **1,051,374.579163 USDC** at pin (token0 WETH, token1 USDC, fee 500 = 5 bps; interface
   `flash(address,uint256,uint256,bytes)`, 1 USDC repay = 1.0005 USDC). Even with deep
   liquidity, repayment cannot happen atomically. Custom EVM lenders on Base likewise
   cannot bridge the 20 s lock. No atomic lender path exists.
2. **Acquisition-only flashloan:** Borrow 1 USDC, bet, and repay from exit proceeds in the
   same tx — impossible for the same multi-block timing; exit only after close + settlement
   + claim. Non-atomic alternative is wallet USDC funded from ETH treasury (Across).
3. **LP/receipt/PT token flashloan:** Not applicable — the market issues no LP/receipt/PT
   position token; bets are non-transferable `bets[epoch][user]` records, so there is
   nothing borrowable or transferable.
4. **Flashloan + collateralized loop:** Not applicable — no collateralized position or
   lender accepts the claim as collateral; no loop can magnify an absent victim pool.
5. **Cross-chain / non-atomic variant:** Base is target chain; multi-block 120 s round
   and 20 s lock/close window preclude atomic cross-chain; best funding is direct USDC on
   Base via Across (quote above) or existing Base balance.
6. **Final determination:** **impossible** atomically (multi-block lock/close + claim),
   **unnecessary** by capital ($1 USDC min bet + ~$0.03 gas + ~$0.08 funding = ~$1.11 <<
   $500); with no victim pool the realistic profit is $0. `flashloan_feasible=false`,
   provider/fee not applicable ($0).

## 5. Minimum capital and loopability

- **All-in minimum capital:** minimum bet **1.000000 USDC**; Base gas for bet+transition+
  claim ~1M L2 gas at 5,036,760 wei = 0.000005036 ETH ($0.0078) plus Base L1 data fee for
  2,884-byte transition calldata = **12,454,907,740 wei** ($0.0192 measured via
  GasPriceOracle `0x4200...000F` at pin), total gas/L1 ~**$0.030**; ETH→Base funding L1 gas
  (~150k gas at 0.316 gwei = $0.073) + Across fee (0.002857 USDC on 2 USDC quote) ~$0.075.
  Total **~$1.11** all-in from Ethereum treasury (or ~$1.03 if already funded on Base) —
  well under **$500**. Arithmetic in `evidence/fibo_economics_calc.json`.
- **Loopability:** Not loopable **now** — no live victim pool and market dormant 184.65
  days; the only permissionless loop is `executeRoundLockAndAdvance` creating empty rounds
  (verified fork) which yields zero profit and costs gas. If a victim pool existed, one
  round is ~120 s and profit is bounded by the victim losing pool; repeated rounds require
  fresh victims (cannot manufacture). Current loops = 0.
- **Stop condition:** any live round with both `totalUp>0` and `totalDown>0` would be a
  state change; otherwise do not transact.

## 6. Maximum profit and siblings

- **Optimized size at current state:** **$0**. No open/locked round has two-sided bets;
  attacker cannot claim others' stakes/refunds (`claimable(attacker,1)=0`), cannot withdraw
  treasury (`onlyOwner` revert). The 13.983172 USDC market balance is not attacker cash.
- **Theoretical per-round arithmetic (not currently realizable):** 5% fee (`500 bps`).
  - Dossier scenario (existing totalUp=1, totalDown=1; attacker adds 1 Up): totalPool=3
    USDC, fee=0.15, distributable=2.85, winningSideTotal=2, attacker payout=1.425 on 1.0
    stake → **+0.425 USDC** before gas (~$0.395 after ~$0.03 gas).
  - Attacker sole winner (1 Up vs 1 Down victim): totalPool=2, fee=0.10, payout=1.90,
    **+0.90 USDC** before gas (~$0.87 after gas).
  - To reach **$5 net** as sole winner with S=1 USDC: `0.95*V − 0.05*1 − 0.03 >= 5` →
    losing victim pool **V >= $5.35**. No such pool exists. Self-betting both sides
    guarantees loss of 5% of own pool.
- **Sibling table:**

| Target | Chain | Address | TVL/liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| Fibo ETH-USD market (primary) | Base | `0x2ddF...b57b` | 13.983172 USDC custody; 4.573828 treasury; 9.409344 user claims | $0 now | dormant 184.65d; rounds 6144/6145 Cancelled; no victim | `fibo_state_77061601.json` |
| Other markets in factory | Base | factory `0xD6c2...3b22` | marketCount = 1 | $0 | none exist | `fibo_state_77061601.json` |
| Same implementation other proxies | multi-chain | impl `0xaA00...be39` | unknown | UNVERIFIED | no chain-wide proxy index exists; not part of this target | `fibo_siblings_overlap.json` |
| Pyth non-unique family protocols | multi-chain | various | unknown | not enumerated | same Pyth pattern may affect other prediction markets | `UNVERIFIED.md` |

- **Caps:** live liquidity/exit caps total at $0; USDC/USDC pair is deep, but no claim is
  owned by attacker; no DEX for outcome positions. Overlap check: `pocs/INDEX.csv` contains
  only EX-349 for Fibo and no prior report mentions Fibo (`evidence/fibo_siblings_overlap.json`).

## 7. Timing, locks and maturity

- **Gate:** live two-sided victim pool in a round the attacker bets before `lockAt`
  (`publicBetCutoff=10 s` before lock; `lockAt` = start+100 s, `closeAt` = start+120 s) plus
  a same-second Pyth straddle across the lock price (probabilistic). Current gate has no
  victim and cannot be manufactured: the market is dormant and off-chain users are absent.
- **Next gate/date:** none; market effectively abandoned since 2026-06-28T12:14:15Z. No
  lock or maturity for an existing position (none). If a victim appeared, T0 bet (before
  lock) → T0+100 s lock → T0+120 s close/settle → claim immediately; total ~2-3 minutes.
- **Ways to shorten:** permissionless `executeRoundLockAndAdvance` can revive epoch
  pointers (fork-verified) but creates empty rounds only; cannot create a counterparty.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: no live victim pool / abandoned market | H | H | Verify pools; no bet without two-sided liquidity; NO-GO | H |
| Smart contract: admin upgrades/pause/owner withdraw | M | H | UUPS owner is EOA `0x15dE...`; codehash check in run.sh; onlyOwner withdraw | M |
| Market: no exit for claim/non-transferable BetInfo | H | H | Only original bettor can claim; no transfer market; capital locked | H |
| Execution: multi-block 20s lock/close, Pyth update timing miss | M | M | Permissionless transition but requires exact timestamp update; risky | M |
| MEV/front-run: copycat selects opposite close update | M | M | Private sequencer submission; but no victim pool currently | M |
| Bridge: ETH→Base / Base→ETH fee or delay | L | L | Across quotes 2s/7s; canonical bridge fallback 7-day; small size | L |
| Regulatory/legal: oracle manipulation / ToS | M | M | Read-only audit; do not broadcast; market abandoned | M |
| Counterparty: Pyth governance upgrades parser/market switches to Unique | L | H | Re-check Pyth impl selectors (`0x4716e9c5` vs `0xaccca7f9`) before any action | L |
| Token behavior: USDC depeg (collateral $1 peg) | L | L | USDC is native Base collateral; small amounts | L |

- **Worst-case loss:** if broadcasting despite no pool: 1 USDC bet (could be cancelled/
  refunded if one-sided, but if opposing side existed and attacker lost settlement choice
  the 1 USDC is lost) + ~$0.03 gas + ~$0.08 funding = ~$1.11 per attempt. No approvals to
  exploit; no admin key.

## 9. Execution package

- `broadcast/script/EX349Exploit.s.sol`: no-dependency Foundry script; `DRY_RUN=1`,
  `STEP_CODE=0` reads state and emits `StateSnapshot`/`NoGoNotice`. Broadcast steps:
  1=`executeRoundLockAndAdvance(empty)` (`ADVANCE_TIMES`), 2=`betUp/betDown(epoch,amount)`,
  3=`executeRoundTransition(lockBlob,closeBlob)` from blob files, 4=`claim([epoch])`.
- `broadcast/run.sh`: chain 8453, proxy/impl codehash checks, live state/round/USDC preflight
  with exact parsed struct, dry-run default; `--broadcast` gates
  `CONFIRM_BROADCAST=YES_I_UNDERSTAND` + `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NO_VICTIM_POOL`,
  `STEP_CODE=1..4`, and hard-aborts step 3 if `totalUp==0 || totalDown==0`. `submit.sh` wraps
  `--broadcast`.
- `broadcast/tx.json`: unsigned example calldata for advance, betUp(6146,1e6), historical
  real-blob transition calldata, and claim([1]).
- `broadcast/README.md`: exact commands, expected dry-run output, abort conditions, private
  mempool route, rollback/exit.
- **Exact commands:** `export RPC_URL=<base-rpc>; ./run.sh --dry-run` (verified on fork at
  live pin, succeeds and exits 0). Broadcast gated and NOT recommended.
- **Sim evidence:** `evidence/fibo_historical_test.log` (2/2 pass), `evidence/fibo_live_test.log`
  (2/2 pass at pin), `evidence/fibo_live_test_source.sol`.
- **Rollback/exit:** if a bet is placed on an open round and no counterparty appears,
  settle after close cancels it OneSidedRound and `claim` refunds full stake (gas lost). If
  opposing side exists and result goes against attacker, stake is lost; no revocation or
  rescue. Do not broadcast on the dormant market.

## 10. Verdict and reasoning

**NO-GO.** Decisive verified blockers: (1) at fresh pin block 77061601 the only market in
the factory has zero victim liquidity — rounds 6144/6145 are Cancelled(NoBets),
settlementEpoch=6146 is a non-existent round so `executeRoundTransition` reverts
`NoProgress`; (2) market dormant 184.65 days since block 47929754 (2026-06-28T12:14:15Z);
(3) permissionless advance only creates empty rounds (live fork proof) and cannot create a
counterparty; (4) the 13.983172 USDC balance is 4.573828 onlyOwner treasuryAccrued plus
9.409344 original-bettor claims/refunds, not attacker-extractable; (5) self-betting both
sides loses the 5% fee; (6) factory has only one market. What would change the verdict: a
live open round with a two-sided pool (totalUp>0 and totalDown>0) and an economic victim
pool >=$5.35 (for >=$5 net at 1 USDC stake) plus a same-second Pyth straddle/selected update;
re-run live fork and Pyth update simulation before any action. Residual caveats: Pyth impl
source unverified on BaseScan (bytecode v1.4.6 + both selectors present; historical
deployed-Pyth fork passed); external implementation siblings not enumerated (UNVERIFIED).

## 11. Evidence index

- `evidence/base_block_77061601.json` — raw block header.
- `evidence/fibo_state_77061601.json`, `evidence/fibo_rpc_raw_77061601.json` — live state
  reads (code hashes, slots, config, rounds, balances, factory markets) and raw JSON-RPC.
- `evidence/fibo_activity_last_logs_summary.json` — last activity block/timestamp and
  event counts; `evidence/fibo_rpc_raw_77061601.json` etc.
- `evidence/fibo_pyth_reads_raw.json`, `evidence/fibo_pyth_selectors.json`,
  `evidence/fibo_pyth_duplicate_tx_evidence.json` — Pyth version/selectors and real
  same-second update proof.
- `evidence/fibo_flash_and_price_reads_raw.json` — Uniswap V3 USDC/WETH pool liquidity/fee,
  Chainlink ETH/USD at pin.
- `evidence/fibo_bridge_quotes.json` — fresh Across ETH→Base and USDC Base→ETH quotes.
- `evidence/fibo_verified_source_hash.json`, `evidence/BinaryPredictionMarketUSDC.verified.sol`
  — verified source match to deployed codehash.
- `evidence/fibo_historical_test.log`, `evidence/fibo_live_test.log`,
  `evidence/fibo_live_test_source.sol` — fork proofs and negative controls.
- `evidence/fibo_economics_calc.json`, `evidence/fibo_negative_controls.json`,
  `evidence/fibo_siblings_overlap.json`, `evidence/UNVERIFIED.md`.
- **UNVERIFIED:** chain-wide proxy siblings of impl `0xaa00...` (no indexer; factory
  count=1); exact per-bettor composition of 9.409344 USDC non-treasury balance (all
  claim/refund only to original msg.sender; attacker claimable=0); Pyth impl full source
  (BaseScan unverified, v1.4.6 bytecode verified selectors + fork passed); live gas/L1
  data fee at future broadcast time.
