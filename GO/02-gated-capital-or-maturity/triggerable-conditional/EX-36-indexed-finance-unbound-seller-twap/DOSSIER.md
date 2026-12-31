# Indexed Finance — UnboundTokenSeller TWAP/premium drain on stranded DEGEN RUNE

## Identifier
- Campaign: remaining-defi-categories, wave 9, agent 17, target `indexed-finance` (queue rank 434, track farm-leverage)
- Verdict: **EXTRACTABLE / MEDIUM** (no EX number assigned here; parent assigns)
- Chain: Ethereum mainnet (chain id `1`), pinned block `26678950`
- Class: FARM-14 (oracle manipulation) + FARM-08 (automation/path validation) / U-06
- PoC: `research/campaigns/remaining-defi-categories/waves/wave_9/work/indexed-finance/fuzz/test/IndexedSellerExploit.t.sol` (`test_sellerOraclePremiumDrain`), PASS at block 26678950
- Evidence log: `research/campaigns/remaining-defi-categories/waves/wave_9/work/indexed-finance/evidence/seller_poc.log`

## Protocol and contracts
Indexed Finance is an Ethereum index-pool protocol. Each pool can unbind tokens that leave its index; the unbind handler transfers those tokens to a per-pool `UnboundTokenSeller` contract, which is supposed to sell the stranded tokens for tokens still desired by the pool. The DEGEN pool's `UnboundTokenSeller` holds **11,209.545628035386346553 RUNE** left over from an earlier RUNE unbind. It prices swaps using the shared `IndexedUniswapV2Oracle` short TWAP (20 minutes minimum, 2 days maximum) and pays the caller a "premium" equal to `maxAmountIn - amountIn` in the input token.

| Role | Address | Notes |
|---|---|---|
| Exploit target: DEGEN `UnboundTokenSeller` (proxy) | `0xBe54f877a0B4B85c01456af1ec95426C70925334` | implementation `0x2F0869D7AFd6638d2c83Fb2bfD79d5956D0cB952` (verified `UnboundTokenSeller`); `premiumPercent=2`; holds 11,209.545628035386346553 RUNE at pinned block |
| DEGEN index pool (proxy) | `0x126c121f99e1E211dF2e5f8De2d96Fa36647c855` | `SigmaIndexPoolV1` via `SigmaFallThrough` `0x81ddAE...`; controller `0x5b470a8c134D397466a1a603678dadda678cbc29`; desired token RGT with `desiredDenorm > 0` |
| Oracle | `0xFa5a44D3Ba93D666Bf29C8804a36e725ecAc659A` | `IndexedUniswapV2Oracle`; `updatePrice(address)` is permissionless |
| RGT/WETH Uniswap V2 pair (thin) | `0xDc2b82Bc1106C9c5286e59344896fB0ceb932f53` | ~9,599.206 RGT / ~0.063342 WETH at pinned block; no depth floor in oracle |
| RUNE token | `0x3155BA85D5F96b2d030a4966AF206230e46849cb` | token sold by the DEGEN seller |
| RGT token | `0xD291E7a03283640FDc51b121aC401383A46cC623` | desired DEGEN pool token |
| RUNE/WETH Uniswap V2 pair | `0x8d2A4cC2E2cA0f7ab011b686449DC82C3aF924c7` | used by PoC to realise RUNE into WETH |
| Uniswap V2 factory / router | `0x5C69bEe701ef814a2B6a3EDD4B1652CB9cc5aA6f` / `0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D` | permissionless pair creation / swaps |

## Bug
Two validation gaps combine in `UnboundTokenSeller.executeSwapTokensForExactTokens(tokenIn, tokenOut, amountOut, path)`:

