# EX-16 Arrakis V1 (G-UNI) — guarded Ethereum broadcast package

**Verdict: NO-GO** (`no_go`). Live state checked at Ethereum block **26682458** (also Optimism 161150951, Polygon 99463437). The historical 2026-08 exploit is real and reproduces on a fork at parent block **25817965** (**2.941350352900037140 WETH** surplus, tx `0x6ae3af4b2f25a56594de99cfb31369150dd9ac059c49efe04b9e3e0163dbc672`), but the live vault state is unprofitable and no live vault across three chains yields an economically viable extraction after costs (the only positive live candidate, OP vault `0x38b2...`, is a one-shot theoretical gross $5.30 requiring 109–2731 WETH flash/own capital with no zero-fee flash liquidity, and second iteration loses $19). This package is complete and guarded for auditability even though the verdict is NO-GO.

## Exact addresses / code
- Ethereum factory proxy `0xEA1aFf9dbFfD1580F6b81A3ad3589E66652dB7D9` impl `0xb9bb2856e0af9d3e855b0173a40059fc29b632da`; factories Optimism `0x2845c6929d621e32B7596520C8a1E5a37e616F09`, Polygon `0x37265A834e95D11c36527451c7844eF346dC342a`.
- ETH `ArrakisVaultV1` impl `0xd68b055fB444D136e3aC4dF023f4c42334F06395` (sha256 `0x31aa4c25...`), `GUniPool` impls `0xb542d5cb...` / `0xb5461367...`; OP impl `0x5c00be31...` / `0x8582bf14...`; Polygon impl `0xec6402ed...` / `0xd2bb190d...`; immutable exit-only impls `0xaf4edbd5...` (ETH), `0x2d82c249...` (OP), `0x5fac83c6...` (Polygon). All factory manager=0, proxyAdmin=0; vault EIP-173 admin slot=0 (immutable).
- Historical target vault `0x7c687f775A3b73BBAb0E15832F24caaB5D53bDDe`, UniV3 pool `0xb9C4a5522a2f8bA9E2fF7063Df8C02ed443337A3`, WETH `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2`, ENS `0xC18360217D8F7Ab5e7c516566761Ea12Ce7F9D72`, Morpho Blue `0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb`.
- Best live near-positive vault (NO-GO): Optimism `0x38b26d26e575b70ae37f7390a22711500773a00e` (WETH/USDC.e, impl `0x5c00be31...`, pool `0x85149247691df622eaf1a8bd0cafd40bc45154a9`).

## Commands (env names only; dry-run default; no keys in files/commands)
```bash
cd execution-campaign/reports/EX-16-arrakis-v1-spot-price-mint-burn/broadcast
chmod +x run.sh
# Dry-run on live state (simulates and aborts on unprofitable live state) — needs RPC_URL env only:
export RPC_URL="<ethereum-mainnet-rpc-url>"
./run.sh --dry-run
# Positive-control historical proof on fork at parent block 25817965 (read-only fork; no broadcast):
./run.sh --dry-run --fork-block 25817965
# User-only broadcast (NO-GO: should not be used on live state; script preflight/profit guard aborts):
export PRIVATE_KEY="<user-key-env>"
export CONFIRM_BROADCAST=I_UNDERSTAND_SEND_ETH_TX
./run.sh --broadcast
unset PRIVATE_KEY CONFIRM_BROADCAST
```
Dependency: Foundry 1.10.1 (`forge`, `cast`). `broadcast/lib/forge-std` is vendored (not listed in verdict files).

## Preflight / abort conditions
- `cast chain-id` must equal **1**; abort otherwise.
- `vm.envString("RPC_URL")` must be set; no key-bearing URLs stored in files.
- Script requires `MIN_PROFIT_WEI` (default `0.01 ether`); live state attack reverts on Morpho flash repayment or fails profit guard, so nothing broadcasts.
- `--broadcast` requires `CONFIRM_BROADCAST=I_UNDERSTAND_SEND_ETH_TX` and `PRIVATE_KEY` in env; `run.sh` refuses otherwise.
- Expected dry-run at historical fork: `WETH profit wei 2941350352900037140` (~2.9413503529 WETH); live state: revert/profit-abort.
- Simulation evidence: `../evidence/historical_replay.log`, `../evidence/current_state_negative_controls.md`, `../evidence/fork_scan_results_eth.json`, `../evidence/fork_scan_results_op.json`.

## Private mempool / MEV route
- **Ethereum mainnet (historical package):** do not use public mempool; use **Flashbots Protect RPC `REDACTED`** (`--rpc-url REDACTED` with `--broadcast` only on a state proven profitable), or MEV Blocker `https://rpc.mevblocker.io`; bundle/private tx avoids copycat front-running. Alternative: bloXroute protected RPC / Titan builder. For simulation keep read-only fork.
- **Optimism candidate:** OP Stack sends transactions directly to the sequencer (`https://mainnet.optimism.io`); there is no public mempool/Flashbots; ordering is sequencer FCFS. Atomic single-transaction call is mandatory; no private endpoint assumed.
- Copycat risk: once price-skew/mint/burn sequence is publicly visible on Ethereum/OP, searchers can replicate; historical exploit was atomic in one tx.

## Explorer links
- Ethereum: `https://etherscan.io/address/0x7c687f775A3b73BBAb0E15832F24caaB5D53bDDe` · tx `https://etherscan.io/tx/0x6ae3af4b2f25a56594de99cfb31369150dd9ac059c49efe04b9e3e0163dbc672`
- Optimism: `https://optimistic.etherscan.io/address/0x38b26d26e575b70ae37f7390a22711500773a00e`
- Polygon: `https://polygonscan.com/address/0x38e7e05dfd9fa3de80db0e7ac03ac57fa832c78a`

## Bridge / funding routes (ETH treasury)
- **Ethereum mainnet:** no bridge for ETH profit; gas is ETH; WETH profit can unwrap to ETH or swap to USDC; Ethereum -> target-chain funding not needed if executing on mainnet.
- **Optimism:** ETH -> OP via canonical OptimismPortal deposit (~10 min, L1+L2 gas ~$0.5–2) or Across/Stargate (~1–5 min, ~0.05–0.2% fee); gas token ETH acquired by bridging/CEX. OP WETH profit -> ETH via canonical withdrawal (7-day challenge + L1 finalize gas) or Across/Stargate fast bridge (~minutes, ~0.05–0.2% + gas); fallback CEX swap WETH->USDC then withdraw. Live quotes UNVERIFIED.
- **Polygon:** ETH -> Polygon via canonical PoS bridge (~30 min–1 h, gas) or Across/Stargate (~minutes, ~0.05–0.2%); profit back via same; fallback CEX USDC. Live quotes UNVERIFIED.

## Rollback / exit if first tx lands but second fails
Attack is designed atomic in one tx (Morpho flashLoan callback revert rolls back everything if skew/mint/burn/repay fails). If a non-atomic variant is used, do not proceed; recover any residual tokens by swapping back on the UniV3 pool and unwrap WETH. For the historical package, the live state is NO-GO so `run.sh` dry-run/live should abort; do not send.
