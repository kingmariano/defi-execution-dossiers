# EX-68 — Everstrat `ExitQueue` v1.0.0 priced-batch 3-day lapse price step — Ethereum mainnet

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-22T01:06:35Z / Ethereum block **26,682,540** (chain ID 1)
**Dossier:** `extractables/conditional/EX-68-everstrat-exit-queue-lapse-price-step.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The G1 bug is real and still deployed: `ExitQueue` proxy `0x70E284502e99e150Fde1C07B4E8171ffc365423c`
(implementation `0x05Ad32E2dEeEc1acc6C5Ea2648e797bAd0feF846`) still reports version **1.0.0**
and `liveRedemptionOffsets()` still drops an in-window priced batch after
`MAX_BATCH_PROCESSING_TIME = 3 days`, producing a deterministic NAV/share-price step. At
fresh block **26,682,540** (ETH/USD `$1,479.4314`), however, there is **no live priced
batch** (`currentBatchId=24`, `liveScanFromBatchId=24`, offsets `(0,0)`, batch 24
unpriced/empty, AMM `freeBalance=0`), all recent batches 20–23 were priced on a ~24h
cadence and **processed ~5 minutes after pricing** (`RequestClosed=0`), and the conditional
step is dust: with 0.2 WETH of EVE and a modelled +10% ETH/USD NAV move, the fork-proven
step gain is **0.00003806 ETH = $0.0563 gross**, below an estimated ~1.05M actor gas
(`$0.1279`, net **−$0.0716**) and not realized because AMM exit liquidity is 0 and pool
spot (`$1.0782/EVE`) is ~3% above NAV (`$1.0473/EVE`). **NO-GO**: trigger is an
off-chain keeper failure (not permissionlessly manufacturable), conditional gross is
below gas, capital would lock >3 days, and the public EVE pool is thin/whitelist-gated
for `enter`.

## 1. Dossier re-derivation against live state

- **Chain / pinned block:** Ethereum mainnet, chain ID 1. Fresh pin **26,682,540**
  (`0xc13fd189a7853d9a585b15fe4f8305d84d52d4006ea9bb441b4bc3b0fdab6a2e`, timestamp
  `1797901595` = **2026-12-22T01:06:35Z**, baseFee `82,329,129` wei = `0.082329129 gwei`).
  Dossier pin **26,680,882** (timestamp `1797881675` = 2026-12-21T19:34:35Z, baseFee
  `122,688,130` wei). Liveness confirmed blocks 26,682,535–26,682,540
  (`evidence/liveness.json`).
- **Deployed addresses / bytecode (`evidence/code_hashes.json`, unchanged between
  26,680,882 and 26,682,540):**
  - ExitQueue proxy `0x70E284502e99e150Fde1C07B4E8171ffc365423c`: **130 B** proxy,
    codehash `0x996bdc579d39a1f514f7f7b639b3e4b52eded2fb777b4a883c91748f61500748`;
    EIP-1967 implementation slot (`0x3608…2bbc`) = `0x05ad32e2deeec1acc6c5ea2648e797bad0fef846`.
  - ExitQueue implementation `0x05Ad32E2dEeEc1acc6C5Ea2648e797bAd0feF846`: **7,116 B**,
    codehash `0x94d1bb6062ca211bd496da5147d468abf56340913698616193d29f71c4cbe184`;
    verified Etherscan source v0.8.30 (`evidence/ExitQueue_verified.sol`); `version() = "1.0.0"`.
  - AMM `0x42c618D9457BE7cb3b836F7FD3332E2800C48a8b`: **8,296 B**, codehash
    `0x93f751acafe2bc50491a2ce39be7b6fa4508c75177f68b527ceb78e53fdc1be6`.
  - StrategyManager proxy `0x94916ab93C669E7c734f844dB019Ce9449a3b5C9` (impl
    `0xfe8ce5B2437d78C3E96A87d9C875ED66570B7BE9`, v1.1.0, codehash `0xb8eb3171…`);
    Controller proxy `0x9097868dcbda5a630729015DE1ddeCd66d74052c` (impl
    `0xd4f4152a887253CFdD23d0289951176Ec13cd55D`, v1.1.0, codehash `0xef39a63c…`).
  - EVE token `0x8FE6A43672fCa70d41e112B8426387665fD061EC`: **2,615 B**, codehash
    `0x4bfb986fd151490ee9d2b4b16a9adfdb3b7a9d0ec1e05aba6ce4eba83b6fd279`.
  - EVE/WETH Uniswap V3 0.3% pool `0xf903C84644be2FEf2dff7D72972025B26526f0f4`:
    **22,142 B**, codehash `0x3691b45c8963b2a2b49e058b8b17653f162bd81b3753dc90900ea87d19732894`;
    `token0=EVE`, `token1=WETH`, `fee=3000`.
  - Whitelist `0x225B517a68A869020D99F51fFf0Ab43D47Ce3B48` (`disabled=false`); Registry
    `0x46AA1bd55c19be90d8767e0C22732A7DD31D993D`; QueueKeeperExecutor
    `0xb7D76E4334e9E23B6edFF77e0C05B07E938a090B` v`2.1.0-mimic` (minBatchAge=86400).
- **Exact bug path in deployed verified source (`ExitQueue.sol` v1.0.0 lines 113–124):**
  `liveRedemptionOffsets()` loops `id = liveScanFromBatchId .. currentBatchId-1`; for each
  batch with `totalTokensToBurn>0`, if `block.timestamp - batch.pricedAt >
  MAX_BATCH_PROCESSING_TIME (3 days)` it `continue`s (drops the batch). Otherwise it adds
  `tokens` to `escrowedSupply` and `tokens.convertAssets(batch.finalEvePrice)` to
  `liabilityETH`. `StrategyManager._totalNAVInETH()` subtracts `liabilityETH`;
  `AMM._liveSupply()` subtracts `escrowedSupply`, so
  `eveBasePriceInETH() = (NAV - L) / (S - E)` inside the window and `NAV / S` after lapse.
  `Controller.priceBatch()` is `KEEPER_ROLE` only and sets `finalEvePrice =
  AMM.eveBasePriceInETH()`; `processRequests` / `pullRequest` are also `KEEPER_ROLE`
  only; `cancelRedemption` is permissionless but only returns escrowed EVE after the
  request is unpriced or expired (`block.timestamp - pricedAt > 3 days`), and cannot
  create the price step. There is no attacker-triggerable state transition.
- **Live state reads (`evidence/live_state_26682540_raw.json`):**
  - ExitQueue: `version()="1.0.0"`, `currentBatchId()=24`, `liveScanFromBatchId()=24`,
    `liveRedemptionOffsets()=(0,0)`, `MAX_BATCH_PROCESSING_TIME=259,200`
    (3 days), `paused()=false`; `batchInfo(24)=(false,0,0,1797483923,0)` — unpriced and
    empty, created 2026-12-17T05:05:23Z. Batches 20–23: `canBeProcessed=true`,
    `totalTokensToBurn=0`, `unprocessedUsersCount=0` (all processed).
  - AMM: `eveBasePriceInETH()=707,879,242,573,819` (`0.0007078792 ETH/EVE` =
    **$1.0472588**), `evePremiumPriceInETH()=786,532,491,748,687` ($1.1636209),
    `freeBalance()=0`, `lockedForClaims()=0`, `minBatchExitETH()=1e15` (0.001 ETH),
    `connectorWeight()=0.9e18`, `paused()=false`.
  - StrategyManager: `totalNAVInETH()=7,745,959,215,556,493,543` wei (**7.745959 ETH**,
    TVL **$11,459.62**); `strategies()` = two addresses:
    `0xfbcC73fA67F50D38FB318991C6CAbD5A6f64014A` NAV `3,489,814,908,728,662,011` wei
    (depositWeight 47) and `0xE80bfd65A55855ead8Cb5f7040031426CB718Cc5` NAV
    `4,256,144,306,827,831,532` wei (weight 53); sum = total NAV exactly. Controller
    `version()="1.1.0"`.
  - EVE: `totalSupply()=10,942,486,726,115,193,888,328` (10,942.486726 EVE, unchanged);
    dead balance `0x…dEaD` = `1e18`; AMM balance 0.
  - EVE/WETH V3 pool: balances `447.138615398284613324 EVE` / `0.597976130550771053 WETH`;
    liquidity `108,146,872,023,411,201,425`; `slot0.sqrtPriceX96 = 2,138,852,217,974,155,895,300,317,226`,
    tick `-72,245`; implied spot `0.000728790 WETH/EVE` = **$1.0781948/EVE** (about
    **+2.95% above NAV base**).
  - Whitelist: `disabled()=false`; `isWhitelisted(0x…bEEF)=false`.
  - Chainlink ETH/USD at pin: answer `147,943,141,913` = **$1,479.43141913**.
  - Gate events (`evidence/exitqueue_events_26625000_26682540.json`): `BatchPriced` for
    batch 20 at block 26626235 (2026-12-14T04:50:23Z), 21 at 26633443
    (2026-12-15T04:55:23Z), 22 at 26640650 (2026-12-16T05:00:23Z), 23 at 26647854
    (2026-12-17T05:05:23Z) — ~86,700s (~24h05m) cadence. `RequestPulled` +
    `RedemptionProcessed` for batch 20 at 26626260 (04:55:23Z, **5 min** after pricing),
    batch 21 at 26633468 (05:00:23Z, 5 min), batch 22 at 26640675 (05:05:23Z, 5 min),
    batch 23 at 26647894 (05:13:35Z, ~8 min) and 26649870 (11:50:23Z, ~6.5h for second
    user). `RequestClosed=0` — no escape-hatch expiry/cancel in the window. Request sizes
    from `requestInfo`: 9.712532439447874651 / 9.669230607660492808 /
    9.644949064174253654 / 9.206423531723765807 EVE (tiny).
- **Still present / reachable?** The view-only lapse bug is present in deployed v1.0.0
  (PR #60 not deployed; version/impl/codehash unchanged). The **path to profit is not
  reachable at current state**: no live priced batch; no permissionless priceBatch/process;
  the only trigger is off-chain keeper failure; public EVE acquisition is thin and priced
  above NAV; whitelist blocks fresh `AMM.enter`.
- **Difference table (dossier vs live):**

| Item | Dossier claim (pin 26,680,882) | Live observation (pin 26,682,540) | Difference / finding |
|---|---:|---:|---|
| ExitQueue version / impl | 1.0.0 / `0x05Ad32E2…` | 1.0.0 / `0x05Ad32E2…`; impl codehash `0x94d1bb60…` | unchanged |
| batch state | current 24, scan 24, offsets (0,0), no live priced batch | identical: current 24, scan 24, offsets (0,0), batch24 unpriced/empty | unchanged; gate absent |
| EVE totalSupply | 10,942,486,726,115,193,888,328 | identical | unchanged |
| NAV `totalNAVInETH` | 7,747,051,347,922,992,901 wei | **7,745,959,215,556,493,543 wei** | −0.0001092 ETH (−0.0014%) drift |
| AMM base / premium | 707,979,049,171,152 / 786,643,387,967,947 | **707,879,242,573,819 / 786,532,491,748,687** | −0.0141% base drift |
| AMM freeBalance / locked | 0 / 0 | 0 / 0 | unchanged |
| Strategies | two (0xfbcC, 0xE80b) | two; NAVs 3,489,814,908,728,662,011 / 4,256,144,306,827,831,532; weights 47/53 | matches (weights now 47/53) |
| EVE/WETH pool | ~447.14 EVE / 0.597976 WETH | **447.138615398284613324 EVE / 0.597976130550771053 WETH**; spot $1.0782 vs NAV $1.0473 | unchanged; +3% premium |
| Whitelist | disabled=false | disabled=false; bEEF not whitelisted | unchanged |
| PoC step gain | 37,101,683,350,121 wei (~$0.055 @ $1478) | **38,061,834,949,730 wei = $0.0563 gross** @ $1479.4314; step 297,227,847,651 wei/EVE | +2.6% due live NAV drift |
| Keeper liveness | "automated keepers normally process within window" (not measured) | batches 20–23 priced ~24h, processed **~5 min** after pricing; `RequestClosed=0` | strengthens NO-GO: gate did not fire |
| Formula sign | wrote `Δ = P_lapse - P_in = E*(N1-N0)/(S*(S-E))` | correct is `E*(N0-N1)/(S*(S-E))`; magnitude correct | dossier sign error (PoC computes live positive step, so result unaffected) |
| ETH/USD reference | ~$1,478 in dossier text | $1,479.4314 live | +$1.43 |
| Conditional economics | "immediate net tiny/negative after gas" | $0.0563 gross − $0.1279 est gas = **−$0.0716**; immediate roundtrip −$1.716 | confirms NO-GO |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **Treasury chain = target chain = Ethereum mainnet (chain ID 1).** No cross-chain
  bridge is required for funding or repatriation.
- **ETH → target chain:** none; native ETH on Ethereum is both capital and gas token
  (fee $0, time instant, minimum any). Default route wraps 0.2 ETH = **$295.89**.
  Fallback if capital is on another chain: native rollup bridge / Across / Stargate to
  Ethereum (not needed, not priced; adds fee/time/bridge risk).
- **Target chain → ETH:** EVE → WETH via Uniswap V3 SwapRouter
  `0xE592427A0AEce92De3Edee1F18E0157C05861564` `exactInputSingle(fee=3000)` on pool
  `0xf903C84644be2FEf2dff7D72972025B26526f0f4`, then `WETH.withdraw` to native ETH. Fee
  0.3% + price impact; time <1 min; min any. At live state immediate 0.2 WETH →
  256.112172870303999232 EVE → 0.198839936630895491 WETH = **−0.0011600634 WETH
  (−$1.716)**. Fallback AMM `exit()` at NAV base price queues because `freeBalance()=0`;
  settlement requires keeper pricing + processing (>24h/keeper); minimum 0.001 ETH.
  No other EVE/WETH V3 fee pool (100/500/10000 → `0x0`) or Sushi V2 pair; CEX/OTC exit
  **UNVERIFIED**.
- **Gas-token acquisition:** native ETH already treasury; no swap/bridge. At pinned
  0.082329 gwei base fee, estimated actor gas ~1.05M = **$0.1279**; harness test gas
  3,841,999 = **$0.4679** (includes test setup/keeper action).
- **Net repatriated value:** conditional mark-to-NAV step `0.0000380618 ETH` = **$0.0563
  gross**; minus estimated actor gas $0.1279 = **−$0.0716**; not realized in ETH because
  pool price does not automatically reprice to NAV and AMM has no free payout balance.
  No bridge fee. Details in `evidence/funding_exit_routes.md` and
  `evidence/exit_and_bridge_checks.json`.

## 3. Private mempool / front-running

- **Ethereum mainnet EVM:** use **Flashbots Protect** `REDACTED`
  (default `BROADCAST_RPC_URL`) or **MEV Blocker** `https://rpc.mevblocker.io`; exact
  guarded command:
  `BROADCAST_RPC_URL=REDACTED CONFIRM_BROADCAST=YES_BROADCAST_EX68 ./run.sh --broadcast --stage queue`
  (then `cancel`/`sell` similarly). `eth_sendBundle` to `https://relay.flashbots.net` is
  the atomic-bundle alternative; queue/pricing/lapse/cancel are time-separated (>3 days if
  lapse) and cannot share one bundle.
