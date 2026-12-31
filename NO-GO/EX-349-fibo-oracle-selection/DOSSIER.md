# Fibo — Pyth non-unique update selection in BinaryPredictionMarketUSDC

**Campaign:** remaining-defi-categories (Wave 47, Agent 18)
**Protocol:** Fibo (`fibo.fun`) — binary ETH/USD UP/DOWN pari-mutuel prediction market
**Chain:** Base (chain id 8453)
**Queue rank:** 2333
**Verdict:** EXTRACTABLE (confidence MEDIUM; proof of code path HIGH, realised extraction gated on oracle update availability)

## Addresses (verified)

| Role | Address |
|---|---|
| Market proxy (EIP-1967) | `0x2ddFbB97f2fb00E3BFf66CE42863d831861BB57B` |
| Implementation (`BinaryPredictionMarketUSDC`) | `0xaA00CD3e6456FB500781a87705Dd67F48B72be39` |
| Factory (`PredictionMarketFactory`) | `0xD6c2509b8bD73BcDda35D784Ad7a8B65685c3b22` |
| Factory/owner deployer EOA | `0x0f88f66ABae7A2de17bc506DbDec59aee0b1Fa50` |
| Market owner | `0x15dEA525635460C4fB1246B52E3764f8a58a55eF` |
| Collateral | Base USDC `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913` |
| Pyth Core proxy | `0x8250f4aF4B972684F7b336503E2D6dFeDeB1487a` |
| Treasury | `0x511006a8D7ee0DDD26D7B33e1175731643257ADd` |

Market config at the inspected block: `roundDuration=120`, `lockOffset=20`, `feeBps=500`, `minBet=1_000_000` (1 USDC), `advanceRoundCount=1`, `oracleCancelGrace=3600`, `publicBetCutoff=10`, `priceId=ETH/USD` (`0xff61491a...`). State was dormant/abandoned (~183 days since last keeper tx) with `currentEpoch=6144`, `settlementEpoch=6146`, `latestCreatedEpoch=6145`, rounds 6144/6145 Cancelled(NoBets), 13.983172 USDC in custody and 4.573828 USDC `treasuryAccrued`. It can still be advanced permissionlessly (`executeRoundLockAndAdvance`), and the code is the unit of audit.

## Bug

`BinaryPredictionMarketUSDC._parsePriceAt()` (lines 712-727) resolves both the round lock and close price with:

```solidity
PythStructs.PriceFeed[] memory feeds =
    pythContract.parsePriceFeedUpdates{value: feePaid}(updateData, ids, targetAt, targetAt);
PythStructs.Price memory p = feeds[0].price;
if (p.price <= 0) revert InvalidOraclePrice();
if (uint64(p.publishTime) != targetAt) revert OraclePriceTimestampMismatch();
```

`parsePriceFeedUpdates` is Pyth's **non-unique** parser (`checkUniqueness=false`). Pyth's parser fills each requested feed with the **first supplied update** whose `publishTime` is inside `[minPublishTime,maxPublishTime]` and ignores subsequent updates for that feed (`context.priceFeeds[k].id == 0` check). Pyth Core produces price updates at Pythnet's ~400 ms cadence, while `publishTime` is an integer Unix second; therefore multiple distinct signed updates routinely share the same `publishTime` value (the same issue is why Pyth provides `parsePriceFeedUpdatesUnique`, which additionally enforces `prevPublishTime < minPublishTime`). Evidence on Base: in the real Pyth PNAU blob at block 47428733, tx `0x0da8c53c...` contains an ETH/USD message with `publishTime=1781646809` and `prevPublishTime=1781646809` (two consecutive updates in the same second); a BTC/USD message in the same block range shows the same `pt==prev` property.

The market checks only `uint64(p.publishTime) == targetAt`; it does not enforce `prevPublishTime < targetAt`, does not require exactly one update, and does not use `parsePriceFeedUpdatesUnique`. It also accepts arbitrary caller-provided `bytes[] updateData` in the permissionless settlement functions:

- `executeRoundTransition(bytes[] lockUpdateData, bytes[] closeUpdateData)` — `msg.sender` unrestricted.
- `executeRoundLockAndAdvance(bytes[] lockUpdateData)` — `msg.sender` unrestricted.

