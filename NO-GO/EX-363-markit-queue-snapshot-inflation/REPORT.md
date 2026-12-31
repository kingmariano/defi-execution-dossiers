# EX-363 — MarkIt — Base

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T03:59:24Z (Base block 77063942, hash `0xe47e650af716ef7ef9da8e3627599883fed5586ed6513ad16928103f424c1709`)
**Dossier:** `extractables/conditional/EX-363-markit-queue-snapshot-inflation.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The LpVault accounting bug is real and still live at a fresh Base pin: `requestWithdrawal()` burns shares and snapshots `currentNAV()/totalShares` without deducting queued liabilities, so sequential requests inflate the attacker's claim. At block **77063942** the state is byte-for-byte unchanged from dossier pin 76444485: `queueHead=8`, `withdrawalQueueLength=9`, `currentNAV=4,409,891,163` micro-USDC, req #8 owes **4,035.009580 USDC**, remaining LP residual NAV is **374.881583 USDC**, and stale market `0x7eE7...` is still `Open` (`state=2`) with `4,407.333959 USDC`.

However the **only** way to release that capital is for the vault owner EOA `0x3161B79244ca5E128EbfaAE7F4a0B56D35900884` to call `LpVault.resolveAndCollect(0x7eE7..., outcome)`. `MarketEngine.resolve()` is `onlyOwner`, `collect()` reverts while state=2, and `processQueue()` remains blocked at req8. Attacker negative controls confirm neither `resolveAndCollect` nor market `resolve` can be called by an unprivileged account. The owner has not acted (nonce 2790 at both pins; no tx in the fresh interval). Therefore there is **no permissionless/atomic path**; expected net now is **$0**. If the owner ever triggers, the fork-verified maximum profit is **374.881583 USDC gross (~$367.75 net of bridge/gas)**, requiring ~2,000-2,221 USDC for full capture (or ~$220 USDC for >$5 net with 49 sequential requests), locked ≥4 days. **NO-GO — requires a privileged role we do not have.**

## 1. Dossier re-derivation against live state

- **Target contracts (Base mainnet, chain id 8453):**
  - LpVault `0x86F5f2753dAB9a97CCAE9b6F4480eE07cad257d6`, 9,802 bytes, runtime keccak `0xde912105239f344354840896f56e44779d685ffa5456de1935d9b29a83cbd933` (same at both pins).
  - MarketFactory `0xB86d5c873daaD15817b424f6d55d7641DAbb00E9`, 21,776 B, keccak `0x2a9ba6a09e557205b6601c4f2c936c7b7aa56751d69707a52b791758eab665de`.
  - Stale MarketEngine `0x7eE717a18900f7785a81BA7b65Ab0B8e3850292F`, 11,413 B, keccak `0xb67a7bc5d1cba1d9767a714f1d2556d99ab896026bf8cbc2f33e8a1355b623b6`; owner = LpVault; `state=2 (Open)`, `outcome=0`, `yesLiability=0`, `noLiability=0`, `engineUsdc=4,407,333,959`, `resolveTime=1,790,528,700` (2026-09-27, long past), `bettingCloseTime` past.
  - USDC `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913` (6 decimals); vault USDC balance 2,557,204 micro.
- **Fresh pin:** Block 77063942 (hash `0xe47e...c1709`, timestamp 2026-12-30T03:59:24Z). Dossier pin was 76444485 (hash `0xb607...df68`, timestamp 1798479272 = 2026-12-28T17:34:32Z).
- **Live state read (raw JSON in `evidence/live_state.json`, `evidence/raw_rpc.json`):**
  - `vault.owner() = 0x3161b79244ca5e128ebfaae7f4a0b56d35900884`; `vault.usdc()` USDC; `factory.owner()` vault; `factory.marketCount()` 980; owner EOA nonce 2790 at both pins.
  - `totalShares = 1,809,641,140,840,326,057,072`; `float = 2,557,204`; `totalDeployed = 4,407,333,959`; `currentNAV = 4,409,891,163`; `sharePrice = 2,436,887,106,220,529,594` wei (2.436887 USDC/share); `queueHead = 8`; `withdrawalQueueLength = 9`; `minHoldingPeriod = 345,600` s (4 days); `activeMarketCount = 1`; `activeMarkets(0) = 0x7ee717a18900f7785a81ba7b65ab0b8e3850292f`.
  - Queue #8: user `0x4c1ac315d2a33e503e1a56003894033038f9ac0c`, shares `19,118,999,999,999,998,164,992`, requestedAt 1,797,175,833, navPerShareAtRequest `211,047,103,979,472,792` (0.211047), unfulfilled; owed = floor(shares*nav/1e18/1e12) = **4,035,009,580 micro-USDC**; pendingMarkets = 7 markets including the stale market `0x7eE7...`.
- **Bug path in deployed verified source (`LpVault.sol`):** `requestWithdrawal()` computes `navPerShare = currentNAV().toWad()*WAD/totalShares`, then decrements `totalShares` and stores `navPerShareAtRequest`; `currentNAV() = float + totalDeployed` never subtracts queued withdrawal obligations. Thus each sequential request is priced on a higher per-share NAV. `_processQueue()` pays `min(shares.wadMul(navPerShareAtRequest).fromWad(), float)`, marks fulfilled even when partial, and is blocked by `_allMarketsCollected()` while the stale market remains active.
- **Re-derived on fresh fork (evidence `fork_fresh.log`):** `test_pinnedState_at77063942` PASS; `test_ownerTriggerAndAttackerCannotResolveOrSkipQueue` PASS (attacker `resolveAndCollect` and market `resolve` revert; attacker `processQueue` leaves `queueHead=8`); `test_exploit_queueSnapshotInflation_drainsRemainingLPs` PASS: X=2,500 USDC deposit, 5 sequential requests owe 2,965.911600 USDC; after owner `vm.prank(owner)` `resolveAndCollect(STUCK,1)`, req8 is paid 4,035.009580 and attacker receives 2,874.881583 USDC = **374.881583 USDC profit**, vault float 0, NAV 0, remaining 1,809.641...e18 shares backed by 0. Fuzz `testFuzz_queueClaimInflation` 1,000 runs PASS (`fork_fresh_fuzz.log`).
- **Dossier vs live reconciliation:**

| Item | Dossier claim (block 76444485) | Live observation (block 77063942) | Difference |
|---|---|---|---|
| Queue/NAV/shares | head 8, len 9, NAV 4,409,891,163, totalShares 1.809641e21, sharePrice 2.436887e18 | identical | none |
| Stale market | state 2, resolveTime 1,790,528,700, engineUsdc 4,407,333,959, liabilities 0 | identical | none |
| Req #8 owed | 4,035,009,580 micro | 4,035,009,580 micro | none |
| Residual LP NAV | 374.881583 USDC | 374.881583 USDC | none |
| Owner nonce | active through 2026-12-23 | 2790 at 76444485 and 77063942 | no owner tx in interval |
| Profit at X=2500,k=5 | 374.881583 USDC | fork PASS exactly 374,881,583 micro | consistent |
| Minimum capital | not computed; example X=2500 (dossier) | X=237.28 (k=5) or 213.90 (k=49) for $5 gross; full capture X=2,220.84 (k=5) / 1,963.71 (k=49) | we add smaller-size curve; dossier example is not capital-minimal |
| Contract code | verified source, hash `0xde9121...` | code size/hash identical | none |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Base (funding):** Primary: Relay (`https://api.relay.link/quote`, live 2026-12-30): 2,500 USDC Ethereum→Base USDC returns 2,499.729255 USDC (impact $0.2707, ~1 s; source gas 0.000155 ETH ≈ $0.243 in the quote). For a $220 partial position: 220 USDC → 219.957255 USDC (impact $0.043, ~1 s). Alternative: canonical Base bridge / Circle CCTP (Base domain 6 / Ethereum domain 0) — CCTP V2 burn on Ethereum supports Base; official bridge withdrawal takes ~7-day challenge period, so Relay is preferred for small trading capital. If funding in ETH rather than USDC, Relay ETH→Base ETH quotes 0.001 ETH→0.000986 ETH (1.39% on a tiny test; larger size ~0.2-0.3%).
- **Base → Ethereum (repatriation):** Relay live quote for 2,500 USDC Base→Ethereum ETH: 1.616380 ETH at ETH=$1,541.75 (~$2,492.1), impact **$6.813 (0.27%)**, ~4 s. Converting USDC to USDC on Ethereum first is cheaper: 2,500 USDC Base→Ethereum USDC outputs 2,499.582003 (impact $0.418, ~4 s), then swap to ETH; or keep USDC if treasury allows. Gas on Base is negligible: gas price 6,000,401 wei (0.006 gwei), base fee 5,000,000 wei; six attacker txs ≈0.7M gas ≈$0.006 L2 plus ~$0.02 L1 data fee. Worst-case loss if the bridge stalls is the bridged amount; fallback CEX or official Base bridge (7-day exit).
- Net repatriated value if trigger occurs at max size: 374.881583 gross − ~$7.08 round-trip bridge (USDC Ethereum→Base $0.27 + Base USDC→Ethereum ETH $6.81) − ~$0.05 gas = **~$367.75**. This is a conditional maximum only.

