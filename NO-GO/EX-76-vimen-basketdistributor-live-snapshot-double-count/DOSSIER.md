# Vimen — BasketDistributor paginated snapshot double-counts a transferred holder balance

**Campaign verdict:** EXTRACTABLE (confidence **LOW**, **conditional/timing gate** — code-level defect proven on the deployed V2 distributor; current pot is below break-even; trigger is a future V2 rebalance sweep raising the distributor pot)
**Protocol:** Vimen (`vimen`, queue rank 679, Indexes / `farm-leverage` track)
**Chain:** Robinhood Chain (chain id 4663)
**Current pin:** block **143614000**, hash `0xc32268078f3f297ca82a66ec15dbfa8072b66213f8dd9fff9e55eaa5de498315`, timestamp 1797887290
**PoC:** `research/campaigns/remaining-defi-categories/waves/wave_14/work/vimen/fuzz/test/VimenAudit.t.sol`
**Evidence:** `work/vimen/fuzz/evidence/deterministic_tests.log`; pinned state `work/vimen/recon/vimen_pinned_state.json`; lineage/address map `addresses/vimen.json`

## Addresses (verified at block 143614000)

| Role | Address | Notes |
|---|---|---|
| Live vulnerable distributor (VMAG) | `0x6B67aa113f9668F926FFE1AcD63E25F32B80Ee93` | code size 5,376; hash `0xbc1b86c0...`; `basket()` = VMAG; `usdg()` = USDG; `interval` 604,800 s; `phase` Idle; `cycleId` 1; `nextDistribution` 1789576274 (past); `canStart()` true; USDG balance **145,571 raw = $0.145571** |
| VMAG basket (BasketToken2) | `0x39b3B771D6fAbF4eFD775Ae090AfDdf14f82520F` | totalSupply 5.057 VMAG; holderCount 1; minShareBalance 1e18; mintFeeBps 30; nav18 360.622737354200032881 USD (≈$71.31/basket); only holder `0x0a130D1b00aeCb498ad85dA19f60943cA62d0437` with 4.985 VMAG |
| Other V2 distributors | VVIRT `0x263bBfe1...`; VCT `0xcd452f0d...`; VBILL `0x847FBE96...`; MEME `0xfeCe7d94...`; MEME FUND `0x5636C413...` | all phase Idle, USDG balance 0 at pin; VVIRT/VCT have old cycleId 5 paidOut=pot (0 current balance); VBILL/MEME/MEME FUND cycleId 0 |
| BasketFactory2 / BasketTokenDeployer | `0x1A3e4B71c58f77a995c1a4C7D76A4296CFDDd489` / `0x42E65A72AF9FeB459C2ab5CDfd506EAD18014bd8` | 6 V2 baskets deployed; distributor created by factory; immutable, no upgrade |
| Protocol Safe | `0xc7aBc67fBB12B69240A4C213c39547C8a345Ec02` | Safe 1-of-1 owner `0x5Efc4a327c8436c7e121871904704512f665e27f`; admin of AssetRegistry/MakerRegistry/CuratorGuardian/Trench owner (privileged, not used in this finding) |
| USDG | `0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168` | 6-decimal canonical quote token |

A lineage sweep (56 direct creations by deployer EOA `0xB15e116FCa1b5795afa8410acBF31bF46132b189` across blocks 7.34M–97.6M) also found the later **Trench** family (TrenchIndexVault `0xa891B60A...`, TrenchFactory `0x3e041CC7...`, FeeRouter `0x1DC52e38...`, TrenchPOL `0x428Dea3B...`, TrenchDistributor `0x2E627299...`). Trench uses a **fixed** BasketDistributor with `snapBlock`, `prevSnapBlock`, `balanceOfAt` checkpoints and `minPot`; its vault hard NAV is only ~$10.000136 and its launch curve holds $0.099 USDG, so it has no current extraction. Its existence confirms the old V2 BasketDistributor snapshot defect and the intended fix.

## Bug / root cause

`BasketDistributor` (V2, source `contracts/src/BasketDistributor.sol`, deployed by BasketFactory2) snapshots holders in paginated batches:

```solidity
function snapshotBatch(uint256 count) external nonReentrant {
    if (phase != Phase.Snapshotting) revert WrongPhase();
    ...
    for (uint256 i = cursor; i < end; i++) {
        address holder = basket.holderAt(i);
        if (excluded[holder] || _seen[cycleId][holder]) continue;
        _seen[cycleId][holder] = true;
        uint256 balance = basket.balanceOf(holder);   // LIVE balance, not a checkpoint
        if (balance == 0) continue;
        _holders.push(holder);
        _bals.push(balance);
        elig += balance;
    }
    ...
}
```

The dedupe `_seen[cycleId][holder]` only prevents the **same address** being counted twice; it does not prevent the same economic balance moving to a fresh address between batches. `BasketToken2` maintains `_holders` with a swap-remove/write-append registry (`_refreshHolder`). If a holder that has already been snapshotted transfers its entire balance to a fresh address, the token removes the sender, moves the last holder into the sender's old array slot, and appends the fresh recipient at the end. The next `snapshotBatch` can then snapshot the fresh recipient with the same balance, while the last holder that was swapped forward behind `cursor` is never snapshotted at all.

