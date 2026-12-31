# UNVERIFIED items — EX-262

- **L1 deposit gas exactness**: Ethereum L1 `depositV3`/bridge transaction gas is modelled at 200,000 gas at live `53,665,779 wei` ($0.01654), not measured from an actual Across deposit tx. Even at 500,000 gas, cost is $0.041, leaving net >$15.30. Not verdict-deciding.
- **Across fill latency/finality**: Live Across quote recorded (quoteBlock 26740140/26740240, timestamp 1798597715/1798598939) showing 2 s estimate for normal quotes; not executed. If a fill fails, fallback Base canonical bridge deposit (~minutes) or Retry; small dollar exposure (<$17 capital).
- **Private submission alternatives on Base**: Base docs confirm no public P2P mempool; direct sequencer endpoint `https://mainnet-sequencer.base.org` documented. Third-party MEV-protected Base RPC paths were not independently tested. Not verdict-deciding because no public mempool.
- **Old implementation snxUSD 4.99 locked**: Not drained through multicall/EIP7412 ETH path; no unprivileged transfer/sweep selector verified. Relied on dossier deployed-source/fuzz analysis and confirmed old impl has only 0.01 ETH + 4.99 snxUSD. Not counted in profit; no impact on verdict.
- **Future gas/base fee**: Gas modelled at 6,000,000 wei L2 + live L1 base fee; if L2 base fee spikes >~100 gwei, gas ~$0.02 still negligible vs $15.35.