1. **Manipulable oracle pricing.** The maximum amount the seller is willing to pay is computed by `calcOutGivenIn(tokenOut, tokenIn, amountOut)` from the `IndexedUniswapV2Oracle` TWAP (20 min–2 day short window, with no liquidity/depth floor). `updatePrice` is permissionless, and the RGT/WETH pair holds only ~0.0633 WETH. A buy of `8 * WETH reserve` ≈ `0.5067 WETH` moves the pair spot price ~81x; after 20 minutes the oracle TWAP returns that inflated RGT price. The `premiumPercent=2` formula `_maximumPaidValue(value) = 100 * value / (100 - 2)` then values `D` RGT at nearly the seller's whole RUNE balance, so `maxAmountIn` in RUNE reaches `11,209.545628... RUNE`.
2. **Unvalidated arbitrary swap path.** The only path check is `path[0] == tokenIn && path[path.length-1] == tokenOut`. There is no intermediate-token whitelist, minimum path length, or "must use canonical pair" check. The attacker deploys a fake ERC-20, creates two Uniswap V2 pairs (`RUNE/FAKE` and `FAKE/RGT`) with dust RUNE liquidity, and routes `RUNE -> FAKE -> RGT`. `router.swapTokensForExactTokens` delivers exactly `amountOut` RGT to the pool while charging the seller only dust RUNE. The contract then refunds `premiumPaidToCaller = maxAmountIn - amountIn` in RUNE to the caller — which is essentially the seller's *entire* RUNE balance.

The seller is permissionless to call (only `_lock_`) and `gulp(tokenOut)` updates the DEGEN pool's RGT record to match the delivered RGT.

## Path / reproduction
1. Deploy the attacker contract; deposit `5 WETH` working capital.
2. Align time to the next hour (`T0`), seed a little RUNE via the WETH/RUNE pair, then buy RGT with `8 * WETH reserve` (~`0.506739868 WETH`) on the RGT/WETH pair to push spot ~81x (received `8,529.775949063400055477 RGT`).
3. Permissionlessly call `oracle.updatePrice(RUNE)` and `oracle.updatePrice(RGT)` at `T0` (both returned `true`).
4. Wait ≥20 minutes (`vm.warp(T0 + 1300)`, `vm.roll(+120)`), keeping the manipulated RGT inventory off the market so the pair stays marked up.
5. Binary-search `D` so `seller.calcOutGivenIn(RGT, RUNE, D) <= seller RUNE balance`; at this state `D = 179.291523751318182530 RGT` gives `maxAmountIn = 11,209.545628035370342536 RUNE`.
6. Deploy `FakeToken`, create `RUNE/FAKE` and `FAKE/RGT` Uniswap V2 pairs, seed them with tiny RUNE + huge FAKE and `20*D` RGT respectively.
7. Call `seller.executeSwapTokensForExactTokens(RUNE, RGT, D, [RUNE, FAKE, RGT])`. Router charges `52,952 wei RUNE` from the seller, delivers `D` RGT to DEGEN, and the seller transfers `premiumPaidToCaller = 11,209.545628035370289584 RUNE` to the attacker. DEGEN `gulp(RGT)` records the new balance.
8. Remove the attacker's fake pairs' liquidity, swap the remaining RGT and all received RUNE back to WETH on the canonical pairs to restore price and realise profit.

PoC:
`research/campaigns/remaining-defi-categories/waves/wave_9/work/indexed-finance/fuzz/test/IndexedSellerExploit.t.sol`

Reproduce (from the workspace root, key loaded from `.env`):
```bash
cd research/campaigns/remaining-defi-categories/waves/wave_9/work/indexed-finance/fuzz
set -a; . [local-workspace]/.env; set +a
export DRPC_RPC="https://lb.drpc.org/ogrpc?network=ethereum&dkey=$DRPC_API_KEY"
forge test --fork-url "$DRPC_RPC" --fork-block-number 26678950 --match-test test_sellerOraclePremiumDrain -vv
```
Result: `[PASS] test_sellerOraclePremiumDrain() (gas: 13546723)`.

## Before / after state (pinned block 26678950)
| State | Before | After |
|---|---|---|
| DEGEN seller `0xBe54f877...` RUNE balance | `11,209.545628035386346553` RUNE (`11209545628035386346553` wei) | `16,004,017` wei RUNE (`0.000000000016004017` RUNE) |
| `maxAmountIn` (premium basis) | — | `11,209.545628035370342536` RUNE |
| `premiumPaidToCaller` (transferred to attacker) | — | `11,209.545628035370289584` RUNE |
| Actual RUNE paid by seller through fake path | — | `52,952` wei RUNE |
| DEGEN pool RGT balance | `257.207095273416355524` RGT | `436.498619024734538054` RGT (+`179.291523751318182530` = `D`) |
| DEGEN pool RGT record (`getTokenRecord`) | `257.207095273416355524` RGT | `436.498619024734538054` RGT (gulp synced) |
| Attacker WETH (start of tx) | `5.202213274263176443` WETH | `5.281386037982835746` WETH |
| Attacker net WETH profit | — | **`0.079172763719659303` WETH** |