## 3. Private mempool / front-running

- Base is an Optimism-stack L2 with a centralized sequencer and no canonical Flashbots Protect/MEV Blocker endpoint like Ethereum mainnet; public RPC submissions are ordered by the sequencer first-come-first-served. Private/ordering-aware submission would require a private RPC (bloXroute Base endpoint or a direct sequencer/own-node route) and is not needed for this NO-GO. For any future re-audit, keep transactions atomic and avoid public mempool leakage.
- Copycat analysis: `deposit` and `requestWithdrawal` are bound to `msg.sender`; vault shares are internal accounting (not transferable), and queued requests belong to the caller, so a copycat cannot steal the attacker's shares or requests. However the primary payout requires the owner's `resolveAndCollect`; a copycat observing that owner tx could front-run the secondary `placeBet` path in the stale CloseOnly market, but only if the owner acts and the outcome is predictable. The primary `_processQueue` payout is FIFO and the attacker's requests sit behind req #8; owner trigger front-running cannot skip req8.
- Worst-case ordering loss for the primary path is gas only (~$0.05), but only after the owner trigger exists, which it does not.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (USDC) — tested live at pin 77063942:**
   - **Aave V3 Pool Base** `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5` (1,933 B code), `FLASHLOAN_PREMIUM_TOTAL()=5` bps; USDC reserve liquidity in aBasUSDC `0x4e65fE4DbA92790696d040ac24Aa414708F5c0AB` = **21,076,212.838459 USDC** (pool contract itself holds 123.47 USDC). 2,500 USDC flashloan fee = **1.25 USDC**. Cannot be repaid in same tx: deposit -> `requestWithdrawal` requires `block.timestamp >= depositTimestamp + 345,600`; a single transaction cannot advance `block.timestamp` by 4 days, and shares cannot be cancelled/redeemed.
   - **Balancer V2 Vault Base** `0xBA12222222228d8Ba445958a75a0704d566BF2C8` (24,512 B), USDC balance **52,260.864887 USDC**, no protocol flashloan fee; same 4-day lock blocks atomic repayment.
   - **Morpho Blue Base** `0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb` (15,623 B), USDC balance **181,049,199.640971 USDC**, fee 0; same time-lock block.
   - **Uniswap V3 USDC/WETH 500** `0xd0b53D9277642d899DF5C87A3966A349A798F224` USDC balance **1,048,244.611441 USDC** (fee 0.05% = 1.25 USDC on 2,500); 100/3000/10000 pools also have liquidity; flash swap also must repay in same tx -> impossible.