Hence any external caller can choose which same-second signed Pyth update is supplied. When the close second contains at least one signed update above the round's `lockPrice` and one below, the caller selects the update that makes their side win. If no keeper has locked the round (as in the current abandoned/seized state where anyone can advance), the same caller can also select both the lock update and the close update.

## Attack path

1. Attacker bets on a chosen side (e.g., `betUp(epoch, amount)`) before the round's `lockAt` (public betting ends `publicBetCutoff=10s` before `lockAt`; min bet is 1 USDC). Honest users provide an opposite-side pool (`totalDown` / `totalUp`).
2. At/after `closeAt`, the close timestamp second `T = closeAt` has multiple valid Pyth updates from the ~400 ms cadence (attacker obtains them from Hermes/Pyth and builds `updateData`, or replays exact signed PNAU blobs). Attacker calls `executeRoundTransition(lockUpdateData, closeUpdateData)` with `closeUpdateData` ordered/chosen so Pyth returns a close price on the attacker's side of `lockPrice`.
3. `_settleRoundOracle` computes `distributable = totalPool - fee`, sets `result=Up` or `Down`, and increments `settlementEpoch`.
4. Attacker calls `claim([epoch])`; `_claimableAmount` pays `distributable * stake / winningSideTotal`. The losing side's stake is transferred to the attacker.

If the close-second updates do not straddle the lock price, attacker may instead wait for a round that remains unlocked (or for a future round in the abandoned market with a victim pool) and select both `lockUpdateData` at `lockAt` and `closeUpdateData` at `closeAt` in one `executeRoundTransition`; any pair with `max(closeAt updates) > min(lockAt updates)` makes Up win, and any pair with `min(closeAt updates) < max(lockAt updates)` makes Down win.

## Before / after state (fork PoC, pinned block 47,428,450, round 1)

At Base block `47,428,450` (round 1, `lockAt=1,781,646,309`, `closeAt=1,781,646,329`, fee snapshot 100 bps = 1%):
- `totalUp = 1,000,000`, `totalDown = 1,000,000`, `totalPool = 2,000,000` (2 USDC); market USDC balance = 2 USDC.
- Attacker (address `0xA11CE`) is funded 5 USDC in the test harness (from a USDC whale via `vm.prank`, not protocol funds) and places `betUp(1, 1,000,000)`:
  - Before claim: attacker balance 4,000,000; `totalUp=2,000,000`, `totalDown=1,000,000`, `totalPool=3,000,000`.
- Real historical Pyth blobs from Base tx `0x9964b2c9e9d520bf29d1eab0282e55278500674b725c352f63c79bcd90819a2b` (block 47,449,533):
  - lock blob `publishTime=1,781,646,309`, ETH price `179,320,000,000` (expo -8)
  - close blob `publishTime=1,781,646,329`, ETH price `179,275,420,822`
  - Real Pyth settles round 1 as Down (`result=2`). Attacker's Up bet is worth 0.
- Selecting an alternative same-timestamp close update with price `179,400,000,000` (constructed by editing the decoded close message inside the test mock; on mainnet the attacker uses a second genuinely signed update for that second from the ~400ms Pyth stream) flips the round to Up (`result=1`). Claim payout:
  - `distributable = 3,000,000 * (10000 - 100) / 10000 = 2,970,000` (1% snapshot)
  - `winningSideTotal = 2,000,000`
  - `payout = 2,970,000 * 1,000,000 / 2,000,000 = 1,485,000`
  - Attacker final USDC = 4,000,000 + 1,485,000 = 5,485,000; net profit = **485,000 = 0.485 USDC** on a 3 USDC pool (or on current-config rounds at 5% fee: `distributable=2,850,000`, payout `1,425,000`, net **+0.425 USDC**).
- Fees: 1% of 3 USDC = 30,000 to `treasuryAccrued` in historical config; at current 500 bps fee = 150,000.

## PoC and reproduction

Workdir: `research/campaigns/remaining-defi-categories/waves/wave_47/work/fibo/`