- **Why private:** if a priced-batch lapse ever existed, the lapse second is deterministic
  from `pricedAt + 3 days + 1` and visible on-chain; any searcher could back-run/bundle
  the lapse or front-run the thin EVE/WETH swap; the pool has only `0.598 WETH` side, so a
  public order is trivially sandwichable. Private orderflow is mandatory; copycat can
  replicate the same EVE buy/cancel at the lapse second but does not create the keeper
  failure.
- **Copycat analysis:** searcher sees a pending `AMM.exit` or Uniswap V3 buy; reaction
  next block. The edge ($0.0563 gross) is far below a single sandwich/priority escalation;
  a copycat or keeper action erases it. The gate itself (electing not to process a priced
  batch for 3 days) is under keeper control, not attacker MEV.

## 4. Flashloan feasibility

- **Atomic flashloan of required asset (WETH/EVE): impossible.** The price step only
  occurs at `pricedAt + 3 days + 1`, and a batch must first be priced by a keeper after
  24h min age (unless empty batch `createdAt` is old). Any position held across the lapse
  must survive 3 days, so repayment cannot occur inside one transaction/block.
- **Provider/interface/fee math (if atomic, for completeness):** Aave V3
  `flashLoanSimple(WETH, 0.2e18)` 5 bps = `0.0001 WETH` ($0.148); Balancer V2 fee 0;
  Uniswap V3 0.3% pool flash of 0.2 WETH = `0.0006 WETH` ($0.888); V3 EVE flash fee 0.3%
  of 128 EVE ≈ 0.384 EVE worth ~$0.40. All unusable because temporal lock >3d.
