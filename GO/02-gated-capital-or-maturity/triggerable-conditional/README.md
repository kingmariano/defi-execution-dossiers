# Triggerable-conditional GO findings

| EX | Protocol | Chain | Net now | Max | Min capital | Gate/notes |
|---|---|---|---:|---:|---:|---|
| EX-10 | The Idols — IdolMain self-transfer reward double-claim | Ethereum | $167.72 | $215.29 | $269.87 | Daily Lido oracle report expected ~12h; same-block MEV race H; constructor helper buys NFT + claims; current state unarmed (MEDIUM) |
| EX-36 | Indexed Finance UnboundTokenSeller (DEGEN pool) | Ethereum mainnet (chain id 1) | $30.24 | $124.13 | $169.29 | Indexed UnboundTokenSeller dual-venue TWAP pump; 20-min permissionless window; $462 capital; $30.24 net |
| EX-122 | Suterusu (Suter Shield V2) | BNB Smart Chain (BSC, chain id 56) | $24.94 | $24.94 | $38.34 | Suterusu V2 nonce replay across epoch boundaries (~22s / two blocks); triggerable conditional; net $24.94 |
| EX-143 | ZLP | Base | $15.16 | $15.67 | $498.19 | Requires ~10.5-11h unlock+vest (not atomic; under 24h so not maturity_gated) |
| EX-274 | Axia Protocol (LonePool unfunded SPT dividend drain) | Polygon | $13.51 | $13.52 | $18.97 | Timing gate at pin: nextDayTime=1,798,673,098 (2026-12-30T23:24:58Z, 21h49m22s = 0.9093 day after pin 99926000); MIN_DIVIDENDS_DUR=64800s; stake now matures by emission; category… |
| EX-316 | MineBean | Base | $26.05 | $26.28 | $492.31 | MineBean JIT staking yield / TWAP snapshot weakness; buyback trigger ~5h; $26.05 net |
| EX-370 | Pools | Robinhood Chain | $5.50 | $39.05 | $47.20 | Live-verified; see REPORT.md §0/§9 for abort conditions. |
