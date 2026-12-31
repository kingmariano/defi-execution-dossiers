# EX-114 UNVERIFIED / limits

- Private mempool on Robinhood Chain: no Flashbots/MEV Blocker/builder relay verified for chain 4663. Robinhood Chain is Arbitrum Nitro; transactions go to the sequencer. Ordering protection cannot be verified from RPC; assume first-come-first-served and copycat risk if a victim deposit is pending.
- Victim timing: no external depositor exists at pinned block 145880000; whether/when anyone deposits is UNVERIFIED and not controllable (vault/game logs zero since dossier pin; game dormant 63.24 days). This is the decisive NO-GO blocker.
- Vault/CrashGame source is unverified on Blockscout; behavior is proven by executing deployed bytecode on fork at block 145880000 (7 tests) and matching dossier code hashes. A full decompiler source match was not performed.
- Morpho Blue USDG-collateral/collateralized-loop market set was not exhaustively enumerated; no loop can create a victim deposit, and any leverage would add liquidation risk without removing the trigger gate. Label: UNVERIFIED for completeness, not needed for NO-GO.
- Future upgrade/pause/owner action is unknown; preflight checks owner/operator/code/state but cannot predict future actions.
- USDG is Global Dollar (Paxos) with possible freeze/blacklist; token control powers not audited beyond standard ERC20 calls.
- Fuzz suite from dossier was not rerun over 1,000 runs; deterministic fresh-pin fork tests cover the budget cases, control, same-block bypass, and Morpho flashloan.
