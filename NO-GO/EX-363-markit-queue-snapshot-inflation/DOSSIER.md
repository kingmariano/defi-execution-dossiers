# MarkIt — LpVault withdrawal-queue NAV snapshot inflation (`markit`)

- **Slug:** `markit` · queue rank 2407 · wave 49 agent 5
- **Category / track:** Prediction Market / `prediction-launchpad`
- **Chain:** Base mainnet (chain ID 8453) · pinned block **76444485** (hash `0xb607ca02d646ca962c443efc99f145441b382a8651e2473d5c0e2b019177df68`, timestamp 1798479272)
- **Verdict:** EXTRACTABLE (confidence **MEDIUM** — contract bug confirmed on deployed code; realization is gated on the vault owner resolving the single stale active market)
- **Severity:** HIGH (loss of remaining LP NAV; same accounting flaw repeats for any new deposits while a withdrawal request is pending)

## Contracts (Base mainnet, verified source)

| Contract | Address | Evidence |
|---|---|---|
| LpVault | `0x86F5f2753dAB9a97CCAE9b6F4480eE07cad257d6` | Etherscan V2 verified source, code 9,802 B, hash `0xde912105239f344354840896f56e44779d685ffa5456de1935d9b29a83cbd933`; owner EOA `0x3161B79244ca5E128EbfaAE7F4a0B56D35900884` |
| MarketFactory | `0xB86d5c873daaD15817b424f6d55d7641DAbb00E9` | verified source, code 21,776 B, hash `0x2a9ba6a09e557205b6601c4f2c936c7b7aa56751d69707a52b791758eab665de`; owner = LpVault; marketCount = 980 |
| Stuck active MarketEngine | `0x7eE717a18900f7785a81BA7b65Ab0B8e3850292F` | owner = LpVault; state = 2 (Open) despite bettingCloseTime/resolveTime = 1,790,528,700 (2026-09-27, past); `engineUsdc` = 4,407,333,959 (4,407.333959 USDC); yesLiability = noLiability = 0 |
| USDC | `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913` | 6 decimals |
| ProtocolTreasury | `0xd2B2B53fAA19F0edb5e65DF243EE6A00DBA872FF` | EOA, nonce 0, holds 4,243.905160 USDC fees; used only to fund test attacker in fork PoC (model change) |

Deployment lineage: owner EOA `0x3161...` made exactly 2 contract creations (factory nonce 0 at block 42,886,013, vault nonce 1 at block 42,886,153); factory nonce = 2,941 and `marketCount` = 980 → exactly 2,940 child creations (980 × MarketEngine + YES/NO OutcomeToken); 1,960 OutcomeTokens share runtime hash `0xba27a7...`, 980 MarketEngines have per-market immutable runtime hashes. No other contract created by owner/factory/vault. (Full address file: `addresses/markit.json`.)

## Bug

`LpVault.requestWithdrawal()` burns the caller's shares immediately (`totalShares -= sharesToRedeem`) and snapshots the payout price **before** the decrement:

```solidity
// LpVault.sol:263-285
uint256 navPerShare = totalShares > 0
    ? (currentNAV().toWad() * WAD) / totalShares
    : WAD;
shares[msg.sender] -= sharesToRedeem;
totalShares -= sharesToRedeem;
...
req.navPerShareAtRequest = navPerShare;
```

But `currentNAV()` is `float + totalDeployed` and **does not subtract the queued withdrawal obligations** (`withdrawalQueue`). A pending request is therefore removed from `totalShares` while its USDC claim is still counted in NAV. The book share price used by the next `requestWithdrawal()` (and by `deposit()`) is inflated. Sequential requests from one attacker lock progressively higher `navPerShareAtRequest`; the sum of owed USDC exceeds the attacker's deposit.

The self-audit docs (2026-02-23 re-audit §3.4-3.5) explicitly considered `totalShares` decrement before fulfilment “correct” and claimed `navPerShare2 >= navPerShare1` is right — missing that the pending claim remains a liability. Live state proves it: request #8 (user `0x4C1aC315d2a33e503E1A56003894033038F9Ac0C`, requested at ts 1,797,175,833) burned 19,118.999999999998164992 shares at snapshot 0.211047103979472792 USDC/share, owed **4,035.009580 USDC**, while the vault's remaining 1,809.641140840326057072 shares show a book share price of **2.436887106220529594 USDC/share** (NAV 4,409.891163 USDC). The true value left for those remaining shares after the queued claim is only **374.881583 USDC** (0.20716 USDC/share).

## Path / trigger

