# EX-55 — cross-chain funding, gas token, and repatriation (Ethereum treasury)

**Treasury chain = target chain = Ethereum mainnet (chain ID 1). No bridge is used.**

## ETH → target chain
- **Route:** none; same chain. Native ETH is the gas token and is already the treasury asset.
- **Capital asset:** WETH. Wrap ETH via WETH9 `deposit()` (contract `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2`) or buy WETH on Uniswap V3 / CEX; 0.33 WETH recommended (`0.33 * $1483.598444 = $489.59` at pinned pool price).
- **Fee / time / minimum:** wrap fee = gas only (~46k gas for WETH deposit, or zero if treasury already holds WETH); time < 12 s; minimum = dust.
- **Fallback:** existing WETH treasury balance; Uniswap V3 WETH/USDC 0.05% pool `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640` or 0.3% pool `0x8ad599c3A0ff1De082011EFDDc58f1908eb6e6D8`; centralized exchange withdrawal to mainnet.

## Target chain → ETH (profit exit)
Profit after the two vault withdrawals is in **USDC + WBTC + WETH** (no bridge needed):
- Measured at pinned block 26,682,521 for the 0.33 WETH package: `189.348316 USDC`, `0.00141819 WBTC`, plus WETH delta (principal returned + `0.066694064031664393 WETH` profit).
- **Exit swap:** Uniswap V3 `SwapRouter02` `0x68b3465833fb72A70ecDF485E0e4C7bD8665Fc45`, `exactInputSingle(fee=500)`:
  - USDC → WETH via 0.05% pool `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640` (0.05% fee; negligible price impact at $189).
  - WBTC → WETH via 0.05% pool `0x4585FE77225b41b697C938B018E2Ac67Ac5a20c0` (0.05% fee; negligible price impact at 0.0014 WBTC).
  - Unwrap all WETH with `WETH.withdraw(all)` → native ETH to attacker EOA.
- **Measured exit result (fork test at block 26,682,521):** gross after swaps = `0.237575458401230171 ETH` = **$352.466580** at pinned ETH price; exit gas = 413,335; exploit gas incl. 2 approvals = 1,521,410; total 1,934,745 gas. At pinned base fee 80,372,436 wei (0.08037 gwei), gas cost = `0.00015550016868882 ETH` = **$0.230700**. Net after gas = **$352.235881**.
- **Fees/time/minimum:** swap fee = 0.05% per non-WETH output token (already reflected in fork result); fill < 1 block (~12 s); no minimum beyond swap dust; no bridge fee/time/minimum; ETH arrival is instant in the same wallet.
- **Fallbacks:** 0.3% Uniswap V3 pools (`0x8ad599c3A0ff1De082011EFDDc58f1908eb6e6D8` USDC/WETH and `0xCBCdF9626bC03E24f779434178A73a0B4bad62eD` WBTC/WETH), 1inch/CoW Swap aggregation, or keep USDC/WBTC/WETH in kind (already worth the same at pinned prices).
- **Repatriated net:** **$352.24 now** at 0.33 WETH capital, after measured swap + gas. Worst-case exit failure only leaves the attacker holding USDC/WBTC/WETH (no principal loss beyond gas).

## Relayer / private submission (Ethereum)
- **Primary:** Flashbots Protect RPC `REDACTED` (`BROADCAST_RPC_URL` default) — no public mempool exposure.
- **Alternative:** MEV Blocker `https://rpc.mevblocker.io`.
- **Atomic same-block option:** Flashbots relay `https://relay.flashbots.net` `eth_sendBundle` containing the 8 EOA transactions (or all 13 incl. exit) with sequential nonces. This is required to prevent a copycat acting between the trigger deposit and the inflated-share deposit. All tx calldata is in `broadcast/tx.json`; the Foundry script computes shares dynamically.
