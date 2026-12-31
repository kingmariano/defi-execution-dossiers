# EX-67 — UNVERIFIED items and exact blockers

All decisive claims (bytecode/source, balances, parameters, 30-day cycle, wait grid,
independent negative controls, exit quote, ETH price) are verified against pinned block
**26,682,540** with raw calls/fork execution. Remaining items:

1. **Cross-chain YFDAI siblings / deployments — UNVERIFIED beyond Ethereum.** Source
   discovery (DefiLlama YFDAI adapter, old adapter git, deployer lineage) covered Ethereum
   only; no multi-chain RPC sweep was performed for YFDAI or the legacy staking bytecode.
   Exact blocker: no verified cross-chain deployment list / funded RPCs for other chains.
   Within Ethereum all 26 deployer-lineage contracts plus token/pair dependencies were
   checked (siblings dust as listed).
2. **Future existing-holder claims/withdrawals — UNVERIFIED / adversarial.** 24 existing
   holders can call `claimDivs()`/`withdraw()` at any time during the 30+ day lock; if they
   drain the 3.6065 YFDAI legacy balance first, the attacker's claim reverts or pays less.
   Exact blocker: future mempool/behavior unknowable; no public on-chain schedule.
3. **CEX/OTC YFDAI price and liquidity — UNVERIFIED.** Only the on-chain Uniswap V2 pair is
   verified and used; any CEX price/withdrawal depth is unknown and not relied on.
4. **Exact priority fee / inclusion cost — UNVERIFIED.** Base fee is pinned at
   `0.082329129 gwei`; priority fee depends on the user's private submission. A priority
   fee up to ~10x base fee keeps the 30d cycle positive; above ~0.8 gwei base fee the
   30d gross ($2.42) is consumed by conservative gas.
5. **Theoretical optimum S→0 — formula-only, not fork-executed.** The infinite-wait
   ceiling (~$4.32 net of gas, ~$4.448 gross) requires S→0 YFDAI and multi-decade lock;
   the fork-executed grid covers 0.1–100 YFDAI (at 1 YFDAI = 5.09 years, net $4.288 after
   conservative gas). Exact blocker: warping multi-decade is economically meaningless and
   holder-race risk over that horizon dominates.
6. **Owner/admin sweep guard.** `transferAnyERC20Tokens` reverts for YFDAI at current
   `totalClaimedRewards` (7,357.713 ETH-scale > 7,350e18 cap); this is verified by fork
   negative control, but if `totalClaimedRewards` accounting were somehow changed by an
   upgrade (contract is non-proxy, codehash fixed) it would change. No upgrade path exists.
7. **Compiler/source equivalence — verified via Etherscan** (`YfDAIstaking` v0.6.12,
   `YfDAIfinance` v0.6.7) and runtime codehash matches; exact byte-for-byte build
   reproduction not re-run locally beyond Etherscan metadata/source retrieval.
