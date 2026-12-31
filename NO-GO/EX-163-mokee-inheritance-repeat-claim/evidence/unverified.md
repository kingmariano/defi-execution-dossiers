# EX-163 UNVERIFIED / estimate notes

- Bridge quotes (Across for Base; Relay for BSC) are live API quotes fetched around 2026-12-24 21:10–21:15 UTC, not executed transfers; raw responses in `bridge_quotes.json`. Quotes expire and may change.
- Base L1 data fee is estimated at 31,000,000,000 wei total for 7 tx using `GasPriceOracle.getL1Fee` responses at head (500 random bytes ≈ 4.44e9 wei; 7 tx order of magnitude), negligible (<$0.001).
- Gas units are fresh fork test gas (674,157 Base, 691,278 BSC, 673,873 ETH) plus 147,000 intrinsic for 7 EOA transactions; actual gas varies with calldata/warm state. BSC gas price 50,000,000 wei (0.05 gwei) and Base 6,000,000 wei from `eth_gasPrice` at pins; Ethereum 105,754,351 wei from public RPC at state-check time (base fee 76,709,415 wei at pin).
- ERC-20 custody of the legacy vaults was not re-enumerated from logs in this pass; dossier source explains `claimToken` also lacks per-heir flags but current vaults were reported zero ERC20 deposits and no ERC20 balances are needed for the native path. Native-only extraction proven.
- Other chain MokeeProtocol deployments beyond the deployer-nonce scan (38 contracts across six chains; deployer nonces match prior scan) were not fully re-enumerated; no new deployments indicated.
- USD values use DefiLlama prices snapshot 2026-12-24T21:07:44Z (`prices.json`).
- No transactions were signed, broadcast, approved or moved; all checks are read-only RPC calls and local/fork simulations.