2. **Acquisition-only flashloan:** borrow 2,500 USDC, deposit to vault to mint shares, then repay from exit proceeds in same tx. Impossible: the only exit is `requestWithdrawal` after 4-day holding period and queue payout after an owner-only resolve; there is no same-tx redemption, cancel, or transferable share market. Would default on the flashloan.
3. **LP/receipt/PT token flashloan:** LpVault shares are internal `mapping(address=>uint256)` accounting with no ERC20/ERC4626/transfer function; there is no LP receipt token, PT/YT, or AMM market for vault shares. Not applicable / no asset exists to flashloan.
4. **Flashloan + collateralized loop:** no lending market accepts vault shares or the queued claim as collateral; no oracle/loan market exists; additionally deposit locks principal and queue payout is owner-dependent. Impossible.
5. **Cross-chain / non-atomic variant:** single-chain Base (8453), no bridge involved in the bug. Atomicity impossible due 4-day `minHoldingPeriod`; best non-atomic funding is own USDC (or CEX/bridge funded) held across the lock. No lender can remove the time gate.
6. **Final determination:** **impossible** for atomic/acquisition flashloans; working capital is non-trivial (minimum ~$220 USDC for >$5 net; ~$1,964-2,221 USDC to capture full residual; >$500 for max). Even if a flashloan could bypass time, the owner gate remains the decisive blocker. Recorded `flashloan_feasible=false`, `flashloan_provider` with live balances/fee proof, `flashloan_fee_usd=0` (no atomic loan feasible).

