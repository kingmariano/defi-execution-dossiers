# UNVERIFIED / caveats — EX-391

- New CommitStake/Unstaked logs could not be fetched from public RPCs at pin (`eth_getLogs` unavailable); however `nextStakeId` at all 7 Ethereum Staking contracts is unchanged vs dossier (p1 894, p2 891, p3 863, p4 920, p5 862, p6 859, main 43), proving no new stakes/claims in the ~8.7k blocks since dossier pin.
- BSC USDT->ETH repatriation quote for the conditional $1,749 is not captured (fallback Relay/CCTP/CEX); conditional max subtracts LZ fee, ETH gas, BSC gas, not a USDT bridge fee (~$0.1-$2).
- LayerZero `quoteSend` used empty `extraOptions`/`composeMsg`/`oftCmd` at ETH pin 26740774 (native fee 0.00099093 ETH); actual delivered gas/options may adjust fee by ~$0.1-$2.
- We did not enumerate every one of the 11,000+ historical permits for smaller p4 amounts; p4 bank 7,224.90 OPEN remains conditional on some permit recipient <= bank balance; irrelevant to unprivileged attacker gate.
- Code source verified via Etherscan V2 from dossier artifacts and deployed bytecode hashes matched; no upgrade path on Staking/Bank.
