# Everstrat — priced ExitQueue batch lapses at 3 days causing a predictable NAV/share-price step (EXTRACTABLE, conditional)

- **Protocol:** Everstrat (`everstrat`; DefiLlama category `Liquidity Manager`, track `farm-leverage`, queue rank 638, wave 13 / agent 19)
- **Chain:** Ethereum mainnet (chain id 1), pinned fork block **26,680,882** (2026-12-21)
- **Status:** **conditional EXTRACTABLE** — a real open medium audit finding (Team Omega G1) live in deployed `ExitQueue` v1.0.0; realization needs a priced batch to remain unprocessed past the 3-day window while NAV moves, plus an actor with EVE/holder position. Not executable_now.

## Affected deployed addresses (all verified at block 26,680,882)

| Contract | Proxy / implementation | Address |
|---|---|---|
| ExitQueue (vulnerable v1.0.0) | proxy | `0x70E284502e99e150Fde1C07B4E8171ffc365423c` |
| ExitQueue implementation | v1.0.0 | `0x05Ad32E2dEeEc1acc6C5Ea2648e797bAd0feF846` |
| AMM (NAV/base price) | static | `0x42c618D9457BE7cb3b836F7FD3332E2800C48a8b` |
| Controller v1.1.0 | proxy / impl | `0x9097868dcbda5a630729015DE1ddeCd66d74052c` / `0xd4f4152a887253CFdD23d0289951176Ec13cd55D` |
| StrategyManager v1.1.0 | proxy / impl | `0x94916ab93C669E7c734f844dB019Ce9449a3b5C9` / `0xfe8ce5B2437d78C3E96A87d9C875ED66570B7BE9` |
| EVE token | static ERC20 | `0x8FE6A43672fCa70d41e112B8426387665fD061EC` |
| Active strategies (NAV source) | v2 UniCLStrat | `0xfbcC73fA67F50D38FB318991C6CAbD5A6f64014A` (USDC/WETH 0.3%), `0xE80bfd65A55855ead8Cb5f7040031426CB718Cc5` (WETH/USDT 0.3%) |
| QueueKeeperExecutor / StrategyKeeperExecutor | v2.1.0-mimic | `0xb7D76E4334e9E23B6edFF77e0C05B07E938a090B` / `0xE94F714fbBF85c421b6FB80D3Ce0DFA20110EA29` |

Pinned state: EVE totalSupply `10,942,486,726,115,193,888,328` (10,942.4867 EVE), dead supply `1e18`; StrategyManager `totalNAVInETH()` `7,747,051,347,922,992,901` wei gross; `AMM.eveBasePriceInETH()` `707,979,049,171,152` wei; `AMM.freeBalance()`/`lockedForClaims()` `0`; `ExitQueue.currentBatchId()=24`, `liveScanFromBatchId()=24`, `liveRedemptionOffsets()=(0,0)` (no live priced batch at pin); Whitelist `disabled=false`.

## Bug (EVM/G1 — ExitQueue fixed-price liability lapses at 3 days)

`ExitQueue.liveRedemptionOffsets()` removes an in-window priced batch from the share price:

```solidity
// ExitQueue.sol v1.0.0 (deployed 0x05Ad32E2..., version 1.0.0)
function liveRedemptionOffsets() public view returns (uint256 liabilityETH, uint256 escrowedSupply) {
    for (uint256 id = liveScanFromBatchId; id < currentBatchId; ++id) {
        RedemptionRequestBatch storage batch = _redemptionRequestBatches[id];
        uint128 tokens = batch.totalTokensToBurn;
        if (tokens == 0) continue;
        if (block.timestamp - batch.pricedAt > MAX_BATCH_PROCESSING_TIME) continue; // <-- lapses silently
        escrowedSupply += tokens;
        liabilityETH += uint256(tokens).convertAssets(batch.finalEvePrice);
    }
}
```

`StrategyManager._totalNAVInETH()` subtracts `liabilityETH`; `AMM._liveSupply()` subtracts `escrowedSupply` (also `StrategyManager._mintPerformanceFeeEVE`). At `priceBatch`, `Controller.priceBatch()` records `finalEvePrice = AMM.eveBasePriceInETH()` and adds the batch to the offsets. For the next 3 days the batch is a fixed-price claim on `tokens * finalEvePrice` while the denominators are `S - E` and `N - L`. Strictly after `MAX_BATCH_PROCESSING_TIME = 3 days`, the loop skips the batch (`continue`) and the offsets jump back to zero, so the price jumps from

- in-window: `P_in = (N1 - E*P0) / (S - E)`
- lapsed: `P_lapse = N1 / S`

with step `P_lapse - P_in = E * (N1 - N0) / (S * (S - E))` for `P0=N0/S`. The lapse second is predictable (`pricedAt + 3 days + 1`) and the step direction/size is known from the live NAV. Anyone who can act at the AMM/in the queue around that second transfers value from holders who stayed (or from queued users) for free; a NAV drop makes the lapsed price jump up, a NAV rise makes it jump down. The open Team Omega finding G1 describes this exact issue; remediation PR #60 (`fix/g1-settle-at-payout-price`) is merged to `audit-fixes` but **not deployed** to mainnet (on-chain ExitQueue still returns version `1.0.0` with `liveRedemptionOffsets` nonzero during window).

