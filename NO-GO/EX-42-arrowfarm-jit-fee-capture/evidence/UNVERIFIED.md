# EX-42 — UNVERIFIED items and exact blockers

1. **Keeper harvest timing / liveness (decisive gate).**
   - Verified on fork at block 143741906: random caller `strategy.harvest(0)` reverts with
     custom error `0xea8e4eb5` (NotAuthorized); `StrategyFactory.rebalancers(keeper)=true`,
     `rebalancers(random)=false`; vault `deposit` does not harvest (lastHarvest unchanged,
     lockedProfit stays 0,0). `lastHarvest=1796340899` = 2026-12-03T23:34:59Z, stale 18.07
     days at pin.
   - Blocker: only rebalancer keeper `0xa7B4877C8cD7B90382EE56796d9a588D3c998cb9` can call
     `harvest(uint256)`; no permissionless function found that triggers it. No on-chain
     schedule/guarantee that keeper will ever harvest; cannot manufacture trigger. Therefore
     max profit is conditional, expected profit now is $0 (early exit before harvest loses
     $1.029535 + gas).
2. **Source ↔ deployed bytecode equivalence for strategy/vault implementation.**
   - Verified runtime bytecode hashes unchanged at pin vs dossier
     (`deployed_code_hashes.json`) and behavior fork-tested at 143741906. Newer source for
     `ArrowVaultConcLiq`/`StrategyPassiveManagerUniswap` is unverified/inaccessible via IPFS
     metadata (dossier noted blocked gateways); exact-source compile match was not locally
     reproduced for the implementation.
   - Blocker: no local verified source archive for newer implementation; deployed behavior is
     proven directly on fork.
3. **Exact pool state at pin 143741906 after archive pruning.**
   - Live state at pin was read during fork test (deposit/swap logs) but public RPC later
     pruned historical state; `pool_state_latest_snapshot.json` is at later block 143752764
     (tick -225981, liquidity 494478711820036745, reserves 3,456.417 SPCX + 608,364.809
     USDG). Re-running `forge test --fork-block-number 143741906` requires an archive
     Robinhood Chain RPC for that block.
   - Blocker: public RPC only serves recent state; pinned fork log and sibling snapshot at pin
     were captured before pruning (`fork_poc_and_controls.log`, `siblings_pin_143741906.json`).
4. **Relay cross-chain quotes not executed.**
   - Quotes are raw live Relay API responses: 350 USDG Ethereum→Robinhood (349.907243 USDG,
     impact $0.114), 0.01 ETH Ethereum→Robinhood (0.009979762 ETH), 54.589477 USDG
     Robinhood→Ethereum (0.036798018 ETH, impact -$0.152238, origin gas 0.0000022603 ETH).
   - Blocker: hard rule prohibits broadcasting/moving funds; actual fill may vary with fees,
     prices and destination block state. For the verdict, all are conditional on keeper action.
5. **Sibling constants / token prices for secondary vaults.**
   - All 37 vaults/strategies were queried at pin (`siblings_pin_143741906.json`); token0
     prices for several stock/meme tokens (ARROWFARM, MCD, AI, PLTR, etc.) are not listed on
     DefiLlama; their pairing token USDG values are known (raw fees1), token0 estimated
     extractable is marked approximate/dust. Primary `spcx-usdg` prices are SPCX $153.32,
     USDG $1.000034 (DefiLlama).
   - Blocker: no verified liquid price feed for all secondary token0 assets; none approaches
     primary pending-fee value (next largest USDG-only fees: arrowfarm-usdg $25.44, weth-usdg
     $4.51, mcd-usdg $2.42, ramses-usdg-pltr $1.65, etc.), and all are theoretical without
     keeper harvest.
6. **Keeper harvest 9% fee / lock math derived from fork, not source.**
   - Fork logs show pending fees 1,424,516,335,406,607,818 SPCX + 188,586,344 USDG before
     deposit; after deposit 1,476,204,010,482,496,859 + 196,311,777; harvest locked exactly
     1,343,345,649,539,072,142 SPCX + 178,643,718 USDG (91% of post-deposit fees, 9% Arrow
     fee). This matches dossier's fee config (total 0.09e18, Arrow 1e18, call/strategist 0).
   - Blocker: fee configurator source not separately re-fetched live; but observed fork ratio
     is exact 91% and after +3601s lockedProfit=0,0. 1h DURATION inferred from dossier and
     warp 3601; not independently measured at 3599s.
7. **Gas estimate.**
   - Robinhood gas price live 20.13M wei (base fee 20M wei); full test gas 3,617,205 includes
     keeper harvest (attacker does not pay it), so attacker gas cost $0.108 is conservative.
     Exact attacker-only sum of 4 tx receipts varies with warm/cold storage and state.
   - Blocker: no broadcast; any gas below ~$0.2 leaves conditional max ~$54.26-54.41, but the
     keeper gate, not gas, is decisive.
