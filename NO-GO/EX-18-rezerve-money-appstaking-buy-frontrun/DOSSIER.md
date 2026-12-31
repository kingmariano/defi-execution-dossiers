# Rezerve Money — AppStaking `buyPosition` declared-value front-run / buyer overpay

- **Slug:** `rezerve-money` (queue rank 285, wave 6 agent 18)
- **Category / track:** Reserve Currency / stablecoins
- **Chain:** Ethereum mainnet (chain id 1), pinned block **26,677,439**
- **Primary contract:** `AppStaking` proxy `0xcD43c9c6ECCA33a0C3EF6E509f7559c5C5e46399`
  - EIP-1967 implementation: `0xF5df434c01802D7629AE80985ed2e60B7f8a920A`
  - Implementation runtime codehash (blastapi and flashbots agree): `0x343e35d38f099af0636b66dd92448bab7d51b74f436b672491c44349ce7b7b95`
  - Proxy runtime codehash: `0xc85f3e28967e09e119e04ddca9f0308532ce9c7160c84de7fac1db2a6b4ccacd`
  - RZR token: `0xb4444468e444f89e1c2CAc2F1D3ee7e336cBD1f5`
  - Resell fee recipient (`burner`): `0xc09efF55A915188A848aa8316Be36B5eF1096eE7`