For an attacker with two addresses `A` (large) and `L` (small, last in registry), and a victim holder `H` before them:

1. `startCycle()` fixes the pot.
2. Snapshot `H` and `A` (cursor now past `A`, while `L` is still at the last index).
3. `A` transfers its full balance to fresh `B` (`A` removed; last holder `L` swap-moves behind `cursor`; `B` appended at end).
4. Snapshot `B`: `A`'s old balance is counted again; `L` is missed. `eligible = H + A + B`, not the true holder balances `H + B + L`.
5. `distributeBatch` pays `A` and `B` pro-rata from the inflated snapshot; the attacker receives more than their actual share while `L`'s share is redistributed to snapshotted holders.

Because the contract is immutable and `snapshotBatch` is permissionless, this is an unprivileged attack. It does not require any role, signature, oracle, or victim transaction beyond the attacker's own mint/transfer/snapshot calls. The Trench family deployed later (`BasketDistributor` in the TrenchFactory verified sources) explicitly fixes this pattern by reading `balanceOfAt(holder, snapBlock)` and `balanceOfAt(holder, prevSnapBlock)` and taking the minimum, making every batch read one consistent past block; the old V2 distributor has no such checkpoints and falls back to live balances permanently.

## Current-state economics (block 143614000): real defect, currently below break-even

`test_currentPot_doubleCountIsNotRealizable` runs the full attack against the deployed VMAG basket/distributor at the pinned block using real `BasketToken2.mint` (constituents supplied at fair value via `deal`; public capital model). It mints 3 VMAG net (`gross = 3.009027... VMAG`, real 30 bps fee paid in VMAG), splits `A=~2 VMAG` / `L=1 VMAG`, runs the snapshot transfer sequence, distributes, and redeems `B+L` back to constituents:

| Item | Value |
|---|---:|
| VMAG mint gross / net | ~3.009027 / 3.000000 VMAG |
| Mint fee (VMAG) / value at nav | 0.009027081243731193 VMAG / **$0.643735564254122878** |
| Pot at pin | 145,571 raw = **$0.145571** |
| Snapshot eligible | 8.985000000000000002 VMAG |
| Fair eligible (H + B + L) | 7.985000000000000001 VMAG |
| Attacker USDG payout | 64,806 raw = **$0.064806** |
| Fair payout | 54,691 raw = **$0.054691** |
| Extra over fair | 10,115 raw = **$0.010115** |
| Net USD value (payout − fee, ticket none) | **−$0.578929564254122878** |

The current pot cannot cover the minimum mint fee for the two-arm setup (and gas). VMAG has no DEX liquidity (`holderCount=1`, only holder `0x0a13...` holds all 4.985 VMAG above dust; fee recipient holds the tiny remainder), so a real attacker must mint (paying the 0.3% fee and acquiring seven stock constituents) or acquire tokens from the holder; no permissionless source of ≥2 VMAG is free. Therefore the bug is **not immediately profitable at block 143614000**.

## Trigger / modeled future state

The V2 distributor is the designed sink for every `BasketToken2.rebalance` surplus: `rebalance` sweeps any USDG above the pre-trade balance to the immutable distributor. Any token holder who acquires ≥2 VMAG can run the attack once a distributor's pot exceeds break-even. For the current VMAG parameters (H=4.985 VMAG, minShare=1e18, 30 bps fee, nav ≈$71.31/VMAG), the attack's share of pot with A≈2/L=1 is **44.52%** and the fee is $0.643736, so the gross break-even pot is **≈$1.446**; including the test's ~5.1M gas at pin baseFee 20,000,000 wei (0.02 gwei) and ETH ≈$1,470 (≈$0.15), break-even is **≈$1.6–$1.8**. The Trench fixed distributor is not vulnerable; only live/remaining V2 distributors are.

`test_futureTrigger_pot2USD_doubleCountIsProfitable` models this trigger by adding USDG to the deployed VMAG distributor until pot = **$2.00** (2,000,000 raw; a future `rebalance` sweep would do this) and runs the identical deployed-code sequence:

| Item | Value |
|---|---:|
| Pot target | 2,000,000 raw = **$2.00** |
| Snapshot eligible / fair eligible | 8.985 / 7.985 VMAG |
| Attacker payout | 890,372 raw = **$0.890372** |
| Fair payout | 751,408 raw = **$0.751408** |
| Extra over fair | 138,964 raw = **$0.138964** |
| Mint fee value | $0.643735564254122878 |
| Net USD value before gas | **+$0.246636435745877122** |
| Net after ~5.1M gas at pin base fee (~$0.15) | **≈+$0.10** |

