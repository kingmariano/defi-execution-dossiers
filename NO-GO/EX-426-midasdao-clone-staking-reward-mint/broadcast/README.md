# EX-426 MidasDAO clone-staking reward-mint — guarded broadcast package (NO-GO economics)

**Status:** NO-GO at 2026-12-31. At pinned block 104,491,238 the clone sequence still works mechanically (fork-tested), but **observable CROWN exit liquidity is $0.0991 while minimum gas is $0.184-$0.223**, and the residual 14,769 CROWN goes to the pre-existing 1-wei sCROWN dust holder on the next rebase. Expected net now is **$0** (negative after gas). Do not broadcast; package is complete/auditable.

## Addresses (Avalanche C-Chain, chain id 43114)
- CROWN V2: `0x39912d83acb4a373321387300f4fbe88aa5d6f14`
- E2 sCROWN clone: `0xeef736fefc77b9a49c6e6200fcf74bfc074a5080`
- E3 clone staking: `0xe752ed6e6e7aab8df272804c6edc242056dfb5e1`
- DC clone Distributor: `0xe4631790249be4db1ae8905b4144c85d80ba56e2`
- T2 Treasury: `0x6d9cfb705c7b7a5ca1c4565a47fa1b26fc1be3d0`
- CROWN/MIM pair: `0x089a9bf16453b519fab02e40d143c0dcf9083778`
- WAVAX/MIM pair: `0x781655d802670bba3c89aebaaea59d3182fd755d`
- CROWN/WAVAX pair: `0x9e551ac80b25b30395093e66a4581f77ebf309f9`
- Exploit tx already executed on mainnet: `0xd602574dfc8dec841fa68f97b341d38a1a0ed7f90abd265083422878bd865c8f` (block 104382153)

## Dry-run / preflight (default, no key)
```bash
export RPC_URL="https://api.avax.network/ext/bc/C/rpc"
./run.sh
```
Runs read-only fork preflight at block 104491238: asserts live state, simulates 2-rebase attack with 0.0001 AVAX seed (pre-gas output ~0.000205 WAVAX vs seed 0.0001 WAVAX = +$0.00059 before gas; gas ~$0.22 -> negative). No broadcast, no key.

## Broadcast (NOT recommended; negative expected value)
```bash
export RPC_URL="..."          # Avalanche C-Chain RPC
export PRIVATE_KEY="..."      # env only; never on CLI or in files
export CONFIRM_BROADCAST=1 N_REBASE=2 SEED_WEI=100000000000000
./run.sh                      # deploys MidasAttack(nRebase) with 0.0001 AVAX; unwraps and returns AVAX to sender
```
Script aborts if: chain id != 43114; `CONFIRM_BROADCAST!=1`; latest block older than 300s; CROWN decimals != 9; `E2.circulatingSupply() != 1`; `T2.excessReserves() <= 1e18`; E3 epoch not overdue or length != 28,800; DC `nextEpochTime > block.timestamp`; `N_REBASE` outside 1..20. Key read inside Foundry script via `vm.envUint("PRIVATE_KEY")`; never logged/printed.

## Expected output
- Mechanical sequence: seed 0.0001 AVAX -> 251.147436164 CROWN; stake -> E3.rebase()s; claim; unstake; sell CROWN (30% sell fee) -> MIM (~0.001 MIM for 2 rebases) -> WAVAX -> AVAX. Fork test `test_fork_current_attack_2` outputs `wavax_out_pre_gas = 205,027,993,175,031` wei (~0.000205 WAVAX, +$0.00059) vs gas ~1.9M × 20 gwei = 0.038 AVAX (~$0.22). Net negative. For reference the historical 2026-12-29 exploit earned 0.107682 AVAX (~$0.61) because the pool then held ~60 MIM; it now holds 6.635 MIM.
- No valid positive broadcast exists at current state; expected net = $0.

## Private mempool / ordering
Avalanche C-Chain has no canonical Flashbots/MEV Blocker/Titan builder relay; transactions gossip to validators. Mitigation: execute in one atomic contract-creation tx (as here), submit directly to a trusted/direct Avalanche RPC (`api.avax.network` or own node); bloXroute BDN private tx is a third-party option if subscribed (UNVERIFIED). A copycat can copy the constructor calldata only if it sees the pending tx; because the exploit is state-permissionless and negative-value, copying has no profit.

## Unsigned tx & rollback
- `unsigned_tx.json`: unsigned contract-creation tx (creation bytecode + constructor arg nRebase=2, value 0.0001 AVAX, placeholder sender `0x...0001`); sign locally, never commit keys.
- Rollback/exit: single transaction; if it reverts nothing changes except gas. Worst-case loss = 0.0001 AVAX seed + gas (~0.04 AVAX ≈ $0.22) = ~$0.22. There is no profit to repatriate.
- Cross-chain funding/repatriation: see `evidence/bridge_routes.md` (Avalanche Bridge/Core, Stargate; live quotes UNVERIFIED due API key/rate limit); any bridge fixed fee exceeds gross exit.

## Explorer
`https://snowtrace.io/address/0xe752ed6e6e7aab8df272804c6edc242056dfb5e1` · tx `https://snowtrace.io/tx/0xd602574dfc8dec841fa68f97b341d38a1a0ed7f90abd265083422878bd865c8f`
