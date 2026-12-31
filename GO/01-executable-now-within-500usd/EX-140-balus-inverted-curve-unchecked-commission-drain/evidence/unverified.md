# EX-140 UNVERIFIED items

- Live CEX withdrawal/trade fee quotes (Binance/OKX/Bybit/Kraken): not accessed with account/API credentials; $5.00 round-trip assumed conservatively in calculations. Even at $10 total fee, net is ~$81.5 (> $5 GO threshold).
- Official TON bridge (bridge.ton.org / bridge-v3.ton.org) is documented as closed/deprecated for new transfers (web search results, Sep 2026); not used. Exact current USDT0/LayerZero OFT TON→Ethereum fee (0.03% quoted by third-party route page) and Symbiosis live quote were not executed/verified on-chain.
- TON DEX (STON.fi/DeDust) live quote for 126.5 TON → USDT not fetched from API; size is small relative to main pools, expected slippage <0.5%, but exact pool reserves/route not verified live.
- No TON flashloan lender/interface was used or verified; conclusion is "unnecessary because capital is dust" (0.22 TON / $0.16) and the 3-message async flow cannot be wrapped atomically in one TVM transaction, not "no lender exists on TON".
- Cross-chain route fee/time are estimates; the on-chain exploit itself is fully verified against exact deployed code/data at masterchain seqno 113967601 with @ton/sandbox.
