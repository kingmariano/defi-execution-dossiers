# EX-432 UNVERIFIED items and blockers

- **LiFi exit quote at 8.3 DAI**: LiFi API returned HTTP 429 rate limit for a second quote;
  the live 7.2 DAI quote (`7.2 → 7.075926954559911637 DAI`, 1.723% fee) was applied
  proportionally to ~8.254 DAI. Fee is mostly percentage/fixed mix; small deviation
  possible (UNVERIFIED until a fresh quote at exact size). Even ±50% fee error keeps net
  >$6.0, above the $5 floor.
- **Shipping/marketplace state at execution time**: ship 28 is listed at 0.25 DAI and
  4 ships total at pin; if another actor buys ship 28 before phase 1, `buyShip(28)` reverts
  (loss only gas). Script preflight aborts on changed state/totalSupply/excess/pair reserves.
- **t7 family compendium**: other deployer value contracts (alt treasuries, Battlezone)
  were not re-audited byte-by-byte; their balances/known roles per registry indicate no
  additional permissionless path. Marked residual sibling gap, not a blocker for this one-shot path.
- **Cross-chain Warp deployments**: no DefiLlama second chain found in dossier/registry;
  live DefiLlama protocol API returned HTTP 400 at check time, so marked UNVERIFIED that no
  unknown other-chain Warp deployment exists. Warp code/OFT bridges are absent in deployed t7.
- **miMATIC treasury balance**: 3.24 miMATIC claim not re-read (token address not in harness);
  irrelevant to the mint path (excessReserves is accounting only; mint needs no backing).
- **L1 Ethereum gas price**: used live RPC `eth_gasPrice=0.708409119 gwei`; actual inclusion
  cost varies; if L1 gas is 10× higher ($1.50), full-cycle net ≈$5.0—still marginal but
  target-chain-only net remains $6.70.

## Simulation-sender note

The read-only phase-1 `forge script` simulation in `broadcast_setup_dry_run.log` used
`0x33CE2f3762705CEB9f7d2489a42819F74695A6c1` (the DAI-rich t7/DAI pair) only as a
`--sender` address to exercise the script path without a key or broadcast. On a real run the
sender must be the user's own EOA holding DAI/POL; the fork test funds its own attacker
address with 1 DAI via `vm.store` purely to model capital.