- **Acquisition-only flashloan:** impossible — borrowed WETH converts to EVE and must be
  held (or queued) across the 3-day window; no same-tx unwind; no non-atomic 3-day flash
  loan.
- **LP/receipt token flashloan:** EVE/WETH V3 LP positions are NFTs, not ERC-20 flashloan
  receipts; no EVE receipt token or verified EVE lending market (Aave/Morpho/Euler not
  verified to list EVE). EVE itself is only in the V3 pool and holders; no flash lender of
  EVE verified.
- **Flashloan + collateralized loop:** no verified EVE collateral/debt market; AMM
  `enter` is whitelist-gated (`Whitelist.disabled()=false`), so looping via entry is not
  permissionless. No loop.
- **Non-atomic substitute:** own capital 0.2 WETH locked ≥3 days (conditional on keeper
  failure). Verdict **flashloan impossible/non-atomic**; `flashloan_feasible=false`, fee
  `$0`.

## 5. Minimum capital and loopability

- **All-in minimum for the conditional path:** 0.2 WETH = **$295.89** + estimated actor
  gas **$0.1279** = **$296.02**, fits the $500 budget (shortfall none; uses ~59%). At
  `EX68_WETH_IN` max guard 1 WETH = **$1,479.43** > $500; any larger size is
  capital-gated. Actual expected net is negative (−$0.0716); the immediate roundtrip loses
  $1.716.
