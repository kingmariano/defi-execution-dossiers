# Unverified / residual items — EX-274

Everything material to the verdict was verified live at Polygon block **99926000** (2026-12-30T01:35:36Z, hash `0xb6e3c64f9e16f0e6c5be909ead4d379e7a48bdecadba9c9bb0ba8edb3658040a`) or by forked execution.

Residual items that remain unverified (non-blocking):
- **Competitor behaviour:** `0xa954a54c7920fe9bf8a66e67fba5a24518257453` holds 667,193.366527240860950297 AXIA and already executed the drain once (block 99905832). We cannot know whether it will stake before the next emission at 1798673098; scenario probabilities are not on-chain observables. Base case assumes no additional stake; dilution scenario is fork-tested.
- **Dormant old stakers:** LonePool `totalFrozen=202,843.231468370725046776 AXIA` belongs to legacy stakers; their accrued claims (~188,984 AXIA from the 2026-12-29 emission) exceed the pool balance 46,736.473 AXIA. We verified no claim occurred between blocks 99814058 and 99926000, but cannot prove they will remain inactive through 2026-12-30T23:24:58Z.
- **Trigger race:** Bot `0x1224bb2615...` triggered both recent emissions at block timestamps equal to `nextDayTime` (blocks 99863177 and 99920775); its future bidding/priority strategy is unknown. If it triggers first we lose only the 6,884.6755 AXIA TrigReward (~$1.83), already modelled.
- **Bridge execution quote:** Across suggested-fees quotes were fetched around 2026-12-30T02:50Z; live quote/slippage at execution time may differ by a few cents. Fallbacks documented.
- **Public RPC:** state reads used `https://polygon.drpc.org`; archive calls verified at pin. No key-bearing endpoints are stored.
- **Source verification:** `LonePool`, `AXIAToken`, and `Distributor` sources were fetched from Etherscan V2 (verified source) and match deployed behavior in fork; their runtime code hashes are recorded in `axia_polygon_state.json`.
- **Ethereum secondary vector:** live at Ethereum block 26740278; pair exit liquidity is only 0.00121874 WETH (~$1.88) and one backlogged emission's TrigReward is 9,132.4679 AXIA (~$0.0018), so it is not economically material; no fork test was performed for the Ethereum side because it cannot cover gas/bridge.