1. **Pre-condition at pinned block 76444485:**
   - `withdrawalQueueLength = 9`, `queueHead = 8`; request #8 is unfulfilled because its `pendingMarkets` snapshot contains 7 markets, one of which is the single still-active market `0x7eE7...` (`state = Open`, past `resolveTime`, no liabilities).
   - `withdrawalQueue[8].navPerShareAtRequest = 0.211047103979472792e18`, owed = `floor(19118.999999999998164992e18 * 0.211047103979472792e18 / 1e18 / 1e12) = 4,035,009,580` micro-USDC.
   - Vault `currentNAV = 4,409,891,163` micro-USDC; `float = 2,557,204`; `totalDeployed = 4,407,333,959` (all in the stuck market).
2. **Attacker deposits `X` USDC** (e.g. `X = 2,500,000,000` micro-USDC = 2,500 USDC) at book price 2.436887...; receives `A = floor(X * S0 / N0) = 1,025,898,981,376,020,672,254` WAD shares. Wait `minHoldingPeriod = 345,600` s (4 days).
3. **Attacker submits 5 sequential `requestWithdrawal` calls** splitting `A` into chunks of ~205.179796...e18 WAD shares. Each call re-reads `currentNAV()` unchanged (still includes all pending claims) while `totalShares` is already reduced. Recorded snapshots: `2.436887106220529594`, `2.626975131449962775`, `2.849227543465317750`, `3.112562558682639392`, `3.429531148754280395` USDC/share. Owed per request: `499,999,999 + 539,002,222 + 584,603,926 + 638,634,951 + 703,670,502 = 2,965,911,600` micro-USDC (**2,965.911600 USDC**), i.e. **465.9116 USDC more than deposited**.
4. **Trigger (vault owner action):** `vault.owner()` (EOA `0x3161...`, active through 2026-12-23) calls `resolveAndCollect(0x7eE7..., outcome)` (onlyOwner). `MarketEngine.resolve` moves Open→CloseOnly→Resolved→Withdrawable (owner=LpVault; `resolveTime` long passed); `MarketEngine.withdrawLp` returns the full 4,407,333,959 USDC to the vault; `_collect` adds it to `float`; `resolveAndCollect` immediately calls `_processQueue()`.
5. `_processQueue()` (FIFO) pays request #8 `4,035,009,580` micro-USDC, then iterates the attacker's 5 requests (total 6 iterations ≤ `MAX_QUEUE_ITERATIONS=50`). Available `float = 4,409,891,163 + 2,500,000,000 = 6,909,891,163`; after request #8, `2,874,881,583` remains. Attacker's claims (2,965,911,600) exceed this, so the attacker captures the entire remaining float: attacker receives **2,874,881,583 micro-USDC = 2,874.881583 USDC** for a 2,500 USDC deposit → **net profit 374.881583 USDC**.
6. After the tx: vault `float = 0`, `currentNAV() = 0`, while remaining LPs still hold `1,809.641140840326057072e18` shares backed by 0 USDC. The 374.881583 USDC of residual LP NAV has been transferred to the attacker.

## Economics

- Capital required: `X = 2,500 USDC` (locked 4 days for `minHoldingPeriod`, then queued until owner resolves; if owner never resolves, the 2,500 USDC is locked and the attacker cannot cancel — `cancelWithdrawal` is not implemented).
- Gross attacker profit if trigger occurs: **374.881583 USDC** (`currentNAV - request8_owed`); with `k=10, X=2,000 USDC` profit = 352.475705 USDC; for smaller X, profit ≈ `X²/(2*N0)` (e.g. `X=1,000, k=10` → 94.407579 USDC). Maximum extractable from current state is bounded by the 374.881583 USDC residual LP NAV (plus any new deposits made while the pending request/queue distortion exists — a new depositor at inflated book price loses to the attacker who queues ahead/alongside).
- Gas: Base L2 gas cost for deposit + 5 requests + owner trigger is borne mostly by owner; attacker's ~6 txs cost <$0.05 at typical Base fees; net positive after gas.
- Flash loans do not remove the 4-day `minHoldingPeriod`; capital lockup is the binding cost.
- **Gate/trigger:** owner `0x3161...` must call `resolveAndCollect` (or resolve then `collect`) on the stuck market `0x7eE7...`. That market is stuck because the 2026-09-27 Baltimore Orioles @ New York Yankees game was cancelled by rain (verified via MLB/ESPN/CBS/Fox); the contract has no void path and the owner has not resolved it in 3 months despite resolving 979/980 markets and calling `processQueue`/`resolveAndCollect` as recently as 2026-12-23. Attacker can pre-deposit and queue requests before the owner acts; if Base mempool visibility allows, `requestWithdrawal` calls can be submitted ahead of the owner's `resolveAndCollect` after the 4-day holding period has elapsed.
- Without the owner trigger, no unprivileged caller can resolve the market or advance `state` to Withdrawable (`resolve` / `resolveAndCollect` are onlyOwner; `collect` reverts while state=Open), so the queue is blocked at req8 and the attacker cannot exit. This is the material risk to the extraction.

