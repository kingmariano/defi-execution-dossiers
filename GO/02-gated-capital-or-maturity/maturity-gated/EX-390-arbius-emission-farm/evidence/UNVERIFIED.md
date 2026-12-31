# UNVERIFIED / caveats — EX-390

- Exact Arbitrum L1 data fee precompile could not be read via public RPC (`ArbGasInfo` calls reverted); we conservatively budgeted $0.01 total L1 data fee (Ethereum base fee at pin was 0.053 gwei and a sample 69-byte Arbitrum tx used L1 gas 184, so true fee is far below $0.01).
- Future AIUS pool price/liquidity and validator/owner behavior beyond the pin are not verified; the plan uses live QuoterV2 quotes at pin and strict `MIN_WETH_OUT`.
- `veStaking.periodFinish` was already expired at pin; first claim transfers 7,793.044 AIUS veRewards to VeStaking and restarts periodFinish, but this does not change pseudoSupply or the attacker reward math (verified in source and fork test).
- Long-horizon target growth projection (after 30/90/365 days) is an indicative model assuming unchanged engine/admin/pool; not counted in `expected_profit_now_usd` or `max_profit_usd`.
- Exact private relay availability for Arbitrum One (bloXroute/Timeboost) is not verified; default route is direct sequencer RPC with MIN_WETH_OUT and optional PRIVATE_RPC_URL.
