# UNVERIFIED items / limits (EX-210)

- Full ERC-20 dust-token enumeration beyond the dossier's 101 Base token addresses could not be re-fetched from Blockscout API (HTTP 403 Cloudflare in this environment). The 101 token set plus all known held tokens were queried fresh at pin 74760000 via batch eth_call; additional unvalued spam tokens, if any, could only increase the optimistic $0.074886 upper bound (still < $5 by >65x), not change the verdict.
- Individual Uniswap v4 pool exits for tiny airdrop tokens were not swap-simulated; their Dexscreener mid values are counted as an optimistic upper bound. MUSE exit was explicitly verified empty ($0).
- Non-Base sibling holdings were spot-checked live on BSC and Ethereum only; other chains (Polygon/Optimism/Arbitrum/Avalanche/Scroll/Taiko/Ink/Hyperliquid/Robinhood) use dossier scan values (~dust; Robinhood ~$0.137 reported) and are UNVERIFIED live. Even summing all dossier-reported chains (~$0.4) remains < $5.
- Historical JamSettlement user-approval drain path was not re-scanned via full event logs; dossier found only dust/spam approvals. Not counted in economics.
