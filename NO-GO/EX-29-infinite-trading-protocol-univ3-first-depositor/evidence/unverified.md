# EX-29 — UNVERIFIED items and exact blockers

1. **Future victim depositor / orderflow (decisive blocker):** no on-chain victim exists at pinned block
   73543256 (all four UniV3AutoCompounder proxies have `totalShares()==0`, `totalLiquidity()==0`,
   and no `Deposited` logs in the scanned recent ~320k-block range; state rechecked at latest).
   Whether/when any third party will deposit ITP+counter-asset into an unseeded vault is not
   observable on-chain and cannot be manufactured permissionlessly. This is the reason for NO-GO.
2. **Exact per-transaction L1 data fee on Base:** L2 execution gas was measured exactly on the fork
   (`981,456` attacker gas) and priced at live `eth_gasPrice = 6,000,000 wei`. L1 data fee was
   estimated with the Base GasPriceOracle sample call (`getL1Fee` = 600,339,811 wei); the exact
   L1 fee for the user's signed tx serialization was not measured. Impact < $0.005 at current Base
   L1 blob/base fees, so it cannot change any verdict.
3. **Exact Optimism→Base Hyperlane transfer fee/time and Velodrome swap quote:** Base ITP HypERC20
   `routers(10)=0xb231e9c3...` and `quoteGasPayment(10)=7,823,745,067,994 wei` are live reads; the
   Optimism collateral/router `routers(8453)` and reserves are verified. A live end-to-end swap+
   `transferRemote` was not broadcast (read-only mandate); swap fee/slippage and relayer latency
   are therefore estimates. Base DEX ITP pools have zero/dust liquidity (verified), so this route
   is the only on-chain acquisition path besides OTC/CEX.
4. **Owner/DAO upgrade or keeper rescue risk:** owner/DAO is Safe `0xb5dB...CEfB` (same EOA-as-Safe?
   code size verified as contract; signer threshold not audited here). The owner can upgrade the
   proxy or `rescueTokens`; a future upgrade could remove the bug or trap the donation. No upgrade
   is pending at the pin; `implementation` slot is still `0x1c0D...` and matches vulnerable source
   393e6a6d. Whether the Safe will upgrade/seed/retire the 4 vaults is off-chain and unknowable.
5. **Identity of the sole PredictEX-style broker**: not applicable to EX-29 (separate dossier).
