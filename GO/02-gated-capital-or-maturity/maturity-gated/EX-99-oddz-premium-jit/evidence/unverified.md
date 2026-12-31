# EX-99 UNVERIFIED items / limitations

1. **Broadcast dry-run end-to-end via public RPC**: The forge test harness executed the full atomic
   deposit+unlock -> day14 warp -> exit path at pinned block 104003727 (8/8 tests, see
   `fork_proof_final.log`). The `broadcast/script/EX99Oddz.s.sol` compiled and its preflight/read path
   passed in `forge script`; full dry-run simulation through our local rate-limited RPC proxy timed out
   while fetching the ~1,100 storage slots written by the `getDaysActiveLiquidity` backfill loop.
   Use a reliable/archival RPC (own node or paid endpoint) for `./run.sh --dry-run`.
2. **Live quote execution**: Across/Relay/Kyber quotes were fetched live at ~21:00 UTC on 2026-12-24 via
   their public APIs and are saved in `bridge_quotes.json`; actual execution may differ by minor
   slippage/fees. Final optional Ethereum USDC->ETH conversion is estimated at 0.05% Uniswap V3 fee +
   ~$0.024 gas (not live-quoted); keeping USDC raises net by ~$0.28.
3. **BSC legacy Oddz sibling**: contract `0x552126...` has `token()`/`pool()` but no `optionStorage()`
   selector (reverts); BSC legacy oUSD `0x99f29c...` holds 6.351220 USDC. Same stale-option path on BSC
   is UNVERIFIED (no verified option-storage queue).
4. **Avalanche private mempool**: no canonical Flashbots Protect/MEV-Blocker relay exists on Avalanche
   C-Chain; exact validator private submission endpoint is provider-specific and unverified. Mitigation:
   one atomic executor transaction + execution near UTC day end + own/trusted private RPC.
5. **Gas estimate for Across deposit on Avalanche (~150,000 gas)** and transaction intrinsic/calldata
   overhead are estimates; total gas ~33.4M gas is dominated by measured 31.75M execution gas.
6. **Opportunity cost** uses 4% APY assumption (not a live market rate).
7. **Pool bytecode is unverified source**; behavior/selectors were re-derived from verified
   OddzLiquidityPoolManager/IOddzLiquidityPool interfaces plus deployed bytecode execution on the fork.
