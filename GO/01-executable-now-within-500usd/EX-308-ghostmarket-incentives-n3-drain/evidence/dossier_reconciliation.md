# EX-308 dossier vs fresh live reconciliation

| Item | Dossier | Fresh live | Difference |
|---|---|---|---|
| Pinned height | 16,088,519 (hash 0x3b6eca79...) | 16,135,635 (hash 0x48bb5009...), block header time 1798595153029 = 2026-12-30T01:45:53Z | +47,116 blocks elapsed; contract/token state unchanged |
| Incentives contract | 0x77ea9103..., update counter 5, NEF checksum 595538273 | same hash, update 5, checksum 595538273; NEF script sha256 71fc6a51... | unchanged; script hash matches dossier NEF script |
| GM token | 0x9b049f12..., update 4, decimals 8 | same, update 4, decimals 8, totalSupply 100,000,000 GM | unchanged |
| Incentives GM balance | 150,427,956,327 raw = 1,504.27956327 GM | exactly 150,427,956,327 raw = 1,504.27956327 GM | unchanged; lastupdatedblock 6,328,211 |
| isPaused | false | false | unchanged |
| Drain simulation | HALT, stack true, Transfer(Incentives,0x1122...,150427956327), gasconsumed 166,781 | same fresh HALT, stack true, Transfer(Incentives,0x1122...,150427956327), gasconsumed 168,777 | gas +1,996 datoshi; balance same |
| Negative controls | not reported | direct GM.transfer(from=Incentives) => HALT false, no event; nep17Transfer(from=attacker) => HALT false, no event | confirms bug path specifically requires Incentives as caller/from |
| GM/FLM reserves | 55,193.5679644 GM / 488,278.96783214 FLM | exact same reserves; token balances match | unchanged |
| FLM/GAS pair | dossier did not quote; used CoinGecko FLM=$0.00053932 | pair 0x171d791c... reserves 4,732.07085634 GAS / 6,991,266.55237827 FLM; on-chain implied FLM ~$0.000566 GAS value at GAS $0.837 | dossier used external FLM price lower than live DEX exit |
| Gross exit | 12,954.78 FLM ≈ $6.96 after 0.3% fee | Router.getAmountsOut(150427956327,[GM,FLM,GAS]) => 12,916.94256978 FLM => 8.70063627 GAS; at Binance bid $0.837 => $7.2824 gross before CEX trade fee | fresh route is a 2-hop swap; dossier only valued GM->FLM at CoinGecko price |
| Gas cost | 0.00166781 GAS (~$0.0014) | drain 0.00168777 GAS + conservative 0.05 GAS budget for drain+2 swaps (~$0.042); network fee per byte 20 datoshi; policy exec factor 1 | still dust |
| Net profit | ~$6.95-$7.18, omitting bridge/CEX-fixed costs and using external FLM price | After Binance GAS withdrawal fee 0.05 GAS, trade fees 0.1%, USDT ERC20 withdrawal 0.60 USDT, L1 gas ~$0.05, N3 gas 0.05 GAS: **$6.52 net** | dossier overstated and omitted fixed off-ramp costs; still GO (>$5) |
| Siblings | listed EVM legacy, GFUND/BANK/Exchange latent checks | fresh balances confirm GFUND 7,426,163.22 GM / BANK 33,625.43 GM / Exchange 53.55 GM; no new unprivileged path; EVM ERC20Incentive source has no sweep | no sibling drain identified |
