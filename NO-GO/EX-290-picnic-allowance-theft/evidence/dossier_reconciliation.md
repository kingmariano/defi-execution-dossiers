# EX-290 — Dossier reconciliation (dossier pin 99820218 vs fresh pin 99926447)

| Item | Dossier said (block 99820218) | Fresh live read (block 99926447) | Difference / note |
|---|---|---|---|
| DeFiBasket `0xee13...` | verified source v0.8.6, owner `0x13be...` | same owner; runtime 11,370 B; keccak `0xd6c44e8b...c555`; verified source on Etherscan V2 chain 137 | unchanged |
| Wallet impl `0x2b0c...` | 2,970 B clone impl | 2,970 B; keccak `0xe8e27c...aaab2` | unchanged |
| `tokenCounter` / wallets | 15,056 clones / `tokenCounter` 15056 | 15056 | unchanged; no new portfolio since dossier |
| Live allowance pairs | 43 pairs, 40 owners, 12 tokens | **same 43 pairs / 40 owners / 12 tokens** (full 7,520-pair multicall scan at pin) | identical keys and stealable raw amounts, 0 diffs |
| Top victim `0x153066...` USDC | 667,728 units; allowance ~max | 667,728 units; allowance `115792...0079935` | unchanged |
| No new approvals | — | Etherscan V2 logs `Approval` spender=DeFiBasket blocks 99820219..99926447: 0 records (method validated on historical range) | no new victims/tokens |
| Valuation | $0.709948 total at DefiLlama prices | **$0.709896** at fresh DefiLlama prices (NZDS 0.000004 unpriced -> $0) | −$0.000052 from price refresh; immaterial |
| Gas cost (top victim) | 1,038,391 gas × 280 gwei = `0.0002907 POL ≈ $0.0000163` | fresh fork measured **1,396,895 gas** (deploy Attacker 799,749 + SweepBridge 276,267 + attack 320,879) × 275 gwei = **0.384146 POL = $0.020677** | **Dossier arithmetic wrong by 1000×** (correct at dossier numbers is 0.290749 POL / $0.01627, not 0.0002907 / $0.0000163) |
| Aggregate 43 pairs net | `~$0.7097 after gas` | all-43 net **$0.4890** (gas 14.87M = $0.2202); optimal prefix top-3 net **$0.6545**; top-victim-only net **$0.6463** | Dossier ignored aggregate gas; 'sweep all' is suboptimal; conclusion still NO-GO <$5 |
| Profit verdict | ~$0.667 top / ~$0.71 aggregate, executable_now | max net $0.6545 (top-3) / $0.6463 top victim; ETH-treasury all-in ~$0.61 | **NO-GO (<$5)**; live bug still present and fork-verified |

Source/behaviour proof: fresh fork at block 99926447 (`evidence/fork_live.log`) PASS: victim USDC 667,728 → 0, attacker EOA +667,061, owner fee +667, NFT 15056 owned by victim, wallet balance 0. Control from dossier: no NFT transfer -> no victim drain (PASS in original harness).
