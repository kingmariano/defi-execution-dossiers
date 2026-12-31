# EX-422 dossier reconciliation

| Item | Dossier claim (pin 104481076) | Fresh live observation (pin 104491104, 2026-12-31T00:20:30Z, hash 0xe0290e44ae86b673d8e18b2015ce54f43c79c11691d279de123eb331ac28a7a9) | Difference |
|---|---|---|---|
| Chain | Avalanche C-Chain 43114 | `eth_chainId` = 0xa86a = 43114; basefee 20,000,000,000 wei; gasPrice 20,000,000,150 wei | confirmed |
| Pin block | 104481076 | 104491104 (+10,028 blocks; ~4.25h later on fresh price reference) | state unchanged |
| sFUSD USDC.e balance | 101,194 raw | 101,194 raw | identical |
| sFUSD code | source verified; not codehash in prose | runtime **8,046 B**, keccak `0xf8d25c25025b1bef96087102b7f326cec73fe66c61202638034d92052ed097b6` | live code verified |
| sFUSD owner / claimDelay / redemptionFee / totalSupply | 0x57E0... / 2,592,000 / 10 / 14,464,424.410895323121317623e18 | same exact values | identical |
| FUSD/MIM pair reserves | 2.610088 MIM / 600.2248 FUSD | 2.610088891613253947 MIM / 600.224791746412261893 FUSD | identical |
| Router quote 1.3e12 wei AVAX -> FUSD | 106,719,993,652,290,979 raw (0.10672 FUSD) | 126,602,390,799,659,581 raw (0.12660 FUSD) | +18.6% more FUSD for same AVAX (WAVAX/MIM pair state changed; MIM/FUSD same) |
| Minimum burn / max claim | Dossier probe burns 0.10129 FUSD -> 101,188 raw, leaves 6 raw; says "slightly larger burn up to balance would capture ~101,193 raw minus 6 raw dust" | Exact min burn for full 101,194 raw claim = **101,295,295,295,295,296 raw FUSD** (0.1012952953 FUSD) -> floor = 101,194 raw; fresh fork drains sFUSD USDC.e 101,194 -> 0; cost via router = **1,040,093,555,581 wei AVAX** (0.0000010401 AVAX) | Dossier understates max by 1-6 raw USDC.e; true max claim = 101,194 raw, contract drained to 0 |
| Gas | 622,587 (5 txs incl intrinsics) at 20 gwei | Fresh fork 615,831 (swap 233,632, approve 68,407, mint 107,908, burnToRedeem 118,426, claim 87,458) at 20.00000015 gwei | -6,756 gas (lower) |
| Prices | AVAX $5.511504, USDC.e $0.999671, WAVAX $5.501648 | AVAX **$5.718**, USDC $0.999789, ETH $1,620.66 | AVAX +3.75% |
| Gross | 101,188 raw = $0.101155 | **101,194 raw = $0.101173** | +$0.000018 (full drain) |
| Gas cost | $0.068505 at 20 gwei/$5.5016 | **$0.070426** at 20 gwei/$5.718 | +$0.00192 |
| Swap cost | $0.00000715 (1.3e12 wei) | **$0.00000595** (1.04009e12 wei) | negligible |
| Net on Avalanche | +$0.032642 | **+$0.030740** | -$0.00190 due AVAX price |
| Break-even | gas <=29.53 gwei or AVAX <=$8.12 | gas <=**28.73 gwei** or AVAX <=**$8.21** | slight change from price/gas |
| Flashloan | "Flash loan not usable/needed" | Live Aave V3 Avalanche Pool code 2,400 B premium 5 bps, aWAVAX holds 10.15M WAVAX; Balancer V2 Vault code 24,512 B, 0 bps, 1,548.52 WAVAX, FUSD balance 0, sFUSD balance 0; atomic repayment impossible due 30-day claimDelay; acquisition-only dust $0.00000595 | dossier conclusion correct; hypothesis proof added |
| Bridge/repatriation | Dossier says "no bridging" and ignores treasury route | Live ETH->AVAX quotes fixed fees+gas ~$0.20+ > $0.10117 gross; exit/repatriation $0.101 below bridge/CEX minimum | Dossier omitted mandatory cross-chain funding/repatriation; all-in negative |
| Assignment pinned_block | 104481076 | fresh 104491104 used | state unchanged |
