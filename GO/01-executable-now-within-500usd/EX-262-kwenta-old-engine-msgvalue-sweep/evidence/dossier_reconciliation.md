# Dossier reconciliation — EX-262 Kwenta old Engine msg.value reuse

Dossier: `extractables/executable_now/EX-262-kwenta-old-engine-msgvalue-sweep.md`

| Item | Dossier claim (Base block 76000000) | Fresh live state (Base block 77019396) | Difference / reconciliation |
|---|---|---|---|
| Block | 76000000, hash `0xa3e618b2...36b3`, ts 1798390375 | 77019396, hash `0xa2392c47...cb42`, ts 1798594254 (2026-12-30T01:30:54Z) | +1,019,396 blocks (~2.8 days later) |
| Old implementation `0x7219...Ae478` | 0.01 ETH = 10,000,000,000,000,000 wei; code size 22,090; codehash `0x535645eb...f480` | Same: 10,000,000,000,000,000 wei; 22,090 bytes; codehash `0x535645eb6a46345b43586bfe9f535412161c01498c3cbabf0dd66f789ac4f480` | Unchanged; still directly callable |
| Old implementation sUSD | 4.99 sUSD = 4,990,000,000,000,000,000 wei, locked | Confirmed snxUSD `0x09d51516...a23C3` balance 4,990,000,000,000,000,000 wei; USDC 0; WETH 0 | Unchanged; not extractable through multicall/EIP7412 ETH path, not counted |
| Current Engine proxy `0xe331...` | 2,558.597571229781132377 sUSD + 46.405807 USDC + 3,530 wei ETH | Same balances: snxUSD 2,558,597,571,229,781,132,377; USDC 46,405,807; ETH 3,530 wei; impl slot `0xe0adc...` | Unchanged; 3,530 wei drainable but net after gas is negative (~$0.000005 value vs >$0.0004 gas) |
| Historical impls `0xD1F1...`, `0x6b17...` | 0 ETH each | Confirmed 0 ETH each, same codehashes | Unchanged |
| ETH price | $1,585.54 (DexScreener) | Chainlink Base ETH/USD $1,540.63 (round updated 1798593977); UniV3 WETH/USDC mid ~$1,541 | ETH -2.83%; gross drops $15.854 -> $15.4063 |
| Gross extractable | ~$15.85 | 0.01 ETH = $15.4063 | Dossier slightly overstated due stale ETH price |
| Gas | 75,509 internal; 331,661 test incl deploy; ~$0.0006 at 0.005 gwei | Anvil fresh: deploy 158,432 gas + exploit 57,219 gas (fresh EOA beneficiary); conservative model: deploy 190,770 + exploit 78,896 at 6,000,000 wei = 0.00000162 ETH L2 + ~0.000000003 ETH L1 = ~$0.0025 | Still tiny; dossier test gas included deployment; fresh path proven |
| Minimum capital | 0.01 ETH (or k=11 -> 0.001 ETH) | k=2 all-in from Ethereum ~$15.50; k=11 ~$1.57; k=51/101 limited by Across minDeposit ~0.00033 ETH + L1 gas = ~$0.52 | Optimized k lowers min capital further; all << $500 |
| Bridge / repatriation | Not included in dossier net | Across live quotes: 0.011 ETH L1->Base -> 0.010997037 ETH (fee 0.000002963); 0.020993 ETH Base->L1 -> 0.020971520 ETH (fee 0.00002148); L1 deposit gas assumed 200k at 53.67M wei = $0.01654 | Dossier net omitted bridge/funding/repatriation; corrected expected net now $15.35 |
| Flashloan | Dossier: "public capital only, no flash loan" | Morpho Blue zero-fee flashLoan(WETH, 0.01) fork-proven (gas 146,340 internal); Balancer V2 Vault 21.007 WETH zero fee; Aave V3 aBasWETH 21,462.66 WETH 5 bps; UniV3 pool 2,466.74 WETH 5 bps | Feasible but unnecessary; direct own capital dust and lower gas |
| Sink/EOA detail | Dossier uses EthSink contract | Confirmed high-level call to EOA reverts `0x` (no code); sink contract required. Also noted Base mainnet 0xf39Fd6... has EIP-7702 delegation code; use fresh EOA | New operational detail; sink in broadcast package forwards to fresh EOA |

## Verdict change

None: dossier **EXTRACTABLE / HIGH**; fresh re-derivation confirms **GO / executable_within_budget / HIGH**. Corrected all-in expected net now is **$15.35** (not $15.85) after live gas, bridge funding, and repatriation.
