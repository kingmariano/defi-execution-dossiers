# EX-68 — UNVERIFIED items and exact blockers

All decisive claims (deployed v1.0.0 bytecode/impl slot, current state, keeper event
timing, fork G1 reproduction, negative controls, EVE pool balances/quotes, NAV/price) are
verified at pinned block **26,682,540** with raw calls/fork execution. Remaining items:

1. **Future keeper liveness / trigger — UNVERIFIED (off-chain).** The 3-day lapse cannot
   be manufactured permissionlessly inside ExitQueue; it needs a priced batch with `E>0`
   to remain unprocessed >3 days. On-chain history shows batches 20–23 priced every ~24h
   and processed ~5 min after pricing (`RequestClosed=0`), but future off-chain keeper
   behavior cannot be proven impossible. Exact blocker: off-chain Mimic keeper operations
   are not on-chain deterministic; no way to force keeper downtime.
2. **Realized value of the lapse step — not fork-realized.** Fork test computes the
   mark-to-NAV step gain (`step_gain_wei`) and recovers escrowed EVE via escape hatch; it
   does not prove a profitable ETH realization because AMM `freeBalance=0` (any exit
   queues for keeper) and the external EVE/WETH V3 pool price does not automatically track
   NAV. Exact blocker: no immediate AMM payout liquidity at live state; realizing via pool
   sale depends on external price/flow not modelled.
3. **NAV move realization / oracle print — UNVERIFIED live path.** PoC models a +10%
   ETH/USD Chainlink move via `vm.mockCall` (actual NAV moved ~3.55%); real Chainlink
   updates and strategy LP mark changes are not controllable by attacker. Exact blocker:
   oracle/market path exogenous.
4. **Whitelist invite path — UNVERIFIED.** `Whitelist.disabled()=false`; no invite
   signature tested; fresh `AMM.enter` reverts. DEX buy is the verified acquisition route
   and is depth-limited.
5. **Related open finding G2 (`UniCLStrat.navInETH` gross paired-token valuation) — not
   independently exploited.** Dossier records it as related conditional; no separate
   profitable route verified beyond the G1 analysis.
6. **CEX/OTC EVE exit and cross-chain Everstrat deployments — UNVERIFIED.** Docs list
   Ethereum mainnet and Base Sepolia testnet only; no value-bearing cross-chain deployment
   found. Exact blocker: no cross-chain RPC/CEX sweep.
7. **Exact per-tx priority fee and gas — UNVERIFIED.** Base fee pinned
   `0.082329129 gwei`; actor gas estimated ~1.05M (harness test gas 3,841,999). Either
   exceeds the $0.0563 gross conditional step.
