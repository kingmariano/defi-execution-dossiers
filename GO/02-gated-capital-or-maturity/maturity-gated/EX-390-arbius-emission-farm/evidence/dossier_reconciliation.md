# EX-390 dossier vs fresh live state

Pin: fresh Arbitrum One block `537958746` (hash `0x4aaa039bf5f51654bdcdf477fea3155cbb7a3a8e0a1335a0ae75fb4d44b09d68`, timestamp `1798608819` = 2026-12-30T05:33:39Z). Dossier/CI pin `537575236` / `537586276`.

| Item | Dossier / CI | Fresh live | Difference / finding |
|---|---:|---:|---|
| Engine proxy / impl codehash | proxy 2227 B, impl 24175 B | same sizes & codehashes (`0x4d9be648…`, `0x17c0f848…`) | unchanged |
| Engine AIUS balance | 277,404.010287970022081762 | 277,404.010287970022081762 | 0 |
| veRewards | 7,793.044465535409960286 | 7,793.044465535409960286 | 0 |
| accruedFees / totalHeld | 4,502.3268566 / 1.0468 AIUS | 4,502.3268566 / 1.0468 AIUS | 0 |
| getReward | 44.934986503739102020 | 44.934986503739102020 | 0 (diffMul capped at 100; pseudoSupply unchanged) |
| getPsuedoTotalSupply | 330,390.080977565387878524 | 330,390.080977565387878524 | 0 |
| getValidatorMinimum | 792.936 at pin (795.336 in CI after distorting 1000 AIUS funding) | 792.936194346156930909 | dossier conflated CI 795.336 with live; 800 stake still clears by 7.06 AIUS |
| MasterContesterRegistry | masterContesters empty | `getMasterContesters()=[]`, masterContesterCount=1; submitContestation reverts NotMasterContester | unchanged |
| AIUS price | $0.06803258 DefiLlama / $0.06715 DexScreener | on-chain Uni V3 1% spot $0.06847; DexScreener $0.06731; DefiLlama $0.07667 | dossier's DefiLlama quote stale; use on-chain Quoter quotes |
| ETH price | ~$3,000 used for gas | Chainlink $1,568.1957 at pin | dossier overstates gas cost ~2x; lowers USD rewards too |
| Uniswap pool reserves | not quoted | 32,375.32 AIUS / 2.49283 WETH | thin pool; 1% fee; exit slippage material at 1902 AIUS |
| Per-task profit | 9.4821 AIUS net/cycle (wallet+staked) | only 1.0544 AIUS/task liquid; 8.43 AIUS/task staked reward cannot be withdrawn due totalHeld accounting | **dossier over-counts liquid profit by ~9x**; we count liquid only |
| Scaling | "no per-block cap; drain bounded by 269,610 AIUS free balance" | `diffMul` collapses once pseudoSupply > 0.93356*target (336,532 AIUS); N=1700 optimal, N>3000 loses money after gas | dossier missed decay cliff and gas/liquidity cap |
| Router dust | 0.00183994 AIUS | 1,839,940,652,929,216 wei | unchanged; non-realizable |