## 5. Minimum capital and loopability

- **All-in minimum capital (if a trigger existed):** cash X deposited plus Base gas/bridge. Exact contract arithmetic:
  - `shares = floor(X * totalShares / NAV)` (deposit uses pre-deposit NAV N0=4,409,891,163 micro).
  - Each sequential request snapshots `(N0+X)*1e12*1e18 / totalShares_remaining`, then burns shares; owed sums. For X=2,500 USDC and k=5, exact snaps/owed are in `evidence/calculations.json`: shares 1,025,898,981,376,020,672,254; requests owe 499,999,999 + 539,002,222 + 584,603,926 + 638,634,951 + 703,670,502 = **2,965,911,600 micro**, exceeding deposit by 465.9116 USDC. Available after req8 = 374.881583 + 2,500 = 2,874.881583; attacker receives all of it -> **profit 374.881583 USDC**.
  - At smaller size: k=5 min X for $5 gross = **237.284391 USDC**; k=49 (single processQueue covers req8 + 49 attacker entries = 50 iterations) min X = **213.904093 USDC**. Round-trip bridge (~$0.28 at $220) and ~$0.05 gas require ~**$220 USDC** all-in for >$5 net. This fits the $500 budget. Full capture of residual requires X ≥ **2,220.836234 USDC** (k=5) or **1,963.712684 USDC** (k=49), i.e., >$500 -> capital-gated if trigger existed.
- **Loopability:** non-loopable. One payout drains the vault: float 0, currentNAV 0, remaining shares backed by 0; no second queue residual. After settlement the only residual is the 697 micro dust elsewhere; no repeat. Lock: 4-day `minHoldingPeriod` plus indefinite owner-trigger wait; no cancelWithdrawal.

## 6. Maximum profit and siblings

- **Maximum at current state:** bounded by residual LP NAV = `currentNAV − req8_owed = 4,409,891,163 − 4,035,009,580 = 374,881,583 micro-USDC` = **374.881583 USDC gross**. Net if owner triggers at max size = 374.881583 − 7.08 (Relay round-trip, live quotes) − 0.05 gas ≈ **367.75 USDC**. If a smaller X is used, profit = X²/(2*N0) approximately (discrete exact table in `evidence/calculations.json`), capped at 374.881583.
- **Cap:** residual NAV after req8, not the 4,407.33 in the stale market (that pays req8 first). Additional value could come from future depositors at the inflated share price, but none occurred between pins (totalShares unchanged) and cannot be relied on.
- **Siblings / duplicates:**

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| LpVault (primary) | Base | `0x86F5...57d6` | NAV 4,409.89 USDC; residual 374.88 USDC | 374.88 gross (owner-gated) | bug live; owner-only trigger missing | live_state, fork_fresh.log |
| Stale MarketEngine | Base | `0x7eE7...292F` | 4,407.33 USDC | 0 direct (pays req8) | state Open, resolve onlyOwner | live_state |
| Factory markets 0..979 | Base | `0xB86d...00E9` | 980 markets; only 1 active | 0 | 979 resolved/inactive; no other active market | live_state, source recon |
| Secondary placeBet Post-close | Base | `0x7eE7...292F` | shares in stale market | needs owner resolve + ordering | source-verified; not primary | MarketEngine source |
| Duplicate check | all | — | — | — | pocs/INDEX.csv 416 rows has only EX-363 MarkIt; EX-01..EX-223 reports contain no MarkIt/LpVault target | pocs/INDEX.csv, reports scan |

