# EX-68 — Everstrat ExitQueue v1.0.0 priced-batch lapse price step — guarded broadcast package

**Verdict context: NO-GO (`no_go`).** Deployed `ExitQueue` is still v1.0.0
(`0x05Ad32E2dEeEc1acc6C5Ea2648e797bAd0feF846` via proxy
`0x70E284502e99e150Fde1C07B4E8171ffc365423c`), and `liveRedemptionOffsets()` still drops a
priced batch after `MAX_BATCH_PROCESSING_TIME = 3 days`. But at live Ethereum block
**26,682,540** (2026-12-22T01:06:35Z) there is **no live priced batch**
(`currentBatchId=24`, `liveScanFromBatchId=24`, `liveRedemptionOffsets=(0,0)`, batch 24
unpriced/empty), the automated keeper priced and processed batches 20–23 within **minutes**
(daily `BatchPriced` every 86,700s at `minBatchAge=1 day`, `RequestPulled` ~25–40 blocks /
~5 minutes after pricing), and AMM `freeBalance=0` so every exit queues. The conditional
step is also dust: with 0.2 WETH of public EVE (`256.112 EVE`, half queued) and a modelled
+10% ETH/USD NAV move, the fork-proven step gain is **0.00003806 ETH = $0.0563 gross**,
below gas. This package is complete and guarded for reproducibility; **default mode is
DRY-RUN and never broadcasts.**

## What the path would do (conditional G1)

`ExitQueue.liveRedemptionOffsets()` excludes a priced batch while
`block.timestamp - pricedAt <= 3 days`, reducing both `StrategyManager.totalNAVInETH()`
(liability) and `AMM._liveSupply()` (escrow). At `pricedAt + 3 days + 1` the loop skips
the batch, so `AMM.eveBasePriceInETH()` jumps from
`(N1 - E*P0)/(S - E)` to `N1/S`. With `N1 < N0` (NAV fell), the lapse is a step up paid by
remaining holders to whoever holds EVE through the second; with `N1 > N0`, exiting before
the step captures the in-window price. Requirements: (a) a priced batch with `E>0` left
unprocessed past 3 days (off-chain keeper failure), (b) NAV move, (c) EVE holder or public
DEX buyer. None is permissionlessly triggerable by the attacker.

- Stage `queue`: wrap WETH (`EX68_WETH_IN`, default 0.2) → buy EVE on Uniswap V3 0.3%
  pool `0xf903...` → approve AMM → `AMM.exit(requestedETH, max, tolerance)` to push a
  request into the current batch (requires `AMM.freeBalance()==0`).
- Stage `cancel`: after batch unpriced or `>3 days` priced, call
  `AMM.cancelRedemption(batchId)` escape hatch to recover escrowed EVE once.
- Stage `sell`: sell EVE → WETH on the same Uniswap V3 pool and unwrap WETH to ETH.

## Files

- `script/Ex68Everstrat.s.sol` — no-dependency Foundry script with `vm.startBroadcast()`;
  dry-run uses `ATTACKER_ADDRESS` + local `vm.deal`; stages `queue|cancel|sell`.
- `test/Ex68EverstratFork.t.sol` — local fork tests at block **26,682,540**: G1 lapse
  repro with live deployed bytecode + independent negative controls.
- `run.sh` — preflight + chain-id/codehash/impl-slot/version checks + dry-run default +
  confirmation gate.
- `submit.sh` — explicit broadcast wrapper (requires `CONFIRM_BROADCAST=YES_BROADCAST_EX68`).
- `unsigned_tx.json` / `calldata.txt` — unsigned template calldata (placeholder recipient
  `0x000000000000000000000000000000000000bEEF`; dynamic amounts noted).
- `foundry.toml` — solc 0.8.30, via_ir, no external libs.

## Addresses (Ethereum mainnet, chain ID 1)

