# EX-16 negative controls and live state checks

Pinned blocks: Ethereum **26682458** (hash `0xb591aff53aeb7403e4a0ccf076c6a9cef4bc6fb60c59514806b5c3e38cb22142`, ts 1797900611); Optimism **161150951** (hash `0x75ee1bfac0cc302c6daef1828df71fa781c65a87753439181126de28ada33ee2`); Polygon **99463437** (hash `0xcacd5e5e45f0abad90c568d42eb978422b3497cb6af0b62325376098a938c229`).

1. **Positive control (historical fork, block 25817965):** exact historical exploit replay = `2941350352900037140` wei WETH (**2.9413503529 WETH**); BigInt/Foundry trace in `historical_replay.log` and script test `script_historical_replay.log`. Confirms the bug existed on deployed `d68b055f...`.
2. **Live ETH ENS/WETH vault `0x7c687f...` at block 26682458:**
   - lower-boundary attack (push below lower tick 32000, mint, restore, burn, swap): k=100..138170 bps => **loss 0.558–1.566 WETH** (best loss 0.5588 WETH at large k; at historical k=138170 loss 0.6256 WETH).
   - upper-boundary attack from current tick 62562 (> upper 60000): **loss 1–16 wei ENS** (no range crossing; dust rounding).
   - With optional extra restore 100–1000 bps: losses 0.626–0.631 WETH. No profit.
3. **Live ETH DAI/USDC 0x50379 (TVL ~$453k, impl b542d5):** lower attacks all k => losses **44.87–48.24 DAI**; upper attacks => losses ~0.1047–0.1144 USDC (token1 6-dec = $). No profit.
4. **Live ETH DAI/USDC 0xabddaf (TVL ~$307k, impl b542d5):** lower attacks all k => losses **163.08–178.02 DAI**; no profit.
5. **Live OP WETH/USDC.e `0x38b2...` (TVL ~$633, impl 5c00be):** only positive live candidate: lower attack profits rise with mint ratio: k=10000 bps loss 0.004655 WETH; k=50000 profit 0.0008151 WETH ($1.21); k=138170 profit 0.0024252 WETH ($3.60); k=500000 profit 0.0031618 WETH ($4.70); k=1,000,000 profit 0.0033439 WETH ($4.97, no extra USDC loan; need0=54.634 WETH); k=2,000,000 profit 0.0034857 WETH ($5.18, need0=109.269 WETH + 1,540.68 USDC.e loan); k=50,000,000 max sampled 0.0035642 WETH ($5.30, need0=2,731.7 WETH + 441,150 USDC.e). Extra restore 100 bps lowers profit. Upper direction negative.
   - **Repeat test** (k=2,000,000, no snapshot): iteration 0 profit 0.0034857 WETH; iteration 1 **loss 0.0127277 WETH**; iteration 2 **loss 0.0128036 WETH** — one-shot, not loopable.
   - Flash liquidity at OP pinned block: Morpho Blue `0xBBBB...` WETH balance **0**, USDC.e balance **0**, native USDC 0; Balancer V2 Vault WETH **18.08**, USDC.e **4,642.99** (insufficient for 54.6+ WETH required; max profit with 18 WETH <$4.5); Aave V3 Pool direct WETH balance 0 (aToken reserve check not fully enumerated; any Aave/Uni flash fee 0.05% on 54.6 WETH =0.0273 WETH > profit).
   - Thus no feasible zero-fee flash loan for the profitable-size point; own capital needed = 54.6 WETH ($81,208.80) for $4.97 gross or 109.3 WETH ($162,417.59) for $5.18 gross; repeat loses money; net after any real flash fee is negative.
6. **Exit-only implementation (`af4edbd5...`, `2d82c249...`, `5fac83c6...`):** no public `mint()` on live ABI/source (28 pools, 26 active); not fork-tested in this package (source/recon control; UNVERIFIED fork revert).