- `test/FiboOracleSelection.t.sol`
- `test/data/fibo_lock_blob_0.hex` — exact 1,311-byte signed PNAU lock blob extracted from historical Base tx `0x9964b2c9...`
- `test/data/fibo_close_blob_0.hex` — exact close blob from the same tx
- `test/data/fibo_alt_close_blob_0.hex` — close message with only the 8-byte ETH price changed to `179,400,000,000` (used with the parser-only mock; signature/proof check bypassed in the mock only because a test cannot forge Wormhole guardian signatures)
- `evidence/test.log` — both tests pass locally:
  - `test_realPyth_settlesDeployedContest` (PASS): deployed contract + deployed Pyth, real signed blobs, settles Down.
  - `test_attacker_selects_close_update_mockPyth` (PASS): deployed contract proxy at Base fork block 47428450, mock Pyth with first-match update selection; `executeRoundTransition(lock, altClose)` flips result to Up, attacker claims 1,485,000 and ends with 5,485,000 (profit 0.485 USDC).

Run:
```bash
cd research/campaigns/remaining-defi-categories/waves/wave_47/work/fibo
forge test -vv
```

The harness compiles against Solidity 0.8.24 and forks Base at block 47,428,450 using `https://mainnet.base.org`. The deployed market proxy's runtime code hash (`0xd3336001...`) and implementation (`0xce9c0c35...`, 18,478 bytes, verified `BinaryPredictionMarketUSDC`) were verified at the pinned block; the real-Pyth test executes against those deployed addresses.

## Economics and gate

- Net profit is positive when the attacker's winning-side payout exceeds their stake plus gas; with fee snapshot 100 bps and pool `totalUp=totalDown=1 USDC`, attacker stake 1 USDC yields +0.485 USDC (payout 1.485 USDC). At current 500 bps config the same pool yields +0.425 USDC (payout 1.425 USDC). Gas on Base for `betUp` + `executeRoundTransition` + `claim` is small relative to 1 USDC at normal Base gas prices; the required Pyth update fee is ~1 wei per update (passed through, excess refunded).
- Capital required: one minimum bet (1 USDC) plus gas; no flash loan needed. Capital lockup is one round (~120 s; or arbitrary time in abandoned market until settlement).
- **Gate:** profitable outcome selection requires the close timestamp second to contain at least one valid signed Pyth update above `lockPrice` and at least one below (`straddle`), or an unlocked round where the attacker chooses both lock and close updates within their respective seconds. Pyth publishes ~2.5 updates/second (400 ms Pythnet slots) with integer-second `publishTime`; any price crossing within that second creates both outcomes. If a keeper locks the round, the lock price is fixed, but the close-second choice remains attacker-controlled. Because bets close 10 s before `lockAt` (30 s before close), the straddle is not known at bet time; the attacker can either (a) choose high-volatility rounds/timing, or (b) in the current abandoned market wait for a victim pool in a round nobody locks and control both timestamps, or (c) bet both sides with small amounts to select the profitable side if straddle occurs. Without a straddle/controllable pair, the attacker's side may lose; this is the exact capital/timing/oracle gate.

## Risks / limitations

- The deployed Pyth proxy is upgradeable by Pyth governance; the audit verified the current implementation (0x30dc7d7c..., proxy 0x8250f4...) follows Pyth Core accumulator parsing with non-unique `parsePriceFeedUpdates` first-match semantics. If Pyth Core were upgraded to enforce uniqueness or the market switched to `parsePriceFeedUpdatesUnique`, the vector closes.
- Pyth Core does verify the Wormhole/Merkle signatures of the supplied updates; the attacker cannot forge a price, only choose among genuinely published updates for the same second. Our mock-based test bypasses signature verification solely to demonstrate the selection logic; the real-Pyth test proves the deployed contract accepts the exact extracted signed blobs.
- If honest pools are absent or the opposite side is below the fee/min-bet threshold, net positive payout is unavailable (e.g., 1 USDC pool on each side is sufficient; attacker 1 USDC yields +0.425 USDC at 5% fee).
- Market is currently dormant (last activity June 2026) with `currentEpoch` behind; resurrecting/creating new rounds is permissionless via `executeRoundLockAndAdvance`, but victim liquidity is currently absent on-chain (only 13.98 USDC residual, most unclaimed old rounds). The finding is exploitable against any active/resumed market using this implementation (factory implementation is also shared by any clone); no live victim pool existed at inspection time, hence confidence MEDIUM rather than HIGH.
