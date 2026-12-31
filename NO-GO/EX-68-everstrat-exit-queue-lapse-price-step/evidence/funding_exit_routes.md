# EX-68 — ETH treasury funding and repatriation routes (Ethereum mainnet, chain ID 1)

## Funding: ETH → target chain

- **Treasury chain = target chain = Ethereum mainnet (chain ID 1).** No bridge needed.
- **Asset:** native ETH (also gas token). **Fee:** $0 bridge / $0 gas-token swap. **Time:** instant. **Minimum:** any wei; default route uses 0.2 WETH (~$295.89).
- **Gas-token acquisition:** native ETH already treasury; no swap/bridge. At pinned block 26,682,540 baseFee = `0.082329129 gwei`. Estimated actor gas for conditional queue+cancel+sell ≈1,050,000 gas → `0.00008645 ETH` ≈ `$0.1279` (harness test gas 3,841,999 → `$0.4679` including test setup/keeper call).
- **Fallback if capital starts on another chain:** bridge to Ethereum via native rollup bridge / Across / Stargate (not needed; adds fee/time/bridge risk, not priced). No CEX KYC route required.

## Repatriation: target chain → ETH

- **Route (primary):** EVE → WETH via Uniswap V3 SwapRouter `0xE592427A0AEce92De3Edee1F18E0157C05861564` `exactInputSingle(fee=3000)` on pool `0xf903C84644be2FEf2dff7D72972025B26526f0f4` (token0=EVE, token1=WETH), then `WETH.withdraw(amount)` to native ETH. Pool at pin: `447.138615398284613324 EVE / 0.597976130550771053 WETH`, liquidity `108,146,872,023,411,201,425`, tick `-72245`, V3 spot `0.000728790 WETH/EVE` (`$1.0782/EVE`) vs NAV base `$1.0473/EVE` (~3.0% premium).
- **Fee / time / minimum:** 0.3% pool fee + price impact; time <1 min; minimum any. Immediate 0.2 WETH → EVE → WETH roundtrip in fork returned `0.198839936630895491 WETH` (loss `0.001160063369104509 WETH` ≈ `$1.716`).
- **Fallback exit:** protocol AMM `0x42c618D9457BE7cb3b836F7FD3332E2800C48a8b` `exit(requestedETH,max,priceTolerance)` at NAV base price — but `freeBalance()=0`, so any positive exit queues into the current batch; settlement needs keeper `priceBatch()` after 24h (`minBatchAge`) and `processRequests()`; time >24h + keeper liveness, minimum 0.001 ETH (`minBatchExitETH`). Trigger `AMM.enter` is whitelist-gated (`Whitelist.disabled()=false`), but DEX buy and `exit`/`cancelRedemption` are permissionless.
- **No other EVE/WETH DEX pools** at Uniswap V3 fees 100/500/10000 or Sushi V2 at pin; CEX/OTC EVE exit **UNVERIFIED**.
- **Net repatriated value (conditional step, live pin):** modelled step gain `0.000038061834949730 ETH` ≈ **$0.0563 gross** (mark-to-NAV, not realized); minus ~1.05M gas $0.1279 = **-$0.0716**; the pool price does not automatically reprice to NAV, so selling EVE immediately after the modelled NAV drop does not realize the mark gain. No bridge fee; no positive net route at current state.
- **Bridge risk:** none in base path; fallback bridge risk only if capital starts off Ethereum.
