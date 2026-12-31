# EX-167 Avalanche bridge + mempool + overlap checks (2026-12-24)

## Live Avalanche C-Chain gas / exit state
- Fresh pin 104005344 (2026-12-24T20:38:37Z, baseFee 20 gwei = 20 nAVAX), block hash in
  `../evidence/avax_block_104005344.json`.
- USDC.e (`0xA7D7079b0FEaD91F3e65f86E8915Cb59c1a4C664`) exit depth (pin 103874586, raw in
  `../evidence/exit_liquidity_pin.json`):
  - USDC.e / native USDC pair `0x2a8a315e82f85d1f0658c5d66a452bbdd9356783`: reserves
    240,454.247424 USDC.e / 240,016.085846 native USDC (~$240k each side).
  - USDC.e / WAVAX pair `0xa389f9430876455c36478deea9769b7ca4e3ddb1`: reserves
    169,103.963433 USDC.e / 29,592.8036 WAVAX (~$174k USDC.e side).
  - LF / USDC.e pair `0x797984e905e838e0683b0543fb98a53961d80316`: reserves 133,267 raw LF
    (0.000133267 LF) / 22 raw USDC.e (0.000022 USDC.e) — dust, no useful LF exit there.
  - LF / MIM pair `0xd7cDC2e47aB29a6b651704e39374Bb9857F02e02`: 59.154789 MIM / 722.623268 LF.
  - nLF (0x9D00...) pairs with MIM / USDC.e / WAVAX: getPair = 0x0 (no DEX exit).

## Cross-chain routes (ETH treasury)
- Official Avalanche Bridge (AB) addresses (Avalanche Support articles, fetched 2026-12-24):
  - Ethereum: `0x8EB8a3b98659Cce290402893d0123abb75E3ab28`
  - Avalanche C-Chain: `0xEb1bB70123B2f43419d070d7fDE5618971cc2F8f`
  - ETH arrives on Avalanche as WETH.e `0x49D5c2BdFfac6CE2BFdB6640F4F80f226bc10bAB`.
- Published fee schedule (Avalanche Support FAQ, current fetch):
  - ETH/WETH Ethereum -> Avalanche: **$3 flat** (FAQ: WETH $3; other assets 0.025% min $3 max $250).
  - Avalanche -> Ethereum: USDC.e offboard still enabled; **0.1% fee, minimum $12, max $1,000**;
    WETH offboard **$20** min; USDC.e above $12k pays 0.1%.
  - Time ~20 minutes inbound (96 Ethereum confirmations); outbound after bridge attestation.
- Ethereum L1 gas: at block 26702590 baseFee 342,106,834 wei (~0.342 gwei); estimated 60k gas
  deposit tx ~0.0000205 ETH (~$0.0315). Current ETH gas price low (~0.12-0.74 gwei across checks).
- Funding math: to deliver ~0.0056 AVAX gas + ~0.0029 MIM on Avalanche from ETH treasury requires
  bridging at least the $3 minimum fee plus ~$0.04 -> ~$3.07 initial capital, of which $3 is lost
  to bridge fee; then swap WETH.e->AVAX and MIM on TraderJoe (WETH.e/AVAX deep).
- Repatriation math: 0.195145 USDC.e is 61x below the $12 Avalanche Bridge outbound minimum. The
  USDC.e can be swapped to native USDC on TraderJoe (0.3% fee = $0.000585 + ~$0.006 gas), but any
  bridge back to Ethereum remains >$12 minimum or CEX withdrawal fee; realizable value to ETH
  treasury is $0. Relay/Li.fi quote APIs returned rate-limit/unauthorized errors without API keys;
  Across API returns "Unsupported token on given origin chain" for USDC.e (UNVERIFIED alternative).
- All-in treasury roundtrip net: on-chain net $0.15339 - $3 inbound - $0.03155 L1 gas - $12 outbound
  = **-$14.878** (holding unrepatriated USDC.e on Avalanche still loses ~-$2.878 vs treasury).

## Private mempool / ordering (Avalanche C-Chain)
- No standard Flashbots/MEV-Blocker private relay for C-Chain; submissions go to C-Chain validators.
- 4-step EOA sequence is not atomic; a copycat/validator seeing it can redeem the 0.195145 USDC.e
  first. Mitigation: use a private/own RPC or an atomic helper (helper deployment adds ~0.6-0.8M
  gas, cutting net to ~$0.067); value is dust so ordering risk is uneconomic.

## Duplicate / overlap check
- `pocs/INDEX.csv` has EX-167 only for Life DAO; no other EX report/dossier mentions LifeRedistribution.
- Sibling V2 `0xC432...` holds 694,063.706358 USDC.e but requires nLF (owner-only mint per dossier
  Snowtrace source; no DEX pairs live; supply 132,898.1 across wallets) -> not unprivileged.