- **Binding constraint:** keeper liveness gate (must leave a priced batch unprocessed >3d)
  + NAV move + public EVE pool depth (447 EVE / 0.598 WETH) and +3% pool premium over NAV;
  not capital. With `Whitelist.disabled()=false`, fresh `AMM.enter` is blocked; only DEX
  buy works.
- **Loopability:** **not loopable.** One lapse event per priced batch; normal keepers
  process the batch in ~5 min, so there is nothing to repeat. Even in a hypothetical lapse,
  the attacker's queued escape-hatch EVE can only be recovered once (second cancel
  reverts); the holder-only mark gain is consumed by gas. `loops = 0`. Decay: none
  positive; stop if batch is processed/cancelled, or step gain ≤ gas.

## 6. Maximum profit and siblings

- **Optimized size against live liquidity:** public EVE depth is tiny. Buying 0.2 WETH
  yields 256.112172870303999232 EVE; queuing half (128.056086435151999467 EVE) with a
  modelled +10% ETH/USD move (gross NAV +7.471290649011312650 vs 7.745959215556493543;
  −3.546%) gives:
  - in-window price `682,480,904,485,452`; lapsed price `682,778,132,333,103`;
  - `lapse_step = 297,227,847,651 wei/EVE`;
  - held EVE `128.056086435151999765`; `step_gain = 38,061,834,949,730 wei` =
    **0.0000380618 ETH = $0.0563 gross**;
  - minus estimated actor gas ~1.05M ($0.1279) = **−$0.0716**; using harness gas
    (3,841,999 = $0.4679) → −$0.4116.
  - Immediate 0.2 WETH roundtrip loses **$1.716** even before any 3-day wait.
  - Formula: `P_in=(N1−E·P0)/(S−E)`, `P_lapse=N1/S`,
    `P_lapse−P_in = E·(N0−N1)/(S·(S−E))`; relative step
    `≈ (E/(S−E))·|ΔN|/N0`. With a real live batch size of ~9.2–9.7 EVE (not 128), the
    relative step for a 3.5% NAV move is `9.2/10933*0.035 ≈ 2.9e-5` (0.0029%), and the
    held-EVE value gain is **~$0.008**, even smaller. A 1,000-EVE batch would step ~0.32%
    but requires a holder/large queued position not available from the 447-EVE pool.
