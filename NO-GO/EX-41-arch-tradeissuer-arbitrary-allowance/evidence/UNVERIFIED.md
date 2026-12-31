# EX-41 — UNVERIFIED items and exact blockers

1. **Source ↔ deployed-bytecode local recompilation.**
   - What is verified: runtime bytecode hashes/sizes at dossier and fresh pins are identical
     (`evidence/code_hashes_pin_vs_fresh.json`), verified source was extracted from the
     archived Etherscan V2 standard-json (`evidence/TradeIssuerV3_verified_source.sol`,
     `evidence/TradeIssuerV2_verified_source.sol`), and deployed behavior is fork-tested at
     Polygon block 99463301 (`evidence/fork_exploit_and_controls.log`).
   - Blocker: full archived dependency graph (chambers, solmate, OpenZeppelin, remappings,
     exact compiler settings) was not locally rebuilt; no independent compile-and-match
     comparison was performed. Behavior on deployed code is proven directly on fork.
2. **bloXroute Polygon Private Transactions (`polygon_private_tx`) live submission.**
   - Endpoint `https://api.blxrbdn.com/`, method `polygon_private_tx`, Authorization header,
     and entry-tier pricing ($0.060 attempted / $0.240 landed) are taken from bloXroute
     documentation captured 2026-12-22.
   - Blocker: no bloXroute account/Authorization header was available in the workspace, so no
     live submission test or fee debit was performed. Exact current pricing/auth must be
     confirmed before relying on it.
3. **Polygon native Private Mempool endpoint.**
   - Public reporting says Polygon offers a private mempool with a free tier and “one RPC URL”
     swap; exact public RPC URL/header was not found in the fetched docs.
   - Blocker: endpoint URL not verifiable from workspace/docs accessed; do not assume any URL.
4. **Cross-chain Relay quotes not executed.**
   - Quotes are raw live API responses (`evidence/relay_eth_to_polygon_0.01eth.json`,
     `evidence/relay_polygon_weth_to_eth.json`) for 0.01 ETH -> POL and full WETH exit -> ETH.
   - Blocker: hard rule prohibits broadcasting/moving funds; actual fill may differ with
     live price/fee/slippage and destination state. Destination origin gas was quoted in POL.
5. **Pinned fork reproducibility RPC.**
   - Polygon historical state at block 99463301 was served by a paid archive endpoint read
     from `.env` (`DRPC_API_KEY` env name only; key-bearing URL is not stored in any file).
     Public RPCs may prune historical state.
   - Blocker: reproducing `forge test` at pin 99463301 requires a Polygon archive RPC supplied
     by the user via `RPC_URL`; raw state reads and pinned block JSON are saved in evidence.
6. **Gas estimate vs realized transaction gas.**
   - `forge script` dry-run estimated 6,617,770 gas at a max-fee context (575 gwei estimate,
     base fee 250 gwei, priority 75 gwei); fork executor constructor measured 5,431,299 gas
     internally (test gas 5,200,829). Actual live tx gas depends on calldata/state/refunds and
     gas price at broadcast.
   - Blocker: no broadcast; net used a conservative 6,617,770 × 300 gwei = $0.111 gas cost.
     Any gas price from ~275–575 gwei leaves net ~$1.56–$1.66, still < $5.
7. **Point-in-time prices.**
   - ETH $1487.504, POL $0.05589, USDC $0.999844, WBTC $44,990.96 from DefiLlama
     (`evidence/prices_defillama.json`); WEB3 $0.568860 from GeckoTerminal.
   - Blocker: prices/fees change; exact USD realized on exit depends on live pool state and
     prices. Even at the dossier's $1.9 upper bound, net remains < $5 and one-shot.
