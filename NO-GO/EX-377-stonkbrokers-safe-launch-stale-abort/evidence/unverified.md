# EX-377 — UNVERIFIED / caveats

- Future victim behaviour is unknowable and none exists at pin 149550708: all 16 unpatched pads
  have unchanged launchCounts vs dossier pin 148673216; 5 pre-existing aborted launches have
  zero pad token balance and launchIdOfToken=0; no live external-token arm shares a token with an
  attacker-owned stale id. This is the decisive blocker, not an unverified assumption.
- Deployed source: Sourcify full-match sources were captured in wave_51 recon (`work/stonkbrokers-safe-launch/src/...`);
  fresh runtime code size/hash for 0x8f67 and all 16 pads match the unpatched-family bytecode.
  We did not re-fetch Sourcify in this pass; behavior is confirmed by bytecode execution of the
  fresh fork PoC and live `abort` code path.
- Robinhood RPC serves historical state only for a short window (~900 blocks). Fresh state was
  pinned at 149550708 shortly after that block and raw responses saved; pool analytics were
  fetched at a later fresh `latest` block recorded in `pools.json`. Foundry fork ran on latest
  live state; its reported `block.number` 26740892 is a stale-header tooling artifact (same
  artifact the dossier saw at 26731996), while state reads match launchCount 145 and the fresh
  fork tests pass.
- No verified private relay/mempool for Robinhood Chain; no verified DeFi lender (Aave/Morpho/
  Euler have no code; 0xBA12 has 2109 B code but is not the Balancer Vault).
- Token valuations for strays rely on live DexScreener prices and on-chain Uniswap V3 pool spot
  prices at the pinned block; tokens with no pair/pool are valued $0 (no observable exit).
  Exact swap simulation for the $0.02 total was not run because even spot ceiling < per-sweep
  gas and < $5; individual token sizes are dust relative to active pool liquidity.
- NVDA 25e18 is transferable and sweepable (fork PASS) but has no observable DEX market/price;
  counted $0. If an off-chain/OTC buyer existed, value would be speculative and unobservable
  on-chain; do not count it.
