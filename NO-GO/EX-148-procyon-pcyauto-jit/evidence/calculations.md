# EX-148 calculations — Procyon PCYAutoCompound (Cronos)
Pinned fresh block **113833000** (hash `0x1aa91ec7...c1d55f`, 2026-12-24T19:48:52Z), RPC `https://cronos.drpc.org` raw state in `live_state_pin.json`.

## Live state
- Vault `balanceOf` = 5,126.212783276185824951 PCY; `totalShares` = 1,057.328372202225690325; pps = 4.848269391087276338 PCY/share.
- Pending MasterChef rewards = **222,152.548921018567786695 PCY** (dossier pin 221,772.593149...; +379.955772 PCY = +0.018683 PCY/block × vault share 11.11% of pool over 183,000 blocks).
- Pairs: WCRO/PCY 6.092482539785680010 WCRO / 23,654.677405484206509757 PCY; PCY/USDC 79,188.572089823786771284 PCY / 0.725615 USDC; WCRO/USDC 39.087213555226837487 WCRO / 1.271360 USDC; TUSD/PCY 0.000732674608807555 TUSD / 0.163031715152872132 PCY (negligible).
- Gas price 378.75 gwei (base fee 375 gwei); on-chain CRO/USD 0.03252624 from WCRO/USDC; DefiLlama CRO/USD 0.03261.

## Verified economics (fork at 113833000)
| Strategy | Capital | Gross net USD | Gas (1.1M @378.75 gwei) | Net USD |
|---|---:|---:|---:|---:|
| 8 WCRO (dossier size) | $0.26021 | $0.550171 | $0.013551 | **$0.53662** |
| 500 WCRO optimized (split 31% to WCRO pair) | $16.26312 | $0.577147 | $0.013551 | **$0.56360** |
| max near $500 budget (~15,373 WCRO) | ~$500 | $0.577487 | $0.013551 | **$0.56394** |

Fork logs: `fork_fresh_8wcro.log` (pcy_bought 13,410.807203 PCY, shares 2,766.101906, pcy_received 165,422.993365 PCY, final 11.533940 WCRO + 0.435316 USDC, gas 927,635) and `fork_fresh_optimized_500wcro.log` (pcy_bought 23,369.069288 PCY, pcy_received 195,279.211097 PCY, final 503.708861 WCRO + 0.456513 USDC, gas 927,694). Conservatively add ~170k gas for separate EOA txs (notContract forbids batching via contract) => 1.1M gas.

## Sibling old vault 0x762051...
Fork test `fork_sibling_flash_controls.log`: 0.01 WCRO capital → 0.002806 old PCY bought → 0.000255 shares → 187.814144 old PCY withdrawn → sold to old pair for 0.709836338144 WCRO final. Gross gain 0.699836 WCRO = $0.022763; one-tx gas 798,945 = $0.009842; **net ≈ $0.01292**. Bounded by old pair’s 0.700584 WCRO exit reserve.

## Bridge / repatriation live quotes (LiFi via r.jina.ai, 2026-12-24 ~20:20Z)
- ETH → Cronos: 0.01 ETH → 462.578072 CRO via Relay depository, ~1 s; LiFi fixed 0.000025 ETH ($0.0384), relayer gas+service $0.0447, L1 gas est $0.0963; output worth $15.101 vs $15.38 input at quote prices => **~$0.28 loss on 0.01 ETH** (fixed costs dominate dust).
- Cronos USDC.e → ETH: 1 USDC.e → 0.000625081898 ETH via Relay depository, ~4 s; fees 0.0025 + 0.013622 + 0.020697 = $0.0368 USDC, source gas 0.240885 CRO ($0.0079), output $0.961 at quote ETH => **~$0.047 loss (4.7%) on $1**.
- Repatriating ~$0.56 profit costs ~$0.04–0.15 fixed/percentage, so net to Ethereum treasury is ~$0.2–0.5 (size-dependent) — still below $5. Initial funding of 500 WCRO ($16.26) costs ~$0.28 round-trip fixed; 8 WCRO ($0.26) is below practical fixed bridge minimum.

## Flashloanability
- Atomic 8 WCRO flashloan lender exists in principle: ProcyonPair WCRO/USDC `0x9c6b...` holds **39.087213555226837487 WCRO** at pin (ProcyonPair = UniswapV2 fork, 0.30% fee, `swap` + `procyonCall` callback); repayment 8.024 WCRO (fee 0.024 WCRO ≈ $0.00078). Target pair WCRO/PCY holds only 6.092 WCRO (<8 WCRO).
- **Blocked**: vault `deposit`/`withdraw` have `notContract` (`require(!_isContract(msg.sender))`, `require(msg.sender == tx.origin)`). Fork test `test_Control_FlashSwapBorrowerBlocked` reverts **"contract not allowed"** (`fork_sibling_flash_controls.log`). Acquisition-only flashloan same blocker. Vault shares are internal non-transferable `userInfo` accounting (no LP/receipt/PT token), no lending/collateral loop, cross-chain flashloan cannot call Cronos vault atomically. Non-atomic EOA path works with own 8 WCRO ($0.26 dust) so flashloan unnecessary. `flashloan_feasible=false`.
