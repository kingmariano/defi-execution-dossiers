# EX-234 UNVERIFIED items and blockers

1. **Slingshot verified Solidity source** — Arbiscan V2 `getsourcecode` returned empty for core/module/executioner.
   Bytecode size/keccak, selectors, live role/registry views and fork execution were verified instead.
   This does not affect the verdict (the function path is fork-proven at the pinned block).
2. **Full arbitrary ERC-20 inventory of Executioner `0x3C6A…F69E0`** — Blockscout API was Cloudflare-403,
   Alchemy returned 429 monthly capacity, GoldRush returned 402 credit limit. Dossier's snapshot inventory plus
   fresh balance checks of FUSDC/USDC/USDC.e/WETH/DAI/native (only FUSDC 91,328 raw non-zero) and a recent
   Etherscan tokentx sample (61 transfers since block 245M, only 8 major tokens all zero) were re-verified.
   Any unknown additional dust token could only add value; even an extra $5 token would need its own
   deploy+attack gas and would be separate from the proven 91,328 fUSDC path.
3. **Minimum possible gas with hand-written assembly** — our Solidity exploit uses 623,265 deploy +
   313,186 attack internal gas. A hand-optimized bytecode could reduce this, but the absolute upper bound
   on gross exit value is $0.023395 (even at zero gas), which is 213× below the $5 GO floor, so the verdict
   cannot flip.
4. **Polygon Executioner native 0.238513 POL** — fresh live balance verified (`siblings_live_reads.json`);
   it is ~$0.0129 at POL $0.0541. The demonstrated Curve module path is ERC-20 only; reachability of native
   POL via this path was not proven. Even if reachable it is far below $5.
5. **L1→Arbitrum deposit gas** — live Across quote gives minDeposit 0.000323951692323640 ETH ($0.49694)
   and fee for 0.00092 ETH of 0.000004535870902112 ETH (~$0.00696); exact L1 transaction gas depends on
   base fee at execution. Fixed L1/bridge cost already exceeds gross exit $0.0234.
6. **Ethereum treasury repatriation** — live Across/LI.FI quotes verified for 0.001 ETH; amount equivalent
   to $0.023 is below the bridge min deposit. No profitable repatriation route exists.