- **Sibling / duplicate table:**

| Target | Chain | Address | TVL / liquidity at 26,682,540 | Est. extractable | Status / evidence |
|---|---|---|---:|---:|---|
| ExitQueue v1.0.0 (primary G1) | Ethereum | `0x70E28450…` / impl `0x05Ad32E2…` | protocol TVL 7.745959 ETH ($11,459.62); no live batch | $0 now; conditional step $0.0563 gross / −$0.0716 net | live bug, v1.0.0 unchanged; no trigger; fork-proven |
| Batch 24 (current) | Ethereum | ExitQueue batch 24 | 0 tokens, unpriced, createdAt 2026-12-17T05:05:23Z | $0 | empty; any request would queue; keeper can price immediately (minBatchAge passed) |
| Batches 20–23 (recent) | Ethereum | ExitQueue batches 20–23 | each ~9.21–9.71 EVE request | $0 | all priced ~24h cadence, processed ~5 min; RequestClosed 0; no lapse |
| EVE/WETH V3 0.3% pool | Ethereum | `0xf903C84644be2FEf2dff7D72972025B26526f0f4` | 447.1386 EVE / 0.597976 WETH; liquidity 108.1e18; spot $1.0782 vs NAV $1.0473 | $0 (exit venue; entry premium +3%) | only EVE market; no other V3 fee pools/Sushi pair; checked |
| Strategy 1 USDC/WETH 0.3% | Ethereum | `0xfbcC73fA67F50D38FB318991C6CAbD5A6f64014A` | NAV 3.489814908728662011 ETH; weight 47 | $0 | registered, live |
| Strategy 2 WETH/USDT 0.3% | Ethereum | `0xE80bfd65A55855ead8Cb5f7040031426CB718Cc5` | NAV 4.256144306827831532 ETH; weight 53 | $0 | registered, live |
| Related G2 (`UniCLStrat.navInETH` gross) | Ethereum | strategies above | NAV gross of exit cost (PR #59 not deployed) | not independently profitable / UNVERIFIED | related open finding; dossier says not primary; not re-exploited |
| Retired v1 / UNI strategies | Ethereum | v1 addresses in dossier/docs | residual NAV ~0 / dust (63.48e9 wei on 0x63B…) | $0 | force-removed / no CONVERTER role; no path |
| Whitelist / `AMM.enter` | Ethereum | `0x225B517a…` / AMM | disabled=false; attacker not whitelisted | $0 | enter reverts for non-whitelisted; invite path unverified; DEX is only public acquisition |
| Cross-chain / other deployments / EX overlap | — | testnet only; EX-01..EX-83 | — | $0 | no value-bearing cross-chain deployment found; only EX-68 covers Everstrat |

- **What caps total:** (1) keeper liveness — no priced unprocessed batch; (2) NAV move is
  exogenous; (3) public EVE pool depth 447 EVE/0.598 WETH and ~3% premium; (4) whitelist
  blocks `enter`; (5) AMM `freeBalance=0` and no immediate exit, so the step is
  mark-to-NAV only; (6) gas > conditional step.

## 7. Timing, locks and maturity

- **Gate:** a priced batch with `E>0` must remain unprocessed for `> MAX_BATCH_PROCESSING_TIME
  (259,200 s = 3 days)` after `pricedAt`, while NAV moves. `priceBatch` and
  `processRequests` are `KEEPER_ROLE` only (`Controller` / allowlisted Mimic caller via
  QueueKeeperExecutor); the attacker has no role and cannot force keeper downtime,
  manufacture `priceBatch`, or prevent processing. `cancelRedemption` is permissionless
  but cannot create the step. Cannot be manufactured by public capital.
- **Next on-chain event:** current batch 24 is empty and was created
  2026-12-17T05:05:23Z; `minBatchAge=86,400s` has long elapsed, so if a request is pushed
  the keeper could price it at the next upkeep immediately (no 24h wait), then normally
  process it in ~5 min. Observed keeper cadence: `BatchPriced` daily at ~05:00 UTC
  (Dec 14–17); `RequestPulled` + `RedemptionProcessed` 5–8 min after pricing; no
  `RequestClosed`.
- **Locks >24h (conditional):** if the keeper fails and a batch is priced, funds/EVE are
  locked **at least 3 days** until `pricedAt + 3 days + 1` (escape hatch `cancelRedemption`
  after expiry). At live state there is **no live priced batch**, so there is no fixed
  maturity date; `maturity_days = 3.0`, `maturity_date` is conditional/undefined
  (`"Conditional: pricedAt + 3d + 1s after keeper priceBatch; no live priced batch at pin"`).
  Ways to shorten: none (cannot cancel inside priced 3-day window; no secondary receipt
  market; no borrow against pending request verified).
- **Dated calendar (conditional, UTC; baseline T0 = 2026-12-22T01:06:35Z):**
  - **T0:** preflight/verify no live batch, version 1.0.0, freeBalance 0, pool depth;
    if attempting conditional path, buy EVE via V3 and `AMM.exit` to queue into batch 24
    (stage queue).
  - **T0 + ~minutes–hours (keeper):** `QueueKeeperExecutor.perform(PriceBatch)` via
    allowlisted Mimic caller calls `Controller.priceBatch()` (possible immediately because
    batch24.createdAt is old; minBatchAge already met). Normal `ProcessRequests` follows
    in ~5 min → request paid/closed, **no lapse**.
  - **T0 + 3 days + 1s (only if keeper fails to process):** `liveRedemptionOffsets` drops
    to `(0,0)`; price steps from `P_in` to `P_lapse`; call `cancelRedemption(batchId)` to
    recover escrowed EVE; optionally sell EVE via V3; repatriate ETH same day.
  - **Realized observed cycle:** batches 20–23 priced Dec 14–17 ~04:50–05:05Z, processed
    5–8 min later; no lapse occurred. Stop/abort if batch processed, version upgraded,
    or expected net ≤ gas (always at current state).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: ExitQueue upgrade/PR60 or pause deployed before execution; AMM pause | L | M | Preflight checks proxy impl slot/codehash `0x94d1bb60…`, version `1.0.0`, paused=false both contracts; abort if changed | Timelock 48h; admin governance can still upgrade |
| Smart contract/oracle: NAV/ETH-USD move or Chainlink staleness; G2 gross NAV distortion | M | M | Fork checks; NAV formula recomputed live; no oracle control by attacker; G2 related finding unverified | NAV move exogenous; ETH/USD +10% only gives −3.55% NAV and $0.056 step |
| Market: EVE pool depth only 447 EVE/0.598 WETH, spot 3% above NAV; price impact/slippage | H (for meaningful size) | H | Cap at 0.2 WETH; live minOut; fork roundtrip measured loss $1.716; cannot acquire large EVE economically | Larger size needs holder inventory or deeper pool (not present) |
| Execution: gas > step gain; RPC/nonce failure; key handling | H (gas > $0.056) | M | Preflight basefee print; dry-run/fork-sim; chain-id/codehash gates; private RPC; never store key | Even ~1.05M gas ($0.128) > step $0.056; failed tx loses gas |
| MEV/front-running: deterministic lapse second; sandwich thin EVE/WETH pool; copycat | M | H (relative to dust edge) | Flashbots Protect / MEV Blocker / private bundle; no public mempool; check state at lapse | Keeper/other searcher could act same second; edge below priority cost |
| Bridge: none (Ethereum→Ethereum) | L | L | No bridge in base path; native ETH gas; fallback bridge only if capital elsewhere | None in base path |
| Regulatory/legal: protocol access characterization, jurisdiction/sanctions | L | M | Public permissionless view/queue; no KYC on DEX; dust value; user confirms jurisdiction | Legal risk dominates material value; not legal advice |
| Counterparty: keeper liveness/stoppage required for trigger; whitelist admin invite; 48h timelock admin | H (gate requires failure) | H (no trigger) | Cannot manufacture; monitor `BatchPriced`/`RequestPulled`/`RequestClosed`; only act if a live priced batch ages >3d | Off-chain keeper can process before expiry; whitelist false blocks enter; admin can upgrade |
| Timing/realization: mark-to-NAV step not realizable in ETH (AMM freeBalance 0, exit queues; pool doesn't track NAV) | H | H | Fork demonstrates mark gain only; no claim of realized profit; require AMM freeBalance/liquidity or external buyer before attempting | Even conditional gain is paper-only / requires keeper settlement |

- **Worst-case loss:** conditional path 0.2 WETH principal = **$295.89** + gas
  **$0.128** = **$296.02** if EVE price collapses/pool drains or request stuck; immediate
  roundtrip already loses **$1.716**; max guard 1 WETH risks **$1,479.55** (> $500 budget).
  At current state **do not execute**: loss is gas only ($0.093–$0.128 for a revert/no-op)
  or zero if doing nothing. No bridge or flashloan fee.

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`,
  `broadcast/script/Ex68Everstrat.s.sol`, `broadcast/test/Ex68EverstratFork.t.sol`,
  `broadcast/foundry.toml`, `broadcast/unsigned_tx.json`, `broadcast/calldata.txt`.
  No vendored libraries; no secrets.
- **Exact commands (from `broadcast/`, env names only):**
  - Dry-run queue (no key): `export RPC_URL="<full-ethereum-mainnet-rpc>"; export ATTACKER_ADDRESS="<address>"; ./run.sh --dry-run --stage queue`
  - Fork sim at block 26,682,540: `./run.sh --fork-sim` (archive RPC needed)
  - Cancel/sell dry-run: `export EX68_BATCH_ID="<id>"; ./run.sh --dry-run --stage cancel` (skips if no request); `./run.sh --dry-run --stage sell` (skips if no EVE)
  - Broadcast queue: `export PRIVATE_KEY="<key-in-env>"; export CONFIRM_BROADCAST="YES_BROADCAST_EX68"; export BROADCAST_RPC_URL="REDACTED"; ./run.sh --broadcast --stage queue`
  - Broadcast cancel/sell similarly with `--stage cancel` / `--stage sell`; `./submit.sh --stage queue|cancel|sell` requires confirm env.
- **Preflight checks / abort conditions:** chain ID 1; codehash checks EVE `0x4bfb986f…`,
  AMM `0x93f751ac…`, pool `0x3691b45c…`, proxy `0x996bdc57…`; EIP-1967 impl slot must be
  `0x05ad32e2deeec1acc6c5ea2648e797bad0fef846` with codehash `0x94d1bb60…`;
  `ExitQueue.version()=="1.0.0"`; ExitQueue/AMM not paused; queue requires
  `AMM.freeBalance()==0`, `EX68_WETH_IN` in `(0,1e18]`, queueBps in `(0,10000]`, pool
  liquidity/EVE, `requestedETH>=minBatchExitETH`; cancel requires `EX68_BATCH_ID`, request
  processed=false/tokens>0, batch unpriced or `block.timestamp - pricedAt > 259200`; sell
  requires EVE>0; broadcast requires confirm env, key, sender match, private RPC chain 1,
  sender balance > WETH_IN + 0.01 ETH buffer. Full list in `broadcast/README.md`.
- **Expected output:** preflight prints version 1.0.0, impl, batch 24 unpriced/empty,
  offsets (0,0), AMM base $1.0472/EVE, TVL $11,459.62, pool spot $1.0782/EVE, NAV/gate
  warning NO-GO; forge dry-run plans 5 queue txs (WETH deposit 0.2 ETH, approve, V3 buy,
  EVE approve AMM, `AMM.exit(requestedETH≈0.09065 ETH)`) and stops before broadcast; fork
  sim 2/2 PASS with `step_gain_wei=38061834949730`, negative controls in
  `evidence/fork_test.log`.
- **Simulation/fork evidence:** `evidence/fork_test.log` at block 26,682,540:
  G1 repro PASS (EVE bought 256.112172870303999232; queued 128.056086435151999467;
  liability 90,648,245,472,682,894 wei; escrow equal; +10% ETH/USD; lapse offsets 0;
  step 297,227,847,651 wei/EVE; gain 38,061,834,949,730 wei; cancel recovers EVE) and
  negative controls PASS (live offsets 0/batch 24 empty; non-whitelisted enter reverts;
  immediate roundtrip returns 198,839,936,630,895,491 WETH on 0.2 WETH; no-NAV-move step
  ~0 rounding −7,681,802,311 wei/EVE; second cancel reverts).
  `evidence/broadcast_dryrun_preflight.log`, `evidence/calculations.json`.
- **Private-mempool submission:** command above with `BROADCAST_RPC_URL=REDACTED`
  (alt `https://rpc.mevblocker.io`; bundle `eth_sendBundle` to `https://relay.flashbots.net`).
  Never use public mempool.
- **Rollback/exit plan:** if queue buy lands but approve/exit fails, hold EVE and sell via
  V3 (loss ~$1.72 at 0.2 WETH) or retry; if `AMM.exit` lands, record `batchId`; if keeper
  processes within 3 days, you receive fixed-price ETH (claim via `AMM.claim`), no cancel;
  if batch expires >3d, `cancelRedemption(batchId)` returns EVE exactly once then sell;
  if sell minOut reverts, hold EVE/retry; if WETH unwrap fails, call `WETH.withdraw(balance)`.
  Failed tx loses only gas. Approvals max to Router/AMM can be revoked.

## 10. Verdict and reasoning

**NO-GO · `no_go` · HIGH confidence.** Decisive numbers at block **26,682,540**:
- Deployed G1 bug still live (`ExitQueue` v1.0.0, impl codehash `0x94d1bb60…`), but
  **no live priced batch**: `currentBatchId=24`, `liveScan=24`, offsets `(0,0)`, batch 24
  `(canBeProcessed=false, tokens=0, pricedAt=0)`, AMM `freeBalance=0`.
- Trigger is off-chain keeper failure only; `priceBatch`/`processRequests` are
  `KEEPER_ROLE` only and not permissionlessly manufacturable. Batches 20–23 were priced
  ~24h apart and processed **~5 min after pricing**; `RequestClosed=0`.
- Conditional best-case step at current public liquidity: buy 0.2 WETH = 256.112 EVE;
  modelled +10% ETH/USD (NAV −3.55%) → step gain **0.0000380618 ETH = $0.0563 gross**,
  net **−$0.0716** after ~1.05M gas ($0.1279), not realized (AMM freeBalance 0 / pool
  spot doesn't track NAV); immediate roundtrip loses **$1.716**.
- TVL `7.745959 ETH` ($11,459.62); EVE pool only 447.14 EVE / 0.598 WETH; EVE base
  $1.0473 vs pool spot $1.0782 (+3.0%); whitelist `disabled=false` blocks `enter`;
  3-day lock if gate ever fires; flashloan impossible; no loop.
- **Dossier accuracy:** mechanism, code version/addresses/state, batch absence and tiny
  PoC economics are correct (live step gain $0.0563 vs dossier ~$0.055). Errors: formula
  sign in write-up (`Δ = E*(N0−N1)/(S(S−E))`, not `E*(N1−N0)`), and it did not measure
  keeper processing latency (we show ~5 min) or note that batch 24's `createdAt` is old so
  a new request could be priced immediately. Dossier's conditional classification was
  right, but it is below economic viability even if the gate fired.
- **Decisive blocker:** no permissionless trigger (keeper processes in minutes) + even
  conditional gross $0.0563 below gas and not realizable → NO-GO.
- **What flips to GO:** a live priced batch with `E>0` observed remaining unprocessed
  approaching `pricedAt+3 days` (keeper outage) AND an EVE holder/queue large enough that
  `E·|ΔNAV|` step > gas+exit costs (e.g. E~1,000+ EVE requires holder inventory or much
  deeper pool), AND `AMM.freeBalance()`/exit liquidity or an external buyer to realize the
  step; or PR #60 still not deployed while those conditions hold (likely
  `triggerable_conditional`/`maturity_gated`, not executable now). A larger EVE pool/CEX
  and whitelist opening would also raise feasibility.
- **Residual caveats for parent:** related G2 (`UniCLStrat.navInETH` gross valuation) not
  independently exploited; retail CEX EVE exit UNVERIFIED; exact realized step not
  fork-realized (mark-to-NAV only); harness gas 3,841,999 vs estimated actor 1.05M; no
  secrets/broadcast; complete dry-run + fork-tested package included even though NO-GO.

## 11. Evidence index

| File | Contents / block |
|---|---|
| `evidence/block_26682540.json` | raw Ethereum header at pin (hash, timestamp 2026-12-22T01:06:35Z, baseFee 82,329,129 wei) |
| `evidence/block_26680882.json` | raw Ethereum header at dossier pin (2026-12-21T19:34:35Z) |
| `evidence/live_state_26682540_raw.json` | raw RPC reads at 26,682,540: ExitQueue/AMM/SM/EVE/pool/whitelist/registry, batchInfo/unprocessed, proxy slots, Chainlink, codes/liveness, strategy weights |
| `evidence/liveness.json` | chain ID 1 and blocks 26,682,535–26,682,540 progression |
| `evidence/code_hashes.json` | code sizes/keccak at 26,680,882 and 26,682,540 (all unchanged; impl comparison) |
| `evidence/ExitQueue_verified.sol`, `AMM_verified.sol`, `StrategyManager_verified.sol`, `Controller_verified.sol`, `QueueKeeperExecutor_verified.sol` + source_meta/standard_input | verified deployed sources/metadata (ExitQueue v1.0.0, etc.) |
| `evidence/exitqueue_events_26625000_26682540.json` | raw `BatchPriced`/`RequestPushed`/`RequestPulled`/`RequestClosed`/`RedemptionQueued`/`RedemptionProcessed` logs; batches 20–23 timing |
| `evidence/pool_venues_26682540.json` | EVE/WETH V2/V3 fee pools check (only V3 fee3000 pool exists) |
| `evidence/calculations.json` | exact NAV/price/step math, gate events, PoC numbers, gas/net, dossier differences |
| `evidence/fork_test.log`, `evidence/fork_test_source.sol` | Foundry fork at 26,682,540: G1 lapse repro + negative controls; 2/2 PASS |
| `evidence/broadcast_dryrun_preflight.log` | `run.sh --dry-run --stage queue` preflight + forge simulation (no key/broadcast) |
| `evidence/exit_and_bridge_checks.json`, `evidence/funding_exit_routes.md` | ETH→chain/chain→ETH routes, fees, time, minimum, fallbacks, gas token, net |
| `evidence/UNVERIFIED.md` | exact blockers: off-chain keeper future, realized step, oracle move, whitelist invite, G2, CEX/cross-chain, exact gas |

**UNVERIFIED blockers:** (1) future off-chain keeper downtime/trigger (not on-chain
deterministic and not manufacturable); (2) realized ETH value of the lapse step (fork
computes mark-to-NAV only; AMM freeBalance 0/pool doesn't track NAV); (3) exogenous
oracle/NAV move realization; (4) whitelist invite path; (5) related G2 profitability;
(6) CEX/OTC EVE exit and cross-chain deployments; (7) exact per-tx priority fee/gas.
All decisive claims (deployed v1.0.0 code/slot, live state/no batch, keeper event timing,
fork G1 step/negative controls, pool depth/quote, NAV/price) are verified at block
26,682,540.
