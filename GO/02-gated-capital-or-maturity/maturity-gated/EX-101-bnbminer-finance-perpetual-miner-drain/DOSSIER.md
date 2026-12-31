# BNBMiner Finance — perpetual miner accrual drains the BNB pool

- **Target:** `bnbminer-finance` (queue rank 917, category Ponzi, services-tools track, wave 19 / agent 9)
- **Chain:** BSC mainnet (chain id 56)
- **Pinned block:** `141010400`
- **Verdict:** EXTRACTABLE — confidence HIGH
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_19/work/bnbminer-finance/fuzz/test/BnbMinerFork.t.sol`
- **Reproduce:** `cd research/campaigns/remaining-defi-categories/waves/wave_19/work/bnbminer-finance/fuzz && forge test --match-contract BnbMinerForkTest --fork-url https://bsc-mainnet.public.blastapi.io --fork-block-number 141010400 -vv`

## Protocol and addresses

BNBMiner Finance is a BSC "hire miners, earn BNB" Ponzi. The DefiLlama adapter
(`projects/bnbminer/index.js`, legacy path; current registry `friend-tech.js`)
points at one contract:

| Role | Address | Code | Balance at block 141010400 |
|---|---|---|---|
| BNBMiner (core) | `0xce93F9827813761665CE348e33768Cb1875a9704` | 2,495 B, verified solc 0.4.26 | `1,525,884,447,073,161,909` wei = 1.525884447 BNB |
| GooseFarmFinance (missing family, nonce 0) | `0x3f542935598ca932a4a7279e30d797aca1e110b1` | 2,495 B, verified solc 0.4.26 | `1,584,924,997,511,474` wei = 0.001584925 BNB |
| Unverified peripheral (nonce 2535) | `0x364f7a2bd832947b442f8a891b0ff7641d1eae5b` | 13,696 B, unverified | 0 wei |

Both value-bearing contracts are direct CREATE deployments from EOA
`0x5ce4c97c4ab2de8698a5ca2c277f8e2cb468e71a` (nonce 67 for BNBMiner, nonce 0
for GooseFarmFinance; nonce 2578 at the latest read). The same EOA is both
`ceoAddress` and `ceoAddress2` in both contracts. A full nonce sweep
0..2577 found no factory, proxy, or other value-holding deployment. The
GooseFarmFinance deployment is a missing deployment family that the adapter
does not list.

## Bug

`hatchEggs` converts eggs into miners with `newMiners = eggsUsed / 2,592,000`.
`getEggsSinceLastHatch` returns `min(2,592,000, now - lastHatch) * miners`.
`sellEggs` pays the curve value of all accrued eggs but **keeps the miners**
and resets `lastHatch = now`. Therefore the same miners produce `eggsUsed`
eggs again every 30 days indefinitely (GooseFarmFinance: every 1 day with
`EGGS_TO_HATCH_1GOOSE = 86,400`). There is no real yield: payouts come from
the existing BNB balance deposited by earlier participants. The contract is
insolvent by design and any fresh, unprivileged account can extract BNB from
the existing pool over time.

There is no admin sweep, upgrade, pause, or role gate involved. The only
capital requirement is a buy amount; the only timing requirement is the
30-day (BNBMiner) / 1-day (GooseFarmFinance) accrual window between sells.

## Path

1. Attacker calls `buyEggs(address(0))` with `msg.value = 0.5 BNB` (or the
   optimal 0.5 BNB at pinned state). `buyEggs` computes
   `eggsBought = calculateEggBuy(msg.value, balanceBefore) * 0.95` (5% dev fee
   to `ceoAddress`/`ceoAddress2`), then `hatchEggs` converts those eggs to
   `hatcheryMiners[attacker]`.
2. Warp/call after 30 days: `sellEggs()` computes
   `eggValue = calculateTrade(getMyEggs(), marketEggs, address(this).balance)`,
   takes 5% dev fee, pays the rest to attacker, resets `claimedEggs` and
   `lastHatch` to now, and increments `marketEggs` by the sold eggs. The
   attacker's `hatcheryMiners` remains unchanged.
3. Warp/call another 30 days and call `sellEggs()` again. The same miners
   produce `eggsUsed` eggs again, so attacker receives a second payout from
   the same principal.