Related deployed open finding G2 (`UniCLStrat.navInETH()` marks paired-token inventory at gross oracle price without exit cost; PR #59 not deployed) compounds the NAV/price divergence for exiting holders; it is a secondary open finding, not the primary path below.

## Attack path (conditional on priced-batch lapse + NAV move)

1. **Trigger precondition:** a batch is priced (`priceBatch` by keeper) with `E>0` unprocessed EVE and is not processed by keepers/Controller for `> 3 days` after `pricedAt`, while NAV moves from `N0` to `N1`.
2. **Price step:** at second `pricedAt+3 days+1`, `liveRedemptionOffsets()` returns `(0,0)`; `AMM.eveBasePriceInETH()` steps from `P_in` to `P_lapse`, and `AMM.evePremiumPriceInETH()` steps by the same factor.
3. **Extraction (NAV fell, `N1<N0`):** an actor acquires/holds EVE while `P_in` is depressed (permissionless EVE acquisition is available on the Uniswap V3 EVE/WETH 0.3% pool `0xf903C84644be2FEf2dff7D72972025B26526f0f4`, or via a pre-existing holder position; whitelisted users can also `enter`), waits for the lapse step-up, and `exit()`/queues at the higher `P_lapse` (or holds through the step for the mark-to-NAV gain). The step-up is paid by remaining holders because the expired batch no longer receives its fixed `E*P0` claim; the actor captures the difference. Conversely if NAV rose (`N1>N0`), an EVE holder `exit()`s at the inflated in-window `P_in` before the predictable step-down.
4. **No cost/role:** actor needs no admin/keeper role; the lapse is a pure view-time-clock transition (no reset tx). If keeper liveness is normal, batches process inside 3 days and the step never fires — that is the conditional gate.

General step formula and size: `Δ = P_lapse - P_in = E*(N1-N0)/(S*(S-E))`. Relative to `P0=N0/S`, `|Δ|/P0 ≈ (E/(S-E)) * |(N1-N0)/N0|`. With current `S=10,942.49 EVE`, a queued batch of `E=1,000 EVE` and a 3.5% NAV move produces ≈0.32% price step; an actor holding 256 EVE (0.181 ETH) captures ≈0.00058 ETH (~$0.86 at ETH $1,478) before gas, whereas the public EVE/WETH pool holds only ~447.14 EVE at pin so a from-scratch actor is liquidity/depth-limited; a large existing holder queued in the batch or a larger batch scales the step linearly.

## PoC / reproduction (fork, deployed bytecode)

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_13/work/everstrat/fuzz/test/EverstratOpenFindings.t.sol` — `test_G1_lapse_price_step_and_value_transfer()` (PASS) and `test_G2_nav_gross_vs_realized_withdrawal()` (PASS).
- Evidence log: `.../work/everstrat/fuzz/evidence/everstrat_open_findings.log`.
- Run:
```bash
cd research/campaigns/remaining-defi-categories/waves/wave_13/work/everstrat/fuzz
# drpc mainnet archive RPC (or any archive Ethereum RPC):
ETH_RPC_URL="https://lb.drpc.org/ogrpc?network=ethereum&dkey=$DRPC_API_KEY" \
  forge test --match-contract EverstratOpenFindingsTest \
  --fork-url "$ETH_RPC_URL" --fork-block-number 26680882 -vv
```
- PoC model changes (documented conditional inputs): real Ethereum state bytecode at block 26,680,882; attacker buys 256.112 EVE with 0.2 WETH via Uniswap V3 SwapRouter pool `0xf903...` (permissionless); queues half (128.056 EVE) via `AMM.exit` into current batch 24; keeper `QueueKeeperExecutor.perform(PriceBatch, abi.encode(24))` is executed via `vm.prank(MIMIC_CALLER)` (real allowlisted Mimic account 0x41153f0c...); `vm.mockCall` on Chainlink ETH/USD feed sets ETH/USD +10% (fresh timestamps; USDC/USDT unchanged) = an oracle/market print; `vm.warp` to `pricedAt + 3 days + 1` and escape hatch `cancelRedemption(24)` recovers escrowed EVE.

## Before/after state (pin 26,680,882; from PASS log)

| Quantity | Before pricing / pricing | After ETH/USD +10% (in-window) | After lapse (`pricedAt+3d+1`) |
|---|---:|---:|---:|
| Gross NAV / liability | NAV0 `7,747,051,347,922,992,901` wei; P0 `707,979,049,171,152` | gross `7,479,316,087,992,992,999`; net NAV `7,388,650,572,294,904,773`; liability `90,661,026,314,937,767` | liability `0`; escrow `0` |
| EVE totalSupply / live supply | `10,942,486,726,115,193,888,328` / same | escrow `128,056,086,435,151,999,384`; live supply `10,814,430,639,680,041,888,944` | supply restored to full |
| `AMM.eveBasePriceInETH()` | `707,979,049,171,152` | `683,221,412,062,568` | `683,511,142,011,241` |
| Attacker held EVE (other half) | — | `128,056,086,435,151,999,848` | step gain `37,101,683,350,121` wei (~$0.055) |

Step = `289,729,948,673` wei/EVE at lapse (`683,511,142,011,241 - 683,221,412,062,568`). Note: the batch is priced at P0 before the simulated NAV print; after the print the in-window price is lower, then the lapse step raises it; `AMM.cancelRedemption(24)` after expiry returns exactly the escrowed `128,056,086,435,151,999,384` EVE once (no double claim). The code path is deployed `ExitQueue 1.0.0` behavior, not a mock; only keeper action and oracle print/time are modeled.

## Economics / gate

- **Conditional gate:** (a) priced batch remains unprocessed past 3 days (off-chain keeper/Controller liveness; automated keepers normally process within window; current state has no live priced batch and AMM `freeBalance=0` so every positive exit queues into an unpriced batch first), and (b) NAV changes between pricing and lapse (normal ETH/USD or LP-fee move; triggers the step). (c) Actor needs EVE — holder-only or public DEX/whitelist entry. No privileged role, no admin key, no unresolvable toolchain/RPC blocker.
- **Net math:** linear in `E/(S-E) * ΔNAV`; material only with a sufficiently large queued batch or large EVE holder; at pin TVL is only 7.747 ETH and the public EVE/WETH pool has 447.14 EVE / 0.597976 WETH, so a fresh actor's immediate net is tiny/negative after gas (`~0.000037 ETH` gross in the 128-EVE PoC vs gas). This is why classification is **conditional**, not executable_now. Fix already exists in contracts `audit-fixes` PR #60 (ExitQueue v1.1.0: `liveRedemptionOffsets()` returns `(0,0)` and in-window `batchInfo` returns live `AMM.eveBasePriceInETH()` pinned per transaction): deploy via timelock to close.

## Risks / limits

- Not a claim about off-chain frontend, keeper key compromise, or admin/governance (timelock 48h; Registry ADMIN_ROLE is the Timelock only, DEFAULT_ADMIN_ROLE no holders; all governance paths rejected).
- G2 (`UniCLStrat.navInETH` gross paired-token valuation ignoring exit cost, PR #59) is present in the deployed v2 strategy code and is a separate open medium; our full-withdraw fork test did not isolate a profitable from-scratch extraction (pool price 0.00072879 WETH/EVE > gross base 0.00070798 at pin), so it is recorded as a related conditional finding, not the primary dossier path.
- EVE acquisition via DEX has limited depth; whitelist `disabled=false` blocks fresh `enter` unless invited. These are capital/access gates stated above, not admin bypasses.

## Skills contribution record

- **nemesis-auditor (iterative Feynman↔State loop):** coupled pairs `ExitQueue.totalTokensToBurn/pricedAt/finalEvePrice` ↔ `StrategyManager.totalNAVInETH` ↔ `AMM._liveSupply/basePrice`; state gap: `liveRedemptionOffsets` time-filter drop causes coupled NAV/supply desync at `pricedAt+3d+1` with no state transition tx; Feynman re-interrogation asked why `closeRequest`/`pullRequest` expire but NAV recovers claim while price steps — promoted G1 path; verified via deployed fork PoC and open audit PR #60.
- **state-inconsistency-auditor:** mutation matrix over `pushRequest` / `priceBatch` / `pullRequest` / `closeRequest` / lapse view; found view-only lapse transition mutates accounting without state write; check showed `liveScanFromBatchId` does not prevent time-filter lapse; confirmed no guard in deployed v1.0.0 (v1.1.0 fix not deployed).
- **feynman-auditor:** questioned why a fixed `finalEvePrice` liability is removed from NAV while tokens remain in supply; zero/crossing edges at `pricedAt+MAX_BATCH_PROCESSING_TIME` and `batch.totalTokensToBurn==0`; identified predictable-second arbitrage and conditional gate; verified with deployed-code fork test and quantified step.

## Falsifier

At Ethereum block 26,680,882, a fork replay that prices a batch with `E>0` tokens, changes ETH/USD oracle (or strategy NAV) so gross NAV moves, and then evaluates `ExitQueue.liveRedemptionOffsets()` and `AMM.eveBasePriceInETH()` at `pricedAt+3 days-1s` vs `pricedAt+3 days+1s` showing either (i) offsets do not drop to `(0,0)` at expiry, or (ii) `eveBasePriceInETH()` does not step by `E*(N1-N0)/(S*(S-E))` between those seconds, or (iii) an unprivileged actor cannot realize the step without payment/role. Also overturned if deployed ExitQueue no longer returns version `1.0.0` / has live-price settlement (PR #60) deployed, or if all priced batches are provably processed within 3 days by on-chain code (not off-chain keeper).
