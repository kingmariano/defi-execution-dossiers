# EX-115 UNVERIFIED / limits

- Private mempool on Arbitrum One: no verified Flashbots Protect/MEV Blocker/private builder relay for chain 42161. Arbitrum Nitro orders via sequencer; transactions sent to direct sequencer RPC have no public mempool wait but copycats can still see/copy calldata. Mitigation: submit promptly, optionally batch via executor contract; no principal at risk, worst case loses gas.
- Legacy suite/GMX-fork perp vault 0xec45801399eb38b75a3bf793051b00bb64ff3ef8 holds ~$275 in tokens; it is a different product/code and was not audited for unrelated vulnerabilities. No missing setReinvestorOk path exists in legacy implementations.
- Secondary sandwich around worker zero-minOut swaps was not quantified beyond fork trace observation; ExtremeTest shows arbitrary tick rebalance reverts, and normal swaps are tiny ($60 worker position in deep pools); immaterial to reaching $5.
- L1 data fee estimate uses NodeInterface at head; exact per-tx L1 fee varies with calldata compression and L1 base fee, but measured ~$0.000003 and cannot change the sub-$5 verdict.
- Exact future fee accrual/frequency is unknown; repeat claims require new Uniswap fee accrual/time. Current state second calls pay 0.
- Dossier's full fuzz suite not rerun; fresh-pin deterministic PoC and supplementary fork tests cover all 16 workers, second calls, and extreme rebalance ticks.