| Role | Address | Explorer |
|---|---|---|
| ExitQueue proxy (v1.0.0) | `0x70E284502e99e150Fde1C07B4E8171ffc365423c` | https://etherscan.io/address/0x70E284502e99e150Fde1C07B4E8171ffc365423c |
| ExitQueue implementation | `0x05Ad32E2dEeEc1acc6C5Ea2648e797bAd0feF846` | https://etherscan.io/address/0x05Ad32E2dEeEc1acc6C5Ea2648e797bAd0feF846 |
| AMM (NAV/base price) | `0x42c618D9457BE7cb3b836F7FD3332E2800C48a8b` | https://etherscan.io/address/0x42c618D9457BE7cb3b836F7FD3332E2800C48a8b |
| StrategyManager proxy (v1.1.0) | `0x94916ab93C669E7c734f844dB019Ce9449a3b5C9` | https://etherscan.io/address/0x94916ab93C669E7c734f844dB019Ce9449a3b5C9 |
| Controller proxy (v1.1.0) | `0x9097868dcbda5a630729015DE1ddeCd66d74052c` | https://etherscan.io/address/0x9097868dcbda5a630729015DE1ddeCd66d74052c |
| EVE token (18 dec) | `0x8FE6A43672fCa70d41e112B8426387665fD061EC` | https://etherscan.io/address/0x8FE6A43672fCa70d41e112B8426387665fD061EC |
| EVE/WETH Uniswap V3 0.3% pool | `0xf903C84644be2FEf2dff7D72972025B26526f0f4` | https://etherscan.io/address/0xf903C84644be2FEf2dff7D72972025B26526f0f4 |
| Uniswap V3 SwapRouter | `0xE592427A0AEce92De3Edee1F18E0157C05861564` | https://etherscan.io/address/0xE592427A0AEce92De3Edee1F18E0157C05861564 |
| Whitelist (`disabled=false`) | `0x225B517a68A869020D99F51fFf0Ab43D47Ce3B48` | https://etherscan.io/address/0x225B517a68A869020D99F51fFf0Ab43D47Ce3B48 |
| QueueKeeperExecutor (2.1.0-mimic) | `0xb7D76E4334e9E23B6edFF77e0C05B07E938a090B` | https://etherscan.io/address/0xb7D76E4334e9E23B6EDFF77e0C05B07E938A090B |
| WETH | `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2` | https://etherscan.io/address/0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2 |

Registered strategies live: `0xfbcC73fA67F50D38FB318991C6CAbD5A6f64014A` (USDC/WETH 0.3%)
and `0xE80bfd65A55855ead8Cb5f7040031426CB718Cc5` (WETH/USDT 0.3%); deposit weights 47/53.
Retired v1/UNI strategies hold no material NAV. Whitelist `disabled=false` blocks fresh
`AMM.enter`, but the DEX and `AMM.exit`/queue paths are permissionless.

## Environment variables (names only)

```
RPC_URL              # required full Ethereum mainnet read/preflight RPC (chain id 1)
PRIVATE_KEY          # required ONLY for --broadcast; never store in a file or paste into logs
ATTACKER_ADDRESS     # EVE holder/recipient; required for dry-run; derived from key in broadcast
EX68_STAGE           # queue (default) | cancel | sell
EX68_WETH_IN         # wei; default 200000000000000000 (0.2 WETH); guard (0, 1e18]
EX68_QUEUE_BPS       # default 5000 (50% of bought EVE queued)
EX68_MIN_EVE_OUT     # default 1 wei; EX68_PRICE_TOLERANCE default 1000000000000000000
EX68_BATCH_ID        # batch id for --stage cancel (use batchId returned by queue)
EX68_MIN_WETH_OUT    # default 1 wei
BROADCAST_RPC_URL    # optional; default REDACTED (Flashbots Protect)
CONFIRM_BROADCAST    # must equal YES_BROADCAST_EX68 for --broadcast
FORK_URL             # test-only; run.sh sets it to RPC_URL for --fork-sim (archive required)
```

Secrets: load locally with `set -a; . ./.env; set +a`, then set `RPC_URL` to a full
archive/read RPC. No key or key-bearing URL is stored in this package.

## Exact commands (from this `broadcast/` directory)

