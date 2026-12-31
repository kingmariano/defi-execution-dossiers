# EX-141 UNVERIFIED items

- CEX fee tier, minimum withdrawal and exact ETH/USDC ERC20 withdrawal fees are not accessible without an account/API key; $5.00 round-trip cost assumed conservatively in calculations. Even at $10 total fee, net is ~$140.1 (> $5 GO threshold).
- Allbridge Core Algorand support is documented as discontinued after Jul 2026 (search results/docs warning); native CCTP/Allbridge Algorand route not used/verified. CEX route is primary; Tinyman DEX swap ALGO→USDC as fallback (pools observed via Tinyman analytics API with >$1M liquidity, but live swap quote not fetched).
- DEFLY ASA 470842789 has a live Coins Llama price ($0.00007563) and Tinyman v2 pools exist on the asset query, but exact pool depth for 1 DEFLY is immaterial ($0.00008); DEFLY opt-in costs 0.1 ALGO MBR recoverable; the two DEFLY pairs can be skipped at ~$0.003 cost if attacker does not opt in.
- Local Go AVM harness from the dossier was not recompiled; instead exact deployed approval programs and vault LogicSig programs were read live (hashes verified) and transaction groups were simulated against live Algorand state via algod `/v2/transactions/simulate` at fresh rounds, confirming success and victim local-state deletion.
- Live state scan used Indexer v2 for account enumeration at round 68191115 and algod for fresh account/app reads; `indexer_scan_raw.json` is the raw enumeration snapshot.
