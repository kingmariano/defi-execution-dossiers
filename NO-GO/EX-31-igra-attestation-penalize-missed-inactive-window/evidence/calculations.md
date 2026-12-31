# Arithmetic and caps (EX-31, pinned block 24820595)

## Live reward formula and cap
Per Challenger._applyPenalty (verified source):
- missed penalty = `floor(stakedAmount * 1 / 11520)` IGRA (capped at effective stake)
- challenger reward = `floor(penalty * 1 / 2)` = approximately `stakedAmount / 23040` IGRA.

Live stake distribution at 24820595 (43 registered attesters; `registered_attesters_live.json`):
| Status | Count | Total staked IGRA | One-penalty reward cap IGRA | USD @ $0.000914536 |
|---|---:|---:|---:|---:|
| Active (status 1) | 11 | 67,051,907.228550 | 2,910.239029 | $2.6615 |
| PendingActivation (status 2) | 11 | 45,665,939.904133 | 1,982.028642 | $1.8126 |
| PendingExit (status 3) | 6 | 4,402,351.151914 | 191.074269 | $0.1747 |
| Removed | 15 | 0 | 0 | $0 |
| **Total** | **43** | **117,120,198.284597** | **5,083.341939** | **$4.6489** |

Even if every wei of all 117,120,198.284597 IGRA staked were penalized once and captured (zero exit cost,
zero gas, zero swap fee), the reward is 5,083.341939 IGRA × $0.000914536 = **$4.6489 < $5**.
The floor operations can only reduce the reward; therefore the total per-round extraction cap is strictly
below $5 at the live price.

Single-attester maxima:
- Largest PendingActivation: `0x8337078b72e1E1EBc5E9d96Fc228d2850deD49a5`, stake 30,008,197.104133 IGRA →
  1,302.439110 IGRA = **$1.1911** gross (needs that attester to call `activate()`).
- Largest Active: `0x4145e556...` stake 27,113,068.533941 IGRA → 1,176.782488 IGRA = **$1.0762** gross
  (needs it to request and then cancel exit; currently Active, exitStart=0).
- Historical victim `0x80a6...` live stake 14,288,317.247383 → 620.152658 IGRA = $0.5672 if it transitioned again.
- Historical actual on-chain exploit reward at block 23686758: 579.294693625795684807 IGRA = **$0.529786**
  at live IGRA price (and victim penalty recorded +1,158.589387251591369614 IGRA).

## Gas / entry / exit costs
- Igra gas price at pin: 1,000,000,000,000 wei/gas = 0.000001 iKAS/gas.
- Historical exploit tx 0x8408... gasUsed = 204,478; effectiveGasPrice 1.5e12 wei → 0.306717 iKAS
  (≈$0.00642 at live iKAS $0.020917). At current gas price the same gas = 0.204478 iKAS = **$0.00428**.
- Native iKAS entry via Kaspa L1: minimum 10 KAS per KAT Bridge UI / 100 KAS per Igra protocol docs
  (UNVERIFIED exact live min; worst-case 100 KAS ≈ **$2.09**, 10 KAS ≈ $0.209). The value is not burned;
  leftover iKAS can be swapped to USDC and bridged out with the same Hyperlane fee.
- Exit: IGRA/WiKAS pool `0xe3ec...` reserves 13,265,223.222 IGRA + 579,776.292 WiKAS (≈$24,259 TVL at
  live prices); USDC/WiKAS pool `0x7826...` reserves 61,594.411 WiKAS + 1,281.68 USDC (≈$2,571 TVL).
  Selling the maximum 5,083.34 IGRA is ~0.038% of IGRA reserves; 0.3% swap fee + tiny price impact.
- Hyperlane USDC route Igra→Ethereum: 0.1% token fee + `quoteGasPayment(1)` = 4.524560555519574 iKAS =
  **$0.09464** at pin; ~2–5 min; validator set 6/9 on Ethereum (per Igra docs).
- KasExitBridge: min 10,000 KAS (~$209), max 250,000 KAS, fee 0, 25 exits / 1,000,000 KAS per 86,400
  blocks, manual multi-sig 48–72h — unusable for $0.53–$4.65 rewards.
- Best-case all-in net if all 5,083 IGRA could be captured at once:
  gross $4.6489 − swap/Hyperlane/gas ≈ $0.11–$0.15 − entry/swaps ≈ $4.40–$4.45 (order-of-magnitude),
  still < $5; and one-round capture across all attesters is impossible without 28 separate external
  transitions (17 non-active attesters plus 11 active would need exit+cancel).

## Loopability / timing
- No trigger at pin; 0 status-change events since block 24047103 (last lifecycle event), 0 in
  24779824..24820595 (40,772 blocks ≈ 12.6 h at 1.111 s/block).
- If a transition occurs: eligible l2 window age 257..512 blocks (~4.8–9.5 min at 1.111 s/block);
  cooldown 2700 blocks (~50 min) per attester. Once a victim is Active and its prior inactive window is
  eligible, the challenger has at most ~512 blocks (~9.5 min) before the last inactive window ages out
  (only ~1 penalty per transition per victim).
- Incumbent challenger `0x97efb8a5...` executed the only prior transition exploit at block 23686758
  (10 blocks after victim cancel at 23686748) for 579.294694 IGRA, and remains active (3 penalties in
  the 40,772-block live scan).
