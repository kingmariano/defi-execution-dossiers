# EX-288 live-pin calculations (block 114731770, 2026-12-30T01:35:20Z)

## 1. Realized drain at fresh pin (fork-tested)

- 48 CREATE2 children: 47 × 5 FPP → 20,750 MERY each = 975,250 MERY; last child 1 FPP → 4,150 MERY + 4 FPP → 220 CORGIAI.
- Total drained: **979,400 MERY** + **220 CORGIAI**; pools left 2,650 MERY / 61,900 CORGIAI.
- VVS router `getAmountsOut` at pin and fork swap agree:
  - 979,400 MERY → USDC raw `1174117` = **$1.174117**
  - 220 CORGIAI → USDC raw `3868` = **$0.003868**
  - **Gross USDC realized = $1.177985** (`usdc_out_units=1177985` in dry-run).

## 2. Gas (live pin)

- `eth_gasPrice` = **378.75 gwei**; baseFee 375 gwei.
- Fresh fork measurement: deploy sweeper 826,691 + attack 22,277,999 + exit swaps 349,182 = 23,453,872 execution gas; add intrinsic conservatively → **23,600,000 gas**.
- Cost = 23.6M × 378.75 gwei = **8.9385 CRO**.
- CRO price from VVS WCRO/USDC quote: 1 WCRO → 31,262 raw USDC = **$0.031262/CRO**.
- Gas USD = 8.9385 × 0.031262 = **$0.279435**; plus 0.001 CRO swap = $0.000031.
- **On-chain net = 1.177985 − 0.279466 = $0.898518.**

## 3. Maximum possible pool value (decisive < $5 proof)

Even ignoring all gas, selling every token in every enabled pool at live VVS quotes:

| Pool | Live balance | VVS sale to USDC |
|---|---:|---:|
| MERY `33423211` | 982,050 MERY | $1.177274 |
| CORGIAI `76523211` | 62,120 CORGIAI | $1.092272 |
| PPFT `32165789` | 6,934,020 PPFT | $0.324415 |
| xPPFT `32168512` | 53,615 xPPFT | $0.578643 |
| **Total** | | **$3.172604** |

Disabled pools: WCRO `73261580` balance 0; MOON `55332117` balance 0 (and both disabled).
Therefore **no size or optimization can reach $5**: total gross is $3.17, and
draining CORGIAI/PPFT/xPPFT is gas-negative per extra child (e.g. CORGIAI marginal
child 457,221 gas = $0.005414 vs 275 CORGIAI = $0.004835, net −$0.000579/child).

## 4. Cross-chain all-in (ETH treasury)

Using saved Relay quotes (`bridge_quotes_relay.json`):

- **ETH → Cronos:** 0.0005 ETH ($0.772619) → 23.484220476548887281 CRO (out $0.735573, impact $0.037046).
- Spend 8.9395 CRO gas+swap → leftover 14.544720 CRO → swap to USDC ≈ $0.453333.
- USDC total on Cronos = $1.177985 + $0.453333 = **$1.631318**.
- **Cronos → ETH:** Relay 2 USDC → 1.958611 USDC (fee $0.037801; 10 USDC → 9.917073, fee $0.0651). Subtract $0.037801 → **$1.593517**.
- Net vs $0.772619 ETH spent = **+$0.820898** before Ethereum L1 tx gas. Including L1 submission gas lowers it further.
- **All-in net now ≈ $0.82**; best-case on-chain net if CRO already held ≈ **$0.90**. Both < $5.

## 5. Minimum capital

- Principal: 0.001 CRO swap ($0.00003) + 48 wei PPFT dust; gas ~8.94 CRO ($0.2795).
- Practical ETH-treasury funding quote at 0.0005 ETH = **$0.7726** (fits $500 budget).
- Shortfall vs $500: none; failure is economic (<$5), not capital.
