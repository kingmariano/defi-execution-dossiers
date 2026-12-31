# EX-229 calculations (live, 2026-12-30)

Pins: Optimism 161507848 (2026-12-30T07:07:53Z); Arbitrum 537978687 (2026-12-30T07:07:54Z).

## Accounts / state
- OP: 49 known accounts; 47 old BSR enabled, 2 Rage BSR enabled; 5 accounts hold LARRY 1e27 raw each (5e9 LARRY total); 2 WGC 1e6 raw each; 99 raw USDT on Rage-BSR account 0x53ede...; EP dust 296,937 wei + 1 wei ETH there; 3 accounts hold DTORO/OPTOPUS/OPT dust with no observable market.
- Arb: 54 known accounts; 52 old BSR, 2 Rage BSR; EP dust on 4 accounts (total 1,231,881 wei ~ $0.000000000002); no rechecked tokens; prior OX/FTW dust addresses not in dossier evidence, value <$0.002.

## LARRY exit (live Uniswap V2 pair 0x3D0159b767F4C8BDA37118c27F79582ca272E470 Uniswap V2 pair (token0 WETH, token1 LARRY; factory 0x0c3c1c532f1e39edf36be9fe0be1410313e074bf))
- reserves: 0.300944250779496880 WETH / 99595224849087.07812500 LARRY; price 3.021673e-15 WETH/LARRY = $4.741e-12/LARRY (Dexscreener; ETH $1567.73).
- exact constant-product sell of 5e9 LARRY (0.25% fee): 15069841874453 wei WETH = 0.000015069842 WETH = **$0.023625**.
- + 99 raw USDT = $0.000099. Gross local = **$0.023724** (dossier valuation method gives $0.023804).
- Exploit gas ~350000 gas: sample effective gas price 11642 wei + L1 fee 4118926268 wei = $0.00001285; swap gas ~$0.00000920. Local net module-wide = **$0.023702**; Rage-indexed 3 LARRY accounts + USDT = **$0.014300**.
- Worst-case gas at eth_gasPrice 1,001,642 wei for 350k gas = $0.0005 > gross -> exploit locally unprofitable at that estimate, still < $5.

## Repatriation to ETH treasury
- Across Optimism->Ethereum 0.0001 ETH quote: 400 AMOUNT_TOO_LOW; minDeposit 0.000317621649091602 ETH (~$0.4979). WETH proceeds 0.00001507 ETH are ~21x below minimum; top-up needed ~$0.4743 to bridge $0.02.
- Relay 15,069,841,874,453 wei quote: 400 AMOUNT_TOO_LOW (minimum 0.00003397 ETH ~$0.06).
- Net to ETH treasury = **$0.00**. Local max after gas = **$0.023702** (≈ $0.0237).

## Verdict math
- $0.0237 is ~211× below $5 GO threshold. No flashloan/principal; atomic; one-shot; no loop. **NO-GO / no_go**.