4. Repeat every 30 days (or 1 day on GooseFarmFinance) to keep draining the
   pool. The curve price declines as `marketEggs` grows, but the harmonic
   series of payouts is positive and the contract pool is finite.

## Before / after state (fork at block 141010400)

BNBMiner `0xce93...`, attacker `0xA11CE` starts with 10 BNB:

| Metric | Before | After 2 cycles (60 days) | After 5 cycles (150 days) |
|---|---:|---:|---:|
| Attacker BNB balance | 10.000000000000000000 | 10.088049381960897713 | 10.504152302042020419 |
| Attacker profit | 0 | +0.088049381960897713 BNB | +0.504152302042020419 BNB |
| Contract BNB balance | 1.525884447073161909 | 1.381885097640638001 | 0.943882023871035154 |

Fork logs (PASS):

- `testForkBnbMinerExtractionTwoCycles`: profit `88,049,381,960,897,713` wei; contract `1,381,885,097,640,638,001` wei.
- `testForkBnbMinerExtractionFiveCycles`: profit `504,152,302,042,020,419` wei; contract `943,882,023,871,035,154` wei.

GooseFarmFinance `0x3f54...`, buy 0.00037 BNB, 2 × 1-day cycles:

- profit `110,220,256,512,667` wei; contract balance `1,584,924,997,511,474 -> 1,430,929,990,656,036` wei.

## Economics

BNB price at snapshot (DefiLlama coins API, 2026-12-23): **$450.82676705/BNB**.

- 2-cycle PoC: `0.088049381960897713 BNB * $450.8268 = $39.70` gross, on 0.5 BNB capital locked for 60 days (~17.6% return / 60 days).
- 5-cycle PoC: `0.504152302042020419 BNB * $450.8268 = $227.29` gross, on 0.5 BNB capital for 150 days (~100.8% return / 150 days).
- GooseFarmFinance 2-day PoC: `0.000110220256512667 BNB * $450.8268 = $0.0497` on 0.00037 BNB (~29.8% / 2 days); small absolute value but same mechanism and positive after gas.
- Gas on BSC for `buyEggs` + 5 × `sellEggs` is negligible (~0.0002–0.0005 BNB total at observed gas prices), far below the profit. No flash loan, oracle, or slippage gate; the only gate is **capital lockup + 30-day/1-day timing**. Payouts are taken from other users' existing deposits in the contract (1.525884447 BNB at pin), not from real yield.

## Risks / limitations

- The attack is time-gated (30 days per BNBMiner sell, 1 day per GooseFarm sell) and requires the pool not to be drained by competing miners first. At pinned state the pool is 1.525884447 BNB; existing miners also claim from it.
- If `sellEggs` is called with zero accrued eggs it reverts (division by zero in `calculateTrade` with `rt=0`), so the attacker must wait at least one accrual period after each hatch/sell.
- The contract is a Ponzi with no admin sweep; the deployer only receives the 5% dev fee and cannot directly take the pool. The risk is economic insolvency / perpetual-payout dilution, not a privileged rug.

## Why this is unprivileged extraction

Any account can call `buyEggs`, wait, and call `sellEggs`; no allowlist, role, signature, or admin action is needed. The second and later sell cycles are paid from the pre-existing contract balance funded by earlier users, while the attacker's principal is recovered and exceeded. This matches the services-tools track class SVC-10 (Ponzi insolvency/referral/perpetual payout) and U-02/U-04/U-05/U-11.

## Evidence / files

- `research/campaigns/remaining-defi-categories/waves/wave_19/work/bnbminer-finance/fuzz/test/BnbMinerFork.t.sol`
- `research/campaigns/remaining-defi-categories/waves/wave_19/work/bnbminer-finance/fuzz/test/BNBMiner.t.sol` (fuzz: 3000 runs each single/referral cycles; 2000 runs × 5 full cycles; known-positive double-sell control on `BNBMinerVuln` vs patched `BNBMiner`)
- `research/campaigns/remaining-defi-categories/waves/wave_19/work/bnbminer-finance/bsc/lineage_creations.json`
- `research/campaigns/remaining-defi-categories/addresses/bnbminer-finance.json`
- `research/campaigns/remaining-defi-categories/waves/wave_19/results/bnbminer-finance.json`
