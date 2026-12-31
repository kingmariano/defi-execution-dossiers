# EX-147 calculations (pin 74786291, 2026-12-24T21:35:28Z)

## Guaranteed 4-join Sybil
- Join fees 101.0+101.5+102.01+102.52=407.03 BITCOIN; proposal fee 25.7575; total 432.7875 BITCOIN
- Treasury 402.6 + 70%% joins 284.921 + proposal fee 25.7575 = drainable 713.2785; net 280.491 + referral 7.65075 + claims 8.807925 = 296.949675 BITCOIN
- Final BTC 729.737175; Slipstream buy 432.7875 BTC = 0.002202169357015041 WETH; sell 729.737175 BTC = 0.003660333000542414 WETH; net 0.001458163643527373 WETH = $2.2543
- Base gas est 0.0325 USD (3500000 gas @ 6000000 wei + L1 upper) => net after gas $2.2218; min capital $3.4441

## Apathy 1-join upper bound
- Fees 101.0+25.375=126.375 BTC; drainable 498.675; net 372.3 BITCOIN
- Buy 126.375 BTC = 0.000643094642490999 WETH; sell 498.675 BTC = 0.002500860455090582 WETH; net 0.001857765812599583 WETH = $2.8721; after gas $2.8609

## Race losses vs live proposal 2
- Prop2 first adjusted: -80.400325 BITCOIN = -$0.6294
- Prop2 after propose: execute reverts, locked loss -416.328825 BITCOIN = -$3.2590
- Maturity 3 days exact (createdAt+259200; delay 86400 subsumed since quorumReachedAt=createdAt)