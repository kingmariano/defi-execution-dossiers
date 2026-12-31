# EX-50 — UNVERIFIED items and exact blockers

1. **Full live holder list / aggregate portfolio performance-fee-at-risk — UNVERIFIED.**
   - Live-confirmed via direct `eth_call` at pinned Base block 73544000:
     - `0x2Dd22Fe17994341a2021442B293CF3bEc2b7C12a`: 1,000.000000 shares,
       WAEP 1.000000 USDC, fee if normally settled at current price 1.123299 USDC =
       **24.6598 USDC** (holder-only avoided fee).
     - `0xfc48F475E7296c9e645311B85F8F2bcb64BD8fbd` (owner Safe): 12,645.178694 shares,
       WAEP 0.830356 USDC, unrealized profit 3,704.3166 USDC, fee at risk
       **740.8633 USDC**.
     - Sum of these two = **765.5231 USDC**.
   - Blocker: cannot enumerate all Transfer-log holders right now:
     - `base-rpc.publicnode.com` `eth_getLogs` over archive range returns HTTP 403
       "Archive requests require a personal token".
     - Etherscan V2 `logs` with the available free key returns `status:0`,
       `"Free API access is not supported for this chain. Please upgrade your api plan"`.
     - Blockscout `base.blockscout.com` API is behind a Cloudflare browser challenge.
     - Alchemy key returned HTTP 429 "Monthly capacity limit exceeded".
   - Dossier claimed 20 holders / 16 profitable / aggregate 1,119.8134 USDC fee at pin
     47,000,000; that aggregate was **not re-derived live**. Exact blocker is archive
     log access; not a contradiction, just unverified.

2. **Exact internal reason for `"Withdraw from ClearingHouse failed"` — partly UNVERIFIED.**
   - Observed on live fork and `eth_call`:
     - `onRoundSettled(538)` non-keeper → `SettlementFacet: Only keeper`.
     - `onRoundSettled(538)` from keeper EOA → `StrategyLiquidityRequestFailed:
       Withdraw from ClearingHouse failed`.
     - Direct strategy `withdrawAllStrategyAssetsForSettlement()` from vault →
       `Withdraw from ClearingHouse failed`.
     - ClearingHouse `userBalances(BVM 0xe912...)` = 1,287.713378 USDC while
       ClearingHouse USDC balance = 243.948749 USDC (shortfall 1,043.764629 USDC for
       this strategy alone; 4 BVM claims total 2,475.882504 USDC). BVM `0xe912...` is
       also absent from ClearingHouse `getOperators()`.
   - Blocker: BaseVolManager implementation `0x15ffb0a7d1b320810569d9640d8d1d6cf053f85b`
     is unverified on Etherscan (no source); the internal catch/return-string path is
     inferred from the verified GenesisStrategy try/catch and observed revert string, not
     source-verified in BaseVolManager. Either the CH USDC shortfall or operator gating
     is sufficient to revert; both facts are independently verified.

3. **Keeper liveness / future off-chain intent — UNVERIFIED.**
   - Keeper is EOA `0x38B3Ed1018AEf0590D0fBf54a2fe3C2c78F99e5a` (empty code).
   - Last settled epoch across vaults: Under101 359 (2026-06-26), Genesis 359,
     99Over 359, HighVol 360 (2026-06-27T08:01:05Z); ~178.7 days with zero settlement.
   - `eth_call` of `onRoundSettled(538)` from keeper **succeeds** for HighVol (its CH
     claim 12.365894 USDC fits within CH balance 243.948749 USDC) and **hard-reverts**
     for the other three. Why the EOA keeper stopped (and whether it will ever resume)
     is off-chain and cannot be verified from chain state.

4. **Exhaustive DEX/market check for gVAULT-under101 shares — partially UNVERIFIED.**
   - Checked Uniswap V3 Base factory `0x33128a8fC17869897dcE68Ed026d694621f6FDfD`
     for gVAULT-under101/USDC and /WETH across fee tiers 100/500/3000/10000 → all
     `0x0`; Aerodrome factory `0x420DD381b31aEf6683db6B902084cB0FFECe40Da`
     getPool(vault, USDC/WETH, false) → `0x0`. No observed secondary market.
   - Blocker: not an exhaustive scan of every possible OTC venue/aggregator; no
     permissionless on-chain pool found at pin.

5. **Exact performance-fee amount if settlement were possible at epoch 538 — derived, not
   executed on live fork.**
   - Blocker: live `onRoundSettled(538)` reverts on Under101 before fee calculation, so
     the 24.6598 USDC avoided fee is arithmetic from live share price/WAEP/20% fee and
     the historical pin-47M fork proof (independently rerun, 49.1568 USDC avoided at
     that state). Exact live execution at epoch 538 cannot be simulated on the deployed
     state without repairing ClearingHouse/strategy liquidity.

6. **Base private orderflow endpoint support — operational fact, not contract-verified.**
   - Base is an OP Stack chain with a centralized sequencer; no public mempool. Direct
     sequencer RPC `https://mainnet.base.org`. Flashbots Protect/MEV Blocker are
     Ethereum-mainnet services and no Base private bundle endpoint is documented here.
     Exact current sequencer MEV behavior cannot be verified on-chain.
