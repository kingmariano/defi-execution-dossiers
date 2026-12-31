# EX-373 calculations (Base pin block 77095776, 2026-12-30T05:45:30+00:00)

- ETH/USD (Base Chainlink 0x71041dd...Bb70): $1569.84
- Factory runtime: 19991 bytes, keccak 0x27d7da3e3bb7aa7bc2e6b86adfcaa8c6517b1cbbf40e6f3bb7ecd7f69f6e0a8b
- Latest RainbowSuperTokenCreated: block 36783927 (2025-10-13T12:06:41.000000Z), 442.7 days (14.5 months) before pin
- Fork front-run PoC with synthetic 2 ETH trader: attacker creator fee = 9,999,999,999,999,999 wei WETH = 0.01 WETH = $15.70 (attacker-funded volume; not profit)
- Existing latest token claim by attacker: REVERTS Unauthorized; creator=0x5237...; unclaimed creator fees token1=49849999999 wei WETH = 0.000000049850 WETH ($0.00007826)
- Factory WETH balance 377261526983912417 wei (0.37726 WETH = $592.24): only creator/owner claims; no unprivileged sweep
- Expected realizable profit now: $0. Max: $0. Min capital: $0 (no executable path; gas only ~$0.01-0.05 for a launch that pays fees to protocol)

## Why no permissionless loop/stream

- No launches since 2025-10-13 across Base and checked siblings (Ethereum 2025-10-10, Optimism/Arbitrum/Polygon/Ink 2025-09-30, Unichain 2025-08-14).
- PoC revenue depends on a victim launching AND future LP trading volume; attacker cannot manufacture a victim and self-generated volume pays 1% pool fee of which attacker recovers 50% (net -50% fee + slippage + gas).
- No at-rest pool: existing creatorUnclaimedFees ~4.98e-8 WETH; claim guarded by stored creator; CREATE2 collision blocks overwrite.
