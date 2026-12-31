# EX-421 bridge / funding / repatriation (Aurora mainnet, chainId 1313161554)

## ETH treasury -> Aurora

- **Route:** Rainbow Bridge (official Aurora bridge, `https://rainbowbridge.app/` / Aurora docs `https://doc.aurora.dev/bridge/from-ethereum`). Asset: native ETH (Aurora gas token is ETH; same asset also used for the 4 raw USDC.e acquisition via a swap or bridge). No protocol bridge fee (live Aurora help page `https://help.aurora.dev/article/15-bridge-fee`: "The bridge itself doesn't charge any fee. When assets are inside the Aurora network, the fee is 0.03 Gwei. ... When assets are inside the Ethereum network, fees may be hefty (paid in ETH ...)"). Aurora docs `https://doc.aurora.dev/bridge/introduction` state transfers from Ethereum take up to 20 minutes (from-Ethereum page says about 10 minutes).
- **Cost at fresh pin:** Ethereum L1 gas price read live at `https://ethereum-rpc.publicnode.com` (saved `l1_gas_fresh.json`) = 0.628 gwei (at collection). Even a minimal 100,000-gas L1 deposit call costs 0.0000628489642 ETH = **$0.10139** at ETH $1,613.21 (150k gas = $0.15208; 21k simple tx = $0.02129). Rainbow Bridge deposit is a contract call, not a 21k transfer; exact deposit gas/current quote not exposed by a keyless API (see UNVERIFIED.md). **Every plausible deposit cost ($0.10-$0.20) exceeds the entire gross extraction $0.06997.** Minimum amount: no documented minimum; bridge UI may enforce small minimum, unverified. Failure modes: L1 congestion, relayer delay, bridge outage. Fallback: CEX supporting Aurora ETH/USDC (few venues; KYC/withdrawal min unknown), or Near Intents (docs suggest app.near-intents.org from Aurora/Near to other chains).
- **Gas-token acquisition:** Aurora native gas token is ETH, delivered directly by the same Rainbow Bridge deposit; no token swap needed on Aurora.

## Aurora -> ETH repatriation

- **Route:** Rainbow Bridge Aurora->Ethereum withdrawal requires **two transactions** (initiate on Aurora, then manual finalize on Ethereum after challenge period). Aurora docs `https://doc.aurora.dev/bridge/to-ethereum`: first transaction may take up to **16 hours** (12 on average); transfers cannot be canceled; second transaction requires Ethereum L1 gas. Intro page mentions Fast Bridge to Ethereum in 5 minutes (optional, fee not verified).
- **Cost:** Aurora initiate gas negligible (~70M wei/gas); Ethereum finalize tx is L1 gas. At 0.628 gwei, a 150k-gas finalize costs $0.152; 100k=$0.101; even 21k=$0.0213. Repatriating $0.06997 of USDC.e/ETH is uneconomic even before a DEX swap on Ethereum; net to ETH treasury is <= $0.
- **Fallback:** leave value on Aurora (still only $0.0277 net at fresh gas); CEX deposit of USDC.e/ETH if a venue supports Aurora (KYC/min unknown); Near Intents to another chain (fixed fee > value).
- **Net repatriated value:** **$0** (gross $0.06997 < L1 deposit + finalize costs; no realizable ETH treasury profit).

## Timing / minimum / failure summary

| Leg | Route | Asset | Fee | Time | Minimum | Failure mode |
|---|---|---|---|---|---|---|
| ETH -> Aurora | Rainbow Bridge (official) | ETH | no protocol fee; L1 gas >=$0.10 | ~10-20 min | undocumented (UI min UNVERIFIED) | L1 gas spike, relayer delay, bridge paused |
| Aurora -> ETH | Rainbow Bridge 2-tx withdrawal | ETH/USDC.e | L1 finalize gas >=$0.10 | 12-16 h avg/up to 16 h | dust; L1 gas exceeds value | challenge/finalize delay, L1 gas spike |
| Fallback | CEX / Near Intents | ETH/USDC | KYC / fixed fee | 5-60 min | likely >$0.07 gross | venue support / min withdrawal |

Raw evidence: `l1_gas_fresh.json`, `economics_calc.json`, `prices_fresh.json`. Docs reproduced live 2026-12-31 via webfetch (not stored as HTML).
