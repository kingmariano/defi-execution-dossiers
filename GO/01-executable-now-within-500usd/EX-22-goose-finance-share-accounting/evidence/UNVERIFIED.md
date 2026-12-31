# EX-22 UNVERIFIED items and exact blockers

- **Historical incident replay (UNVERIFIED):** The March 2026 anchor tx `0x86efdf5b45ee833e696be15bddf0b60f6c449f73a45e39edd4838d9ece316223`
  receipt status=1 / block 86181136 was checked live, but the historical exploit calldata was not
  re-decoded or replayed in this pass. The GO verdict does **not** depend on the historical tx: the
  live-state fork at pinned block 140736220 reproduces the extraction from the current deployed code.
- **EGG fair value (UNVERIFIED beyond DEX pools):** Valued at Pancake V1 BUSD/EGG spot
  `10,156.970387571484648231 BUSD / 10,758,488.424125514498881101 EGG = $0.0009440889823141746/EGG`.
  No CEX order book was checked. Exit is atomic on-chain into BNB/BUSD, so only pool depth matters
  for the modelled net; a collapse in EGG price would lower exit USD, and `minBnbOut=0.0166 BNB`
  reverts the tx if the exit falls below the floor.
- **Bridge quote drift (UNVERIFIED at execution time):** LI.FI quotes (LayerSwap ETH→BSC, Relay
  BSC→ETH) were fetched 2026-12-22 ~00:40 UTC with dummy address and 0.5% slippage. Exact fees,
  destination gas and minimums change with time and route selection; calculations use the saved
  quote amounts and linearly approximate the 0.034% smaller return amount. Re-quote immediately
  before broadcasting; fallbacks are LayerSwap/Stargate/deBridge/CEX. Modelled net $7.99 changes by
  roughly ±$0.10 with quote drift.
- **MEV/front-run outcome (UNVERIFIED):** Whether a third party copies or griefs the transaction
  depends on mempool privacy and block ordering. The attack is single-tx atomic; the script checks
  live state immediately before broadcast. Use a private BSC route (bloXroute Protect / Pancake
  MEV Guard / 48Club) and never submit to the public mempool.
- **Loop accrual timing (UNVERIFIED long-term):** Loop table assumes 0.45 s/block based on observed
  BSC block timestamps (100 blocks = 45 s) and nominal emission `0.7 * 2500 / 18600 = 0.094086
  EGG/block = 18,064.5 EGG/day`. Observed pending delta over 1,675 blocks was ~0.0944 EGG/block;
  block time or admin allocation changes would alter re-arm timing.
- **No other blockers:** The live state, deployed bytecode, pending rewards and pair fee were
  verified on-chain at pinned block 140736220; there is no unverified dependency in the immediate
  one-shot path.
