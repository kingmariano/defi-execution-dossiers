# EX-55 — UNVERIFIED items and exact blockers

1. **Legacy vault source is not verified on Etherscan (UNVERIFIED).**
   - Both legacy vaults (`0xDba8...` and `0x49bA...`) are unverified on Etherscan, runtime 23,643 bytes; no Solidity source exists locally.
   - Exact blocker: Etherscan source unavailable for these old deployments; only bytecode is available.
   - Mitigation performed: exploit is reproduced 1:1 against deployed runtime bytecode on a pinned mainnet fork at block 26,682,521; all raw calls are in `rpc_reads.json`, bytecode hashes in `code_hashes.json`, and runtime bytecode in `v1_runtime.hex` / `v2_runtime.hex`. Owner and admin selectors were inspected from runtime selectors; `impl`/`admin` EIP-1967 slots are zero (not upgradeable proxies).

2. **Owner-only setter semantics beyond function selectors (UNVERIFIED).**
   - `owner()` = `0x101a1B9Df497811b699576cd97B33C06b29A3165` on both vaults. Non-view owner selectors exist (e.g. `0xf2fde38b transferOwnership`, `0x715018a6 renounceOwnership`, plus setters `0xac1d0609`, `0xc1481fcc`, `0xfd327141`), but the unverified source does not let us label every setter's exact effect.
   - Exact blocker: no verified ABI/source; `paused()` reverts, no proxy upgrade slot, and live fork execution proves deposit/withdraw are open at the pinned block. Owner can only affect the path by transaction; use a private same-block bundle.

3. **Realized gas with priority tip / next-block base fee (UNVERIFIED exact final USD).**
   - Gas numbers are exact at pinned base fee (80,372,436 wei) using measured fork gas 1,934,745. Actual next-block priority fee and base fee will vary.
   - A 0.1 gwei effective gas price costs ~$0.287 vs $0.231 at base fee; net changes by <$0.06. No blocker.

No other claims are unverified: code hashes, pool prices, hidden `tokensOwed` values, profit, negative controls, and capital all have pinned RPC/fork evidence in this folder.
