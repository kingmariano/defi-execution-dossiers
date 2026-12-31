# EX-139 BCraft calculations (Base pin 74774630, ETH $1540.48)

## Capital and gross proceeds (wei)
- Share costs: clan15 0.0000675, clan16 0.0002700, clan13 0.0000675, clan11 0.0010800 ETH = **1485000000000000 wei = 0.001485 ETH = $2.2876**.
- Gross proceeds (cashout cycles + exit share sale): clan15 3,737,500,000,000,000; clan16 2,817,500,000,000,000; clan13 1,897,500,000,000,000; clan11 2,357,500,000,000,000 = **10810000000000000 wei = 0.01081 ETH**.
- Net before gas: **9325000000000000 wei = 0.009325 ETH = $14.3650** (dossier single-clan net 0.002715 ETH understated 3.44x vs optimized 4-clan immediate burst).
- Clan7 treasury after four wins: 3478448750000000 wei = 0.00347844875 ETH (70%^4 of 0.0144875 ETH).

## Gas (pinned Base gas price 6000000 wei = 0.006 gwei; measured on anvil fork at pin)
- Master deploy gas used (anvil receipt): **1,728,249**; prepareAll (4 child fighters): **4,021,945**.
- Four winning attempt calls (fork log gas): 1,251,377 + 557,370 + 746,640 + 305,015 = **2,860,402**; tx intrinsic+calldata overhead 4*(21,000+204) = **84,816**.
- Base gas (no failed attempts): **8,695,412 gas** = 0.000052172472 ETH = **$0.0804**. L1 data fee ~1e9 wei/tx ≈ 0.000000164 ETH = $0.00025.
- Naive retry loop expected failed attempts: p=[1%,3%,6%,11%] => 99+32.33+15.67+8.09 = **155.09 failed tx**; 175,000 gas each = 27,140,909 gas = 0.000162845 ETH = **$0.2509**.
- Total gas inclusive of naive retries = **0.3315 USD**. Predictive timestamp scan (`keccak256(abi.encodePacked(ts, prevrandao, ClanProxy))%100`) tested on fork cuts failed attempts toward zero; dossier's "block RNG" assumption is wrong in detail: Base prevrandao is constant per ~12 s L1 interval and Base produces ~5 blocks/sec (200 ms blocks), with timestamps in integer seconds, so many blocks share one outcome.

## Bridge and net repatriation
- ETH Ethereum->Base quote 0.005 ETH: fee 0.000001919 ETH ($0.0030), output 0.0049808145 ETH, 2 s, min deposit 0.000323497 ETH.
- ETH Base->Ethereum quote 0.009325 ETH: fee 0.000018463 ETH ($0.0284), output 0.0093065374 ETH, 6 s.
- **Expected net now (conservative naive retry) = 0.009089437 ETH = $14.00**.
- **Max net at current state (predictive timing, no failed tx) = 0.009252282 ETH = $14.25**; max gross before costs $14.36.
- **All-in minimum capital = 0.001701936 ETH = $2.62** (shares $2.29 + gas $0.33 + entry bridge fee $0.0030); vs $500 budget headroom **$497.38**.

## Loopability / maturity
- Immediate loops: 4 (one per clan; independent clans, no cooldown on enemy clan7; tested on fork). `loopable=true`, `loops=4`.
- Reuse requires battleCooldown = 86400 s per attacking clan; day-2 reuse of clans 15,16,13 (clan11 W below cycle cost) models ~+0.0020675 ETH (~$3.18) after 24 h, decaying 30% per win. No locks/maturity on immediate path (`maturity_days=0`).
