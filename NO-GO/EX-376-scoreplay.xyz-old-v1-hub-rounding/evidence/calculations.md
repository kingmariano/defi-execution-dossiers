# EX-376 — corrected live-state arithmetic (Base pin 77073274, 2026-12-30T04:30:30Z)

- ETH reference price: $1,555.72 (Coinbase spot at 2026-12-30T04:44Z; DefiLlama $1,554.64 at
  timestamp 1798607408). Dossier used $1,560 -> $0.1849.
- Fresh fork PASS (block 77073274, hash `0x160e49b9...`):
  - hub WETH: `408,402,250,089,996` -> `286,852,250,089,996` wei
  - `lbcs(kasd2).ethBalance`: `124,000,000,000,000` -> `2,450,000,000,000` wei
  - cycles: 17; attacker net: **`118,511,250,000,000` wei = 0.00011851125 ETH**
  - gross USD: `0.00011851125 * 1555.72 = $0.18437032`
  - 2.5% fee to taxWallet: `3,038,750,000,000` wei (already excluded from attacker net)
- Gas at pin: `eth_gasPrice = 6,000,000` wei (0.006 gwei), baseFee `0x4c4b40` = 5,000,000 wei.
  Fresh fork test gas: `5,681,721` -> `0.000034090326 ETH = $0.053035`.
  L1 data fee via GasPriceOracle `0x4200...000F`: `getL1Fee` dummy 150B = `560,143,156` wei per
  tx; 51 txs = `28,567,300,956` wei = `0.0000000285673 ETH = $0.000044`. Total L2+L1 cost
  `$0.05308` (even a lower-bound 51*21,000 = 1,071,000 gas would still be $0.010).
- Bridge round-trip fixed Relay fees (live 2026-12-30): ETH->Base relayer fee
  `0.000020038661440074 ETH` + Base->ETH relayer fee `0.00001901528675409 ETH` =
  `0.000039053948194164 ETH = $0.060757`.
- Net:
  - If Base gas is pre-funded on Base: `0.184370 - 0.053035 - 0.000044 = $0.131291`.
  - All-in from ETH treasury including bridge round-trip fixed fees: `$0.070534`.
  - Both are < $5. Even the **gross ceiling $0.184370 < $5** with zero gas/bridge, so no fee
    optimization can make this a GO.
- Max possible extra from sibling old hub `0xad83`: its entire WETH balance is
  `1,100,000,000,000` wei = `0.0000011 ETH = $0.00171` (and its TEST sell reverts); old hub
  `0xfcab` holds 0 WETH. Current fixed contracts 0x5985/0x9850 hold no extractable unprivileged
  path (0x5985 USDC 357,970,497 raw is protocol fee balance; no bug).
- Minimum capital: 0 principal (buyTokens msg.value=0) + Base gas/L1 `$0.053` if ETH already on Base,
  or `$0.114` all-in including Relay round-trip fixed fees `$0.0608`; far below $500.
- Loopability: bounded one-time bucket; after 17 cycles lbc balance = 2.45e12 dust (<1e18 sell),
  18th sell reverts. Cumulative profit curve is flat after cycle 17; not time-accruing. Stop
  condition: `sellTokens` revert or `lbc.ethBalance < gross payout`; total lifetime max = same
  $0.184 gross.