## 7. Timing, locks and maturity

- **Pre-condition at pin:** 4-day holding period (345,600 s) after deposit before `requestWithdrawal`; then queue is blocked indefinitely at req #8 by the stale market. There is **no scheduled owner action**, no epoch/keeper that resolves it; `resolveTime` was long past (1,790,528,700 = 2026-09-27) but state remains Open because no admin has called resolve/emergencyRemove. Owner nonce unchanged at both pins.
- **Ways to shorten/bypass:** none permissionless. `resolve` onlyOwner on MarketEngine (owner=vault); LpVault `resolveAndCollect`/`emergencyRemoveMarket`/`recoverMarket` onlyOwner; `collect` requires Withdrawable; `processQueue` requires `_allMarketsCollected` (no active markets); no cancelWithdrawal; no transfer of queued claim. Secondary `placeBet` can be entered in CloseOnly after the market transitions (state 2 is stale because `_checkAndAdvanceState` only runs on state-changing calls), but payout still requires owner `resolve`; no permissionless resolve.
- **Dated calendar (conditional only, not executable now):** T0 deposit X → T0+4d requestWithdrawal x5/k → wait for owner `resolveAndCollect` (unknown; owner inactive at least since dossier's 2026-12-23 and nonce flat through 2026-12-30) → same tx `_processQueue` pays req8 then attacker's claims (up to MAX_QUEUE_ITERATIONS=50; remainder processQueue callable permissionlessly) → swap/bridge USDC to ETH. If owner never acts, principal X is permanently locked in the queue (no cancel).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract / trigger: resolveAndCollect onlyOwner; owner inactive for 3+ months and nonce unchanged | H | H | Cannot manufacture; no permissionless resolve/collect/skip; monitor only; do not deposit | Fatal — NO-GO |
| Smart contract: upgrade/pause/emergencyRemoveMarket writes NAV to 0 (onlyOwner) | M | H | Owner can call emergencyRemoveMarket, removing stale market but writing off 4,407.33 and leaving only ~2.56 USDC float; preflight owner state | Fatal if owner writes off |
| Market: USDC depeg / price movement during 4d+ wait | L | M | USDC canonical; short lock vs stable; bridge via CCTP/Relay | Low |
| Market: liquidity / bridge quote changes on Base↔Ethereum | M | L | Live Relay quotes; fallback official bridge (7d) or CEX; size small | Small |
| Execution: gas spike, RPC failure, nonce/ordering, key handling | L | L | Dry-run default, env-only key, preflight chain/code/hash; 0.006 gwei Base gas | Low |
| MEV/front-run/copycat: owner trigger observed; secondary placeBet front-run | M | M | Primary payouts are FIFO/msg.sender-bound; no victim approvals; if armed use private RPC/atomic tx | Medium for secondary |
| Bridge/cross-chain: Relay failure, CCTP bridge delay, custody | L | M | Fallback CEX/alternative bridge; keep amounts small; no bridge needed for NO-GO | Low |
| Regulatory/legal: none beyond ordinary USDC/DEX; owner centralized | L | L | Self-custody; no KYC needed on Base | Low |
| Counterparty/admin: owner EOA 0x3161... may act unpredictably or never; factory/vault ownership | H | H | Verified owner and 2-step ownership; no multisig; cannot compel action | Fatal |
| Token behavior: USDC standard 6-dec; no fee-on-transfer; vault shares non-transferable | L | L | Verified code/source; exact approve | Low |
| Worst-case loss: depositing X (e.g., $220-$2,500) into locked queue if owner never resolves; total loss of X + gas | H | H | Do not deposit under NO-GO; if re-audited after owner resolution, use only size justified by verified trigger | Severe if attempted |

## 9. Execution package

- `broadcast/run.sh` — default **dry-run** preflight on Base: checks chain id 8453, code sizes (vault 9802, factory 21776, market 11413), owner 0x3161..., and the blocked state (`state=2`, `queueHead=8`, `queueLength=9`); prints NO-GO and exits; refuses to construct/broadcast transactions while blocked.
- `broadcast/submit.sh` — submission wrapper that refuses unless confirmation env is set, and still exits 2 with NO-GO.
- `broadcast/script/MarkItQueueDemo.s.sol` — Foundry preflight script; reads state and logs NO-GO; armed paths require explicit env and even then revert while blocked.
- `broadcast/test/MarkItForkFresh.t.sol` — deployed-code fork suite at pin 77063942 (state assertions, unprivileged-negative controls, owner-pranked full exploit, 1000-run fuzz). Run from `broadcast/`: `forge test --fork-url "$RPC_URL" --fork-block-number 77063942 -vv`.
- `broadcast/tx_unsigned.json` — unsigned illustrative calldata templates (no signatures/keys).
- `broadcast/README.md` — exact commands/env names/addresses/abort conditions/explorer links/private-mempool and rollback notes.
- **Dry-run output (evidence/broadcast_dryrun.log):** `state=2 queueHead=8 queueLen=9 nav=4409891163; VERDICT NO-GO: stale market 0x7eE7 Open; resolveAndCollect is onlyOwner; DRY-RUN preflight OK; no transaction signed or broadcast.`
- **Abort conditions:** any change in chain id/code size/owner/queue state/market state; missing RPC; missing confirmation env; any attempt to broadcast while blocked.
- **Rollback/exit plan:** nothing is broadcast under NO-GO, so no funds move. If a future re-audit finds the owner resolved and a new permissionless path, the fork test proves the math; capital at risk is the deposited USDC, and the only exit is queued FIFO payout (no cancel). Never use a public mempool for an owner-dependent action; use a private RPC and keep approvals exact.

## 10. Verdict and reasoning

**NO-GO (`no_go`), confidence HIGH.** Decisive blockers:
1. **Privileged owner trigger required:** `resolveAndCollect` and `MarketEngine.resolve` are `onlyOwner` (owner EOA `0x3161...`), `collect` reverts in state Open, and `processQueue` is blocked at req8 by the stale market `0x7eE7...`. Live negative controls at pin 77063942 prove an attacker cannot resolve, collect, or skip the queue. Owner nonce 2790 is unchanged between dossier pin and fresh pin, and the market has been unresolved since 2026-09-27.
2. **Capital time-lock plus no cancel:** even with a trigger, attacker capital is locked 4 days (`minHoldingPeriod=345,600s`) and then indefinitely until the owner acts; no cancelWithdrawal exists. Full max capture requires ~$1,964-$2,221 (> $500 budget); a partial ~$220 deposit could net >$5 only if the owner triggers.
3. **What would flip the verdict:** the vault owner EOA calling `resolveAndCollect(0x7eE7..., outcome)` (or a confirmed scheduled owner action), or a new verified permissionless path to advance the market/queue. In that event, re-run the fork at the current pin: max net ≈ **$367.75** (gross 374.881583 USDC minus live bridge/gas), category would be `capital_gated` for max size (or `executable_within_budget` only for a ~$220 partial slice if the owner is demonstrably about to trigger). As of this pin: **expected net now $0, NO-GO.**

## 11. Evidence index

- `evidence/live_state.json` — fresh and dossier-pin decoded vault/factory/market/queue/code-hash state (block 77063942 and 76444485).
- `evidence/raw_rpc.json` — raw JSON-RPC requests/responses for every state read.
- `evidence/gas_flashloan_bridge_quotes.json` and `evidence/raw_provider_rpc.json` — live Base gas, Aave/Balancer/Morpho/Uniswap provider balances/codes and fees, Relay quotes.
- `evidence/calculations.json` — exact deposit/request arithmetic, min-capital curve, max profit and gas/bridge net.
- `evidence/fork_fresh.log` — Foundry fork PASS at 77063942 (3 deterministic tests) and negative controls.
- `evidence/fork_fresh_fuzz.log` — 1,000-run fuzz PASS.
- `evidence/broadcast_dryrun.log` — guarded `run.sh` dry-run output (NO-GO).
- `evidence/UNVERIFIED.md` — raw notes on remaining unverified externalities.
- **UNVERIFIED blockers:** owner liveness/outcome choice (off-chain EOA, cannot be forced); secondary `placeBet` path not fork-simulated beyond source review; exact L1 data fee varies slightly; no mainnet broadcast/sign performed by design.
