# EX-353 dossier vs fresh live state reconciliation

| Item | Dossier (block 76390000) | Fresh live pin 77058887 | Difference |
|---|---|---|---|
| Block/time | 76390000 hash 0x3b9251... timestamp 1798468375 | **77058887** hash 0xf3fd60c51b99ec93aa12a6bb40799d5fa757267d57eca65427395b8c10395072 timestamp 1798602153 = 2026-12-30T03:42:33Z | chain advanced 666,887 blocks; state re-read at fresh pin |
| FOMOO rewards code | 24,562 B, codehash 0xb46bbf7d... (truncated) | 24,562 B, exact keccak 0xb46bbf7dd8e67bac1d532558831d6e2744c3561260a2f82e076955a182d11d92 | match |
| Rewards WETH / fillable | 195,090,901,688,071 wei; fillableFor(0) equal | **unchanged 195,090,901,688,071 wei**; fillableFor(0)=195,090,901,688,071; MIGGLES balance 0; basketSize 1; slot0 MIGGLES weight 10000; convertHopCount 1 | **still live/unfilled**, same payout |
| V2 pair reserves | WETH 86,562,491,121,453,356,737 / MIGGLES 115,127,193,257,754,252,816,287,346 | WETH 87,206,323,662,512,299,020 / MIGGLES 114,435,390,206,021,529,009,224,124; pair balances == reserves (no pending donation) | reserves changed by ordinary trading; exploit still works |
| PoC amountIn (30 MIGGLES) | 22,624,450,445,394 wei | 22,930,516,326,754 wei | +306,065,881,360 wei (~$0.00047) due reserve drift |
| PoC required MIGGLES | 10,710,419,951,991,329,250 | 10,642,776,722,011,033,734 | -67.64 MIGGLES due reserves |
| PoC weth_profit | 172,466,451,242,677 wei | 172,160,385,361,317 wei | -306,065,881,360 wei |
| PoC mig_left | 19,289,580,048,008,670,750 | 19,357,223,277,988,966,266 | +67.64 MIGGLES |
| ETH/USD | $1538.71 (BaseStonk API) | Chainlink ETH/USD feed 0x7104... answer 154,285,486,348 = **$1542.85486348** at pin | +$4.15 |
| Payout USD | ~$0.30019 | 0.000195090901688071 WETH = **$0.300997** | slightly higher price |
| Net before gas | ~$0.2877 | optimal exact-out MIGGLES cost 8,134,810,803,498 wei ($0.01255) -> **$0.28845** before gas; with test buy-30 path $0.28831 | dossier omitted gas/bridge; corrected all-in net ~$0.2324 (max-fee gas) / ~$0.254 (base-fee gas) |
| Flashloan | "no flash loan required if attacker has capital" (2000 WETH donation) | **Morpho Blue Base 0xBBBB... flashLoan(2000 WETH) fee 0** works; fork test test_morpho_flashloan PASS: 2000 WETH principal returned, WETH gain 172,160,385,361,317 wei. Live Morpho WETH balance 93,931.305713865969714167 WETH | dossier missed zero-fee Morpho flashloan and capital requirement >$500 |
| Sibling scan | "other fillable slots much smaller or blocked: TOOTSIEROLL ~$0.173, JESSE ~$0.576, COBIECAP ~$41" | 959 rewards distributors enumerated; 90 have basketSize>0; 87 reverts (no basket). Largest fillable: COBIECAP 2x20.545307 USDC = $41.0906 but fillBasket reverts **EmptyRoute** (pairQuoteIssuer=0, payoutQuoteIssuer=0); JEWELS 2.092156 USDC also **EmptyRoute**; PAYD 6303.969009 BSTONK ≈$1.558 (hops=2, <$5); JESSE 0.287957 USDC; FOMOO $0.301; MSM BYEMONEY 6901.59 * $3.434e-8 = $0.00024 | dossier scan missed/undervalued PAYD/JEWELS; none >$5 reachable |
| Bridge | not evaluated | Across at 195,090,901,688,071 wei -> `AMOUNT_TOO_LOW`; minimum ~0.0004 WETH; fee at 0.0004 WETH = 10,716,167,685,105 wei ($0.01653); canonical bridge 7d+L1 gas | dossier omitted repatriation; all-in net ~$0.2324 << $5 |
