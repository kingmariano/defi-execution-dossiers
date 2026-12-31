# EX-69 exact arithmetic (pinned Base block 73560201, ts 1797902415, ETH $1,477.8643964)

## Deployed curve
Old `0x7b4b…` `getPrice(s,a) = (Σ_{i=s}^{s+a-1} i²) * 1e18 / (4000 * bit_length(s))`.
- `getPrice(1,1)=0.00025 ETH`, `getPrice(2,1)=0.0005`, `getPrice(1,2)=0.00125` (sum of singles = `0.00075`). Spread `0.0005 ETH` gross at the 1→2 bit-length jump.
- Fees are 5% protocol + 5% channel on each leg (`getBuyPriceAfterFee`/`getSellPriceAfterFee` verified live).

## Optimized cycle schedule (single atomic constructor tx)
For a cycle of n shares bought one at a time from supply 1 then sold in one call:
`B = Σ_{i=1..n} i²/(4000*bit_length(i))` gross buy; `S = (Σ i²)/4000` gross sell (bit_length(1)=1).
Attacker profit `P = 0.9S − 1.1B`; contract loss `L = 0.95S − 1.05B = P + 0.05(B+S)`; cycle feasible iff current contract balance ≥ L.

| Cycle | n | Gross buy B (ETH) | Gross sell S (ETH) | Profit P (ETH) | Contract loss L (ETH) |
|---|---:|---:|---:|---:|---:|
| 1 | 4 | 0.003208333333333333 | 0.0075 | 0.003220833333333335 | 0.00375625 |
| 2 | 3 | 0.001875 | 0.0035 | 0.0010875 | 0.00135625 |
| 3 | 2 | 0.00075 | 0.00125 | 0.0003 | 0.0004 |
| 4 | 2 | 0.00075 | 0.00125 | 0.0003 | 0.0004 |
| **Total** | | | | **0.004908333333333335** | **0.005912500000000001** |

- Start contract balance `6,142,083,333,333,333 wei`; residual after 4 cycles `229,583,333,333,332 wei`.
- Stop condition: no further profitable cycle fits residual (`min L` = `0.0003875 ETH` on channel 2 supply 3 or `0.0004 ETH` on channel 1; both > residual). All 4 cycles in one tx are in the same block, so channel-fee accounting does not credit the attacker; `sellShares` pays `0.9*S`.
- Working capital needed = first cycle cost (`0.003529166666666665 ETH`) because cycle 1 returns `0.00675 ETH`, self-funding cycles 2–4. Fork proof (`evidence/fork_test.log`): `atom_net_profit_wei=4908333333333335`, `atom_contract_loss_wei=5912500000000001`, `atom_residual_wei=229583333333332`, `atom_supply=1`, `atom_bal=0`.

## Dossier reconciliation
- Dossier 15 × n=2 cycles: `15 × 0.0003 = 0.0045 ETH`, contract loss `15 × 0.0004 = 0.006 ETH`, residual `0.000142083333333333 ETH`. Reproduced exactly in `test_dossier15Cycles`.
- Optimized schedule 4,3,2,2 yields `0.004908333333333335 ETH` (+0.000408333333333335 ETH, +9.07%) and residual `0.000229583333333332 ETH`. Dossier's claim that larger power-of-two boundaries are proportionally better ignores 10% fee drag: from supply 7/8 the fee cost exceeds the spread; only the 1→2 boundary with n=4/3/2 cycles is positive at this size.

## USD and costs
- Profit USD = `0.004908333333333335 × 1477.8643964 = $7.253851`.
- Base gas: dry-run estimated `806,976` gas; max fee `11,000,000 wei` (base 5,000,000 + priority 1,000,000) ⇒ `8.876736e12 wei`; GasPriceOracle `getL1Fee(bytecode)` = `3,454,004,306 wei`; total gas `0.00000888019 ETH = $0.01313`.
- Bridge (Relay live quotes): `0.0038 ETH → 0.003783588858705364 ETH` on Base (relayer `0.0000164111413 ETH` + gas `0.0000044097 ETH`), and return `0.0087 ETH → 0.008680755605990671 ETH` (relayer `0.000019244394 ETH` + gas `0.0000002437 ETH`); scaled to actual `0.00868` Base balance, total bridge+funding gas cost ≈ `$0.058` and final mainnet ETH ≈ `0.008664 ETH`.
- **Net after Base gas + bridge ≈ `$7.181`** (`0.004859 ETH` net gain vs 0.0038 funding input).
- Minimum capital: `$5.229` on Base (`0.003529167 + 0.00000888 ETH`); `$5.260` including funding quote fees. Fits `$500` with `$494.74` headroom.