Lower-fee V2 baskets can have lower break-even when their distributors receive surplus: VBILL (`0x1105E9...`) has `mintFeeBps=10` (0.1%) and nav 503.5534 USD / 5 VBILL = ≈$100.71/VBILL, so a future VMAG-style pot above roughly $0.7–$1.0 plus gas would make a VBILL distributor exploitable; its current distributor USDG balance is 0. VVIRT/VCT have 30 bps and 0 current balance. A future rebalance of any V2 basket that sweeps ≥~$1.3–$1.8 (or less for VBILL) into its distributor is the named trigger.

## Path (future trigger)

1. Acquire 7 VMAG constituent tokens worth input; approve VMAG basket. (Attacker may use a flashloan of constituents or own capital; the fee is charged in kind as VMAG.)
2. `basket.mint(gross, A)` with gross = 3.009027... VMAG for 3 VMAG net (A receives ~2 VMAG after transferring 1 VMAG to L; `L` must be a separate address that remains last in the holder registry).
3. Wait for/observe a V2 rebalance sweep that raises `distributor.pot` (USDG balance) above break-even; `canStart()` is true once `nextDistribution` has passed and balance > 0.
4. `dist.startCycle()`; `dist.snapshotBatch(1)` for H; `dist.snapshotBatch(1)` for A while holderCount > cursor (L remains last).
5. Transfer A's full VMAG to fresh B; `dist.snapshotBatch(1)` snapshots B while L is missed; phase becomes Paying.
6. `dist.distributeBatch(10)` pays H, A, and B; attacker receives `pot * A/(H + 2A)` (at A≈2, H=4.985: 44.52% of pot) instead of the fair `pot * (B+L)/(H+B+L)` (37.60% at B=2,L=1).
7. Redeem B and L's VMAG back to constituents; the only capital loss is the 30 bps mint fee (plus gas and any constituent swap costs). Trench/POL/none of the other Vimen contracts are involved.

## PoC and reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_14/work/vimen/fuzz
set -a; . [local-workspace]/.env; set +a
RPC="https://lb.drpc.org/ogrpc?network=robinhood&dkey=$DRPC_API_KEY"
forge test --fork-url "$RPC" --fork-block-number 143614000 \
  --match-test 'test_currentPot|test_futureTrigger' -vv
# expected: currentPot net -578929564254122878; futureTrigger pot 2 USD net +246636435745877122
```

Additional deployed-code tests (same fork): `testFuzz_vmagMintRedeemNoProfit` (VMAG mint/redeem round-trip), `testFuzz_trenchVaultDepositRedeemNoProfit` (TrenchIndexVault deposit/redeem), `testFuzz_trenchCurveRoundtripNoProfit` (SRV curve buy/sell), and `test_knownPositive_vulnerableMockDetected`. The fork block header hash matches on `rpc.mainnet.chain.robinhood.com` and `robinhood.drpc.org`; historical storage is served by dRPC.

## Risks / caveats

- **Current-state gate:** at pin, pot $0.145571 < gross break-even ~$1.446 (+gas ~$0.15); the finding is conditional on future V2 rebalance surplus. The attacker does not need to hold capital while waiting; they can mint only when the pot is large enough. The trigger is a permissioned agent rebalance (any holder can observe `Rebalanced`/distributor balance), not an unprivileged action.
- **Constituent acquisition/slippage:** VMAG has no DEX pool; a real attacker must mint from seven stock tokens (or buy/hold them). Mint fee is fixed at 30 bps; stock acquisition/swap fees and redemption rounding add cost, so the real break-even pot is higher than the fee-only figure.
- **Gas/base fee:** Robinhood Chain base fee at pin is 20,000,000 wei (0.02 gwei); the deterministic sequence used ~4.9–5.1M gas, ≈$0.15 at ETH ≈$1,470. At higher gas/ETH, break-even rises.
- **Minimum holder balance:** `minShareBalance=1e18` means both A and L must each receive ≥1 VMAG; the two-arm setup requires ≥2 VMAG net, and A must be larger than L for a positive weight gain. A single-address or equal-balance transfer does not profit (the swap-remove missed holder offsets the duplicate).
- **Old V2 distributors are immutable; Trench is fixed:** the later Trench distributor reads checkpointed balances at a single past block and takes min(snap,prevSnap), so the same attack cannot be applied to Trench tokens/vaults. Only the six old V2 distributors can be exploited, and only VMAG currently holds a pot.
- **Admin/privileged paths rejected:** Safe 1-of-1 owner can raise caps/exclude addresses/change registries, but cannot touch basket principal; no admin path is relied on here.

## Suggested mitigation

- Upgrade/replace the old V2 BasketDistributor with the checkpointed variant used by Trench (`balanceOfAt` at a single `snapBlock` fixed at `startCycle`, with `prevSnapBlock` seniority) so moving balances between batches cannot double-count and same-block depositors cannot strip the pot.
- If immutable V2 distributors cannot be replaced, at minimum have BasketToken2 stop exposing live `balanceOf` as the snapshot source (or have the distributor read a per-cycle checkpoint set in `startCycle`), and remove the swap-remove dangling-last-holder behavior by snapshotting every holder at one block.
- For existing live VMAG distributor, consider whether future rebalance surplus should be paused/swept to a patched distributor; the current pot $0.145571 is below break-even and does not justify an emergency action on its own.