Oracle observations at exploit time: RGT `priceAverage` = `2,767,863,270,620,410,258,217,394,778,258` (uq112x112, WETH/RGT), RUNE `priceAverage` = `45,174,182,916,987,218,678,237,723,154` (uq112x112, WETH/RUNE).

## Economics
- Gross realization on the thin Uniswap V2 RUNE/WETH pair after restoring RGT: **+0.079172763719659303 WETH**. At the historical WETH price used in this work (`$1,481.36`), that is **~$117.28** gross.
- PoC transaction gas: `13,546,723` gas. At pinned-block gas price `0.251 gwei`, gas cost = `0.0034005 ETH` ≈ **$5.04**, leaving **~$112.25 net**.
- No flash loan is required; ~5 WETH is supplied as working capital and ~all of it is recovered in the same transaction (`WETH start 5.2022 -> end 5.2814`).
- The extracted asset is `11,209.545628035370289584 RUNE`; the PoC conservatively sells it on the thin Uniswap V2 RUNE/WETH pool. Any deeper RUNE venue or OTC/CEX liquidity would change realized slippage, but the on-chain path already produces positive net WETH at the pinned state.

## Risks / caveats
- **Timing / TWAP gate:** the attacker must record oracle observations and keep the RGT/WETH price elevated for at least the 20-minute minimum TWAP interval (`SHORT_TWAP_MIN_TIME_ELAPSED = 1200s`; the PoC warps `1300s` and 120 blocks). Live execution needs the manipulated price to persist across that window; the thin 0.0633 WETH pair makes the initial move cheap (~0.5067 WETH for ~81x), but the position is exposed to arbitrage/MEV during the 20 minutes (a private bundle or quiet-market timing helps). The attacker does not need to hold RGT through the window if they repeatedly defend the price, but must hold the inventory in the simple PoC.
- **Gas-sensitive edge:** `13.55M` gas means the ~$117 gross profit covers gas only up to roughly `5.8 gwei` (`$117 / (13.55M * 1481 USD/ETH)`). At pinned-block `0.251 gwei` it nets ~$112; if mainnet gas rises above ~5.8 gwei the Uniswap V2 realization is no longer net positive (though selling RUNE elsewhere could improve it).
- **Pinned-block dependence:** seller RUNE balance and pair reserves are state-dependent. The finding is confirmed at block `26678950`; if the seller's RUNE is sold/withdrawn by a third party or the RGT/WETH pair is deepened, the profit bound changes. `updatePrice` observations must be writable at execution time (both calls returned `true` in the PoC).
- **Arbitrary-path component:** relies on permissionless Uniswap V2 `createPair`/`addLiquidity` and a self-deployed ERC-20; no allowlist blocks this on the router or seller.
- The `premiumPercent` is `2` (read from seller state/implementation), and `calcOutGivenIn` accepts RGT because DEGEN's `desiredDenorm` for RGT is nonzero.

## Other leads investigated and rejected
- **UniBurn pre-funded LP stash drain** (`UniBurn` `0x589f9D287766d810aafcCAEe3A133f22C13EB6F8`, ~15.26 ETH + FFF/DEFI5/CC10): minting fresh LP tokens for drained pairs to redeem the stash reverts with `ERR_UNI_TRANSFER` because the current `RestrictedIndexPool` (`0xC4f7F1Ca...`) blocks transfers to/from its stored Uniswap pair. PoC: `work/indexed-finance/fuzz/test/IndexedUniBurnExploit.t.sol` (fails as expected; log `evidence/uniburn_blocked.log`).
- **Redistributor** `0x05f1C2c4...` `restoreBalances()` reverts (`Uni::transferFrom: transfer amount exceeds spender allowance`).
- **DEGEN full `exitPool`** reverts because old RSR `0x8762...` is paused/migrated; remaining non-RSR pool value and DEGEN market price did not give a profitable exit.
- **Timelock / MultiTokenStaking / StakingRewards / SharesTimeLock / Vester** are owner/recipient-gated; no unprivileged withdrawal path.