```bash
# 1) READ-ONLY PREFLIGHT + DRY-RUN (default; no key needed)
export RPC_URL="<full-ethereum-mainnet-rpc>"
export ATTACKER_ADDRESS="<your-address>"
./run.sh --dry-run --stage queue

# 2) FULL LOCAL FORK SIMULATION at block 26682540 (no signing/broadcast; archive RPC needed)
./run.sh --fork-sim

# 3) STAGE CANCEL / SELL DRY-RUN (after request exists / after expiry; otherwise preflight skips)
export EX68_BATCH_ID="<batchId>"
./run.sh --dry-run --stage cancel
./run.sh --dry-run --stage sell

# 4) PRIVATE-MEMPOOL BROADCAST — QUEUE (only if knowingly accepting NO-GO economics)
export PRIVATE_KEY="<your-key-in-env>"
export CONFIRM_BROADCAST="YES_BROADCAST_EX68"
export BROADCAST_RPC_URL="REDACTED"   # or https://rpc.mevblocker.io
./run.sh --broadcast --stage queue
# ALT: ./submit.sh --stage queue   (requires CONFIRM_BROADCAST=YES_BROADCAST_EX68)

# 5) CANCEL after unpriced/expired (>pricedAt + 3 days) or SELL EVE
./run.sh --broadcast --stage cancel
./run.sh --broadcast --stage sell
```

### Private mempool / MEV route (mandatory on Ethereum)

- Primary: **Flashbots Protect** RPC `REDACTED` (default
  `BROADCAST_RPC_URL`). Alternatives: **MEV Blocker** `https://rpc.mevblocker.io`,
  **bloXroute** protected endpoint, or `eth_sendBundle` to
  `https://relay.flashbots.net` for an atomic bundle.
- Do **not** submit to a public mempool: if a keeper-lapse state ever existed, the
  price-step second is deterministic and public, so any searcher can back-run/bundle the
  lapse or front-run the EVE buy/sell; the thin EVE/WETH pool is sandwichable. The three
  stages are separated by keeper pricing and the 3-day window and cannot share a bundle.

## Expected output (measured)

`./run.sh --dry-run --stage queue` at block ~26,682,660 printed:
```
EX-68 preflight
  chain_id=1 block=...
  ExitQueue=0x70E284... version=1.0.0 impl=0x05ad32...
  currentBatchId=24 liveScanFrom=24 liveOffsets=(0,0) MAX_BATCH_PROCESSING_TIME=259200
  currentBatch: canBeProcessed=false tokens=0 createdAt=1797483923 pricedAt=0
  AMM=0x42c618... base=707871898711528 premium=786524331901698 freeBalance=0 lockedForClaims=0 minBatch=1000000000000000
  StrategyManager NAV=7745878855440861930 wei strategies=2; EVE totalSupply=10942486726115193888328
  EVE/WETH pool=0xf903... liquidity=108146872023411201425 tick=-72245 sqrtP=2138852217974155895300317226 balances=447138615398284613324 EVE / 597976130550771053 WETH
  whitelist disabled=false ... eth_usd=147943141913e-8
  base price = 0.000707872 ETH = $1.0472/EVE; TVL = 7.745879 ETH = $11459.50
  pool V3 spot = 0.000728790 WETH/EVE = $1.0782/EVE
  WARNING: verdict is NO-GO ...
```
Forge simulation plans 5 transactions (WETH deposit 0.2 ETH, approve, V3 buy EVE, EVE
approve AMM, AMM.exit) and stops before broadcast.

`./run.sh --fork-sim` at pinned block 26,682,540 PASS output:
- `EVE_bought_0.2WETH = 256112172870303999232`
- `batchId = 24`; `nav0 = 7745959215556493543`; `supply0 = 10942486726115193888328`; `price0 = 707879242573819`
- `queued_tokensToBurn = 128056086435151999467`; after pricing `live_liability0 = 90648245472682894`; `live_escrow0 = 128056086435151999467`
- Modelled +10% ETH/USD: `nav1_net = 7380642404464029756`, `in_window_price = 682480904485452`
- At `pricedAt + 3d + 1`: `liability_lapsed=0`, `escrow_lapsed=0`, `lapsed_price = 682778132333103`,
  `lapse_step_wei_per_EVE = 297227847651`, `step_gain_wei = 38061834949730` (**0.00003806 ETH ≈ $0.0563 gross**)