## Secondary path (same stuck market, no 4-day lock)

`MarketEngine.placeBet()` has no upper time bound: in `CloseOnly` it allows bets whenever `_betIncreasesImbalance(side)` is false. For the stuck market with `yesLiability == noLiability == 0`, `_betIncreasesImbalance` returns false for both sides, so bets remain open indefinitely after `bettingCloseTime`/`resolveTime` (Sep 27, 2026 — 3 months stale). If an attacker can observe the owner's `resolveAndCollect(0x7eE7..., outcome)` calldata (public mempool / sequencer feed), they can front-run with `placeBet` on that outcome at the current mark (YES ~0.41, NO ~0.59), then redeem at 1 USDC after resolution, extracting from the market's 4,407.33 USDC LP capital (subject to skew/solvency caps). This does not require the 4-day vault holding period but relies on mempool visibility/ordering and the same owner trigger; if the game is void the owner may pick either outcome. Recorded as a secondary observation; not the primary PoC.

## PoC / reproduction

- Foundry harness: `research/campaigns/remaining-defi-categories/waves/wave_49/work/markit/fuzz/test/MarkItFork.t.sol`
- Config: `.../work/markit/fuzz/foundry.toml`
- Run (pinned block): `forge test --fork-url "$BASE_RPC" --fork-block-number 76444485 --match-test "test_pinnedState|test_ownerTrigger|test_exploit_queue" -vv`
- Fuzz: `testFuzz_queueClaimInflation` (1,000 runs, bounded 1–3,000 USDC deposit, 2–5 sequential requests; asserts subsequent `navPerShareAtRequest` strictly inflates and `sum(owed) > deposit` on deployed vault bytecode).
- PoC tests:
  - `test_pinnedState_at76444485` — asserts live state, stuck market, req8 owe, book price.
  - `test_ownerTriggerAndAttackerCannotResolveOrSkipQueue` — proves unprivileged caller cannot resolve/collect/advance queue; owner prank trigger pays req8 and unblocks.
  - `test_exploit_queueSnapshotInflation_drainsRemainingLPs` — full exploit: deposits 2,500 USDC (model-funded from protocol treasury EOA via `vm.prank` — only funding; no vault/market state modified), warps 4 days, submits 5 requests, confirms owed 2,965.9116 USDC > 2,500, pranks the real vault owner to call `resolveAndCollect(0x7eE7...,1)` as the trigger, asserts attacker profit equals `PIN_NAV - req8_owed = 374.881583 USDC`, vault float=0, NAV=0, remaining LPs wiped.
- CI run and artifacts recorded in `waves/wave_49/results/markit.json` and `waves/wave_49/work/markit/ci-artifacts/`.

## Risks / caveats

- **Owner-trigger dependency:** the contract bug is live, but cashing out requires the vault owner EOA to resolve the rain-canceled market. If the owner never calls `resolveAndCollect` (or calls `emergencyRemoveMarket` first, writing NAV down and leaving only 2.557 USDC float), the attacker's queued capital is locked/partially paid. Confidence set to MEDIUM for this reason.
- **Request #8 ahead in FIFO:** the existing 4,035.01 USDC claim is paid before any new requests; only the 374.88 USDC residual NAV is immediately extractable. The flaw also lets an attacker steal from future depositors who mint shares at the inflated book price while a large queued claim is outstanding (their dilution is captured by the attacker's inflated later request).
- **Model change in test:** attacker USDC is funded by `vm.prank(protocolTreasury)` (treasury holds 4,243.90516 USDC in fees); owner trigger uses `vm.prank(vault.owner())`. Neither changes protocol code; the exploit path itself uses only `deposit`, `requestWithdrawal`, and the owner's normal `resolveAndCollect`. No mainnet broadcasts/private keys/fund movement performed.
- **Cancellation grief:** there is no `cancelWithdrawal`; an attacker who queues and the owner never resolves loses the deposit. This makes the attack a timed bet on owner liveness/visibility, not a risk-free atomic drain.
- Secondary `placeBet` post-close window depends on mempool/ordering visibility and owner outcome choice; documented but not claimed as primary proof.

Read-only audit; no mainnet broadcasts, no private keys, no transactions moving funds.
