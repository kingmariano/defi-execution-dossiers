# EX-162 UNVERIFIED / estimate notes

- Arbitrum L1 data fee is estimated at 0.000005 ETH (5 tx ≈ 1.5 kB calldata; L1 base fee 76,709,415 wei at Ethereum pin 26,702,475). It is included conservatively; exact Nitro L1 fee depends on tx bytes and L1 base fee at execution. Even if zero, all-in net (~$0.13) remains far below $5.
- Bridge quotes (Relay and Across) are live API quotes fetched around 2026-12-24 20:50–21:10 UTC, not executed transfers; they are indicative and expire/refresh. Raw responses are in `bridge_quotes.json`.
- Gas units for the Polygon/Arbitrum exploit are from fresh fork test runs plus 21,000 intrinsic gas per EOA transaction; actual broadcast gas can vary slightly.
- USD values use DefiLlama prices snapshot 2026-12-24T21:07:44Z (`prices.json`). No external oracle or on-chain price feed is required by the exploit; token valuations are for economics only.
- `AIPartnershipBondsV2` current contracts were verified for `yieldPool=0` and balances only; a full line-by-line re-audit of all 134 Vaultfire registry contracts was not repeated in this execution pass (dossier/prior wave scan reports no other unprivileged path).
- No transactions were signed, broadcast, approved or moved. All reads are eth_call/eth_getCode/eth_getBalance/eth_getBlockByNumber/eth_gasPrice plus historical forks.