- Negative controls: live offsets `(0,0)` and batch 24 unpriced/empty; non-whitelisted
  `AMM.enter` reverts (`nc_enter_success=0`); immediate EVE roundtrip loses
  `0.198839936630895491` WETH back on `0.2` WETH in (`-0.001160 ETH`); no-NAV-move lapse
  step is economically zero (`-7,681,802,311` wei/EVE rounding only); second cancel reverts.

## Preflight checks and abort conditions (`run.sh` / script)

1. `RPC_URL` missing or `cast chain-id != 1`.
2. Runtime codehash mismatch: EVE `0x4bfb986f...`, AMM `0x93f751ac...`, EVE/WETH pool
   `0x3691b45c...`, ExitQueue proxy `0x996bdc57...`; EIP-1967 implementation slot of
   ExitQueue != `0x05ad32e2deeec1acc6c5ea2648e797bad0fef846`, or implementation codehash
   != `0x94d1bb6062ca211bd496da5147d468abf56340913698616193d29f71c4cbe184`.
3. `ExitQueue.version() != "1.0.0"` (G1 fix / PR #60 deployed) or `paused()`.
4. `AMM.paused()` or `AMM.freeBalance() != 0` for stage `queue` (exit would settle
   immediately instead of queueing).
5. Stage `queue`: `EX68_WETH_IN` outside `(0, 1e18]`, `EX68_QUEUE_BPS` outside
   `(0,10000]`, pool has no EVE liquidity, or `requestedETH < AMM.minBatchExitETH()`.
6. Stage `cancel`: `EX68_BATCH_ID` missing, request processed/empty, or batch priced
   inside the 3-day window (`block.timestamp - pricedAt <= 259200`).
7. Stage `sell`: no EVE balance.
8. Broadcast only: `CONFIRM_BROADCAST != YES_BROADCAST_EX68`, missing `PRIVATE_KEY`,
   `ATTACKER_ADDRESS != derived sender`, `BROADCAST_RPC_URL` chain-id != 1, or sender ETH
   balance <= WETH_IN + 0.01 ETH gas buffer.

## Cross-chain funding / repatriation

Target chain is Ethereum mainnet = treasury chain (chain id 1). **ETH → chain route: none**
(native ETH; 0 bridge fee, instant, no minimum; gas token ETH already treasury). **Chain →
ETH route: none** — stage `sell` returns WETH and unwraps to native ETH; fee is Uniswap V3
0.3% + price impact on the shallow EVE/WETH pool (447.14 EVE / 0.597976 WETH), time <1 min,
min any. Fallback exit is AMM `exit`/queue at NAV (requires keeper processing and
`freeBalance`/withdrawal liquidity; not immediate today). If capital starts on another chain,
fallback is a native rollup bridge or Across/Stargate to Ethereum (not needed, not priced).
No CEX/KYC route verified.

## Rollback / failure plan

- `queue`: if WETH wrap/buy lands but approve/exit fails, hold EVE (sell via pool at a loss
  or hold); if `AMM.exit` lands, record `batchId` from receipt. Do not reuse the same
  address if retrying queue, or cancel the old request first. If batch is priced and
  processed by keepers within 3 days, you receive ETH at the fixed batch price;
  cancellation is not possible inside the 3-day window.
- `cancel`: after unpriced or `>pricedAt+3d`, `cancelRedemption(batchId)` returns exactly
  the escrowed EVE once; second cancel reverts (only gas lost). If a keeper processes your
  request first, cancel reverts; you receive the batch ETH price or claim via `AMM.claim`.
- `sell`: if the V3 swap reverts/minOut fails, hold EVE and retry with lower minOut on the
  same pool; if WETH unwrap fails, call `WETH.withdraw(balance)`. Worst-case loss: 0.2 ETH
  principal (worth ~$296 at live ETH) if EVE collapses/pool is drained, plus gas; at live
  state the immediate roundtrip already loses ~$1.72.