- **Verdict:** EXTRACTABLE — confidence HIGH
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_6/work/rezerve-money/poc/test/RezerveAppStakingFrontRun.t.sol`
- **Run log:** `research/campaigns/remaining-defi-categories/waves/wave_6/work/rezerve-money/poc/poc_run.log`
  (`forge test --match-path test/RezerveAppStakingFrontRun.t.sol --fuzz-runs 1000 -vv`:
  `test_frontRunBuyPositionStealsBuyerFunds` PASS, `testFuzz_frontRunProfit` PASS 1000 runs)

## Summary

`AppStaking` lets a position owner split a position via `splitPosition(tokenId, splitRatio, to)` and then
raise the retained position's `declaredValue` back to any positive number with `increaseAmount(tokenId,
additionalAmount, addtionalDeclaredValue)` while supplying **zero** additional stake (`additionalAmount = 0`
is explicitly allowed as long as `addtionalDeclaredValue > 0`). `buyPosition(tokenId)` prices the NFT at
`position.declaredValue` and pulls that exact amount of RZR from the buyer, with **no minimum-amount /
slippage parameter and no check that `declaredValue` is backed by `position.amount`**.

An unprivileged position seller can therefore front-run a buyer's `buyPosition` transaction: split off
almost all of the staked RZR into a second NFT they keep, restore the original large `declaredValue` on
the now-tiny position for free, and let the buyer pay the full old declared value for ~1% of the stake.
The buyer receives an NFT whose `amount` is a tiny fraction of what they paid; the seller keeps both the
sale proceeds (minus a 1% resell fee) and the split-off stake.

## Vulnerable code path (verified Ethereum deployed source)

`research/campaigns/remaining-defi-categories/waves/wave_6/work/rezerve-money/raw/verified/1/AppStaking_impl/contracts/core/AppStaking.sol`:

1. `increaseAmount` (line 312) has no requirement that `additionalAmount > 0`; it only requires
   `addtionalDeclaredValue > 0 || additionalAmount > 0`, skips the token transfer when
   `additionalAmount == 0`, and then executes `position.declaredValue += addtionalDeclaredValue`.
2. `splitPosition` (line 372) splits `amount` and `declaredValue` pro-rata (`splitRatio`) between the
   original token and a new token, preserving the owner's claim to the split-off position.
3. `buyPosition` (line 260) sets `price = position.declaredValue`, calls
   `appToken.safeTransferFrom(msg.sender, address(this), price)`, pays `seller` (`price - resellFee`)
   and `burner` (`resellFee`), and transfers the NFT. It never validates that `position.amount` supports
   the price and exposes no buyer-supplied maximum price, so the seller can mutate `declaredValue`
   between the buyer's quote and execution.

## Attack path

1. Seller calls `createPosition(seller, 1_000e18, 1_300e18, 0)`: stakes 1,000 RZR and declares 1,300 RZR.
2. A buyer intends to buy the position for 1,300 RZR and submits `buyPosition(tokenId)`.
3. Seller front-runs the buyer:
   - `splitPosition(tokenId, 0.99e18, seller)` → original token keeps ~1% (`~10 RZR` amount,
     `~13 RZR` declared value) and a new token owned by the seller receives ~99% (`~990 RZR` amount).
   - `increaseAmount(tokenId, 0, 1_300e18 - smallPos.declaredValue)` → restores the original token's
     `declaredValue` to 1,300 RZR while transferring **0** additional RZR. The seller retains the
     ~990 RZR split-off position.
4. Buyer's `buyPosition(tokenId)` executes: buyer pays 1,300 RZR, seller receives 1,287 RZR after the
   1% resell fee (13 RZR to the burner), and the buyer receives an NFT with only ~10 RZR of `amount`.
   The seller still owns the `~990 RZR` split-off position.

## Before / after state (pinned block 26,677,439)

State at the fork block (deployed Ethereum contracts):

| Item | Value |
|---|---|
| `AppStaking.totalStaked()` | `174087635622882362709041` (`174,087.635622882362709041` RZR) |
| RZR balance held by `AppStaking` | `176,365.947288075862154208` RZR |
| Unaccounted residual RZR in `AppStaking` | `2,278.311665193499445167` RZR (`contract balance - totalStaked`) |
| `lastId()` | `427` |
| `periodFinish()` | `1761953411` |
| `rewardRate()` | `8483258166344954` wei RZR/s |
| RZR `totalSupply()` | `1469159625462227262449555` (`1,469,159.625462227262449555` RZR) |
| RZR balance of burner `0xc09e...` | `10,783.444520183003704716` RZR |
| RZR/USD (DefiLlama coins, snapshot 1797840484) | `$0.43033726792610427` |

PoC trace (deterministic test):

| Actor/account | Before | After | Delta |
|---|---|---|---|
| Seller liquid RZR | 5,000 RZR (test-funded) | 5,287 RZR | +287 RZR liquid, plus retains `~990 RZR` split position → **+1,277 RZR economic** |
| Buyer RZR | 5,000 RZR | 3,700 RZR | **−1,300 RZR paid**; receives position with `amount ~10 RZR` → **~−1,290 RZR economic** |
| Burner fee | — | +13 RZR | 1% resell fee on 1,300 RZR |
| Bought position `declaredValue` | 1,300 RZR | 1,300 RZR | Buyer paid full declared value |
| Bought position `amount` | — | `~10 RZR` (10e18 ± 2 wei) | **~1% of amount implied by price** |

The 1,000-run fuzz test (`testFuzz_frontRunProfit`) bounds `splitRatio` in `[0.5e18, 0.999e18]` and
asserts on every run that `buyerPaid == restored declaredValue`, `received * 2 < paid`, and the seller's
cash plus retained split position exceeds the seller's starting balance by more than 500 RZR.

## Economics

At 1,300 RZR declared value, the attacker (seller) starts with 1,000 RZR, ends with 1,287 RZR cash from
the buyer plus a ~990 RZR position, and has paid a 13 RZR (1%) resell fee to the burner. Net gain to the
seller is **~1,277 RZR (~$549.5 at $0.4303/RZR)**, funded entirely by the buyer's overpayment. The
buyer loses **~1,290 RZR (~$555.1)** in the same transaction. The only execution gate is winning the
ordering race against the buyer's `buyPosition` transaction; no privileged role, flash loan, oracle
manipulation, or external liquidity is required. Any position with a buyer-submitted `buyPosition` can
be targeted, and the attack can be repeated across positions/victims. (Amounts above are position-level
face value; exit from the retained position remains subject to the protocol's normal cooldown/streaming
tax rules, which only delay realization of the already-retained 990 RZR stake and do not reduce the
victim's loss.)

## Related deployment note (Sonic legacy variant)

The live Sonic `AppStaking` proxy `0xd060499DDC9cb7deB07f080BAeB1aDD36AA2C650` points to legacy
implementation `0x7b2947621a72AF5d4d0F60bD75d98552fA40D064` (verified source
`work/rezerve-money/raw/verified/146/AppStaking_impl_sonic/contracts/core/AppStaking.sol`). It has the
same `buyPosition` price-from-`declaredValue` pattern and a related `increaseAmount` surface (it lacks
the owner check present on the Ethereum implementation and takes a declared-value increase; note its
`additionalAmount > 0` requirement means the zero-stake restoration differs, but it still accepts an
amount+declared-value bump with tax upfront). The Ethereum finding above is fully reproduced and is the
primary EXTRACTABLE path; Sonic's variant is recorded as a related deployment for the parent's review.

## Secondary observation (not the primary EX)

Ethereum `Staking4626` (lstRZR) proxy `0xB33f4B9C6f0624EdeAE8881c97381837760D52CB` (impl
`0xD6940E909C79Bb9c0C74Ac3b7091119E891CfAf5`) reports `rate = 1.49224715755424746e18`,
`totalSupply = 124,947.84e18`, and `totalAssets = 186,453.06e18`, but its staking `positionValue` is
`172,240.92e18` (a gap of ~14,212 RZR; its staked position amount is 172,241.92 RZR with initialAmount
1e18). `harvest()` is `onlyExecutor` and appears to enforce `rate >= oldRate`, so a downward
solvency correction via the normal path may be blocked and early redeemers could dilute remaining
holders if they exit before a rebase/haircut. This is flagged for follow-up; it is separate from the
clean, reproduced `AppStaking.buyPosition` front-run finding above.

## Risks / caveats

- The exploit is a **victim-transaction ordering** bug: the seller must front-run or sandwich a buyer's
  `buyPosition` call; if no buyer transaction occurs the attack does not realize profit. On-chain
  marketplace/direct buyer flows that quote `declaredValue` off-chain and then submit
  `buyPosition(tokenId)` with no buyer-side max-price are exposed.
- The PoC uses `vm.prank` to fund seller and buyer from the RZR-rich `RZROFTAdapter`
  (`0xe97493f0999F14D0F38293b55a316Cf22af0b53c`) in the fork test only; no mainnet transactions or
  private keys are used.
- The exact Sonic reproduction/exploitability may differ under its legacy tax/epoch accounting; the
  parent should treat the Ethereum deployment as the verified EX and Sonic as a related surface.
- Deployed code is verified on Etherscan V2 and the fork executes the deployed proxy/implementation
  bytecode directly at block 26,677,439 (no model-only fuzz).

## Reproduction

```bash
cd [local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_6/work/rezerve-money/poc
ETH_RPC_URL=https://eth-mainnet.public.blastapi.io \
  forge test --match-path test/RezerveAppStakingFrontRun.t.sol --fuzz-runs 1000 -vv
```

Expected: `test_frontRunBuyPositionStealsBuyerFunds` PASS and `testFuzz_frontRunProfit` PASS (1000 runs).
