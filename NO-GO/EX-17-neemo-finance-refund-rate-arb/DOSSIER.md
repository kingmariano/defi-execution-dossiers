# Neemo Finance — Soneium nsASTR refund-rate vs Uniswap V3 arithmetic extraction

## Identifiers

- Protocol: Neemo Finance (Liquid Restaking; DefiLlama `neemo-finance`, queue rank 265)
- Chain: Soneium (chain ID 1868)
- Pinned block: **32,350,475**
- Primary extraction contracts:
  - `NeemoRefundManagerNsASTR`: `0x87Fc20E38f158F088D0b66D7C626dA3f1AC238c6` (verified source; `refundStatus.isRefundActive = true`, `refundRate = 868625700000000000` ASTR wei per nsASTR wei, `paused() = false`)
  - Uniswap V3 factory `0x3E4ff8662820E3dec3DACDb66ef1FFad5Dc5Ab83`, pool **ASTR/nsASTR fee 500** `0xA220915d382D249FCD60E340cCD26958B17345cA`
  - QuoterV2 `0x715be426a0c8e0a14abc0130f08f06aa41b1f218`
  - ASTR (Soneium bridged ERC-20): `0x2CAE934a1e84F693fbb78CA5ED3B0A6893259441`
  - nsASTR: `0xc67476893C166c537afd9bc6bc87b3f228b44337`
- Verdict: **EXTRACTABLE**, confidence **MEDIUM** (positive net is real but small — dust-scale; price/gas sensitive)

## Bug / mispricing

`NeemoRefundManagerNsASTR.requestRefund(amount)` is permissionless (`whenNotPaused` only), validates user balance/allowance, and pays a **fixed** `refundRate` of `0.8686257 ASTR` per `1 nsASTR` from its ASTR reserve:

```solidity
uint256 refundAmount = (_amount * refundStatus.refundRate) / 1e18;
...
nsASTR.safeTransferFrom(msg.sender, address(this), _amount);
astr.safeTransfer(msg.sender, refundAmount);
```

The manager has no per-user cap, no cooldown, no TWAP/oracle, and no pause on the refund path (`paused() = false`). Meanwhile the Soneium Uniswap V3 ASTR/nsASTR 0.05% pool prices nsASTR below that fixed redemption rate (spot ≈ `0.8585 ASTR/nsASTR` at the pinned block). Anyone can buy nsASTR with ASTR in the pool and immediately redeem it at the above-market protocol rate.

The mirrored `NeemoRefundManagerNrETH` (`0xcd032d5aAE626D97f6e6556e3f8F07B289FAC7Bd`, rate `0.69465585203 ETH/nrETH`) has no positive WETH→nrETH route at this block; the ASTR pool is the only profitable route found.

## Path

1. Start with `2000 ASTR` held by an unprivileged EOA/contract on Soneium.
2. Call Uniswap V3 pool `0xA220...45cA` `swap(recipient, zeroForOne=true, amountSpecified=2000e18, sqrtPriceLimitX96=4295128740, data)`; callback pays `2000 ASTR` into the pool.
3. Receive **`2315.067095647058677023 nsASTR`**.
4. Approve `NeemoRefundManagerNsASTR` and call `requestRefund(2315067095647058677023)`.
5. Receive **`2010.926776503393296270 ASTR`**; manager pulls the nsASTR and pays from its own ASTR reserve.

Net per atomic round: **`+10.926776503393296270 ASTR`** gross.

## Before / after state (one 2000-ASTR round)

| State | Before | After | Delta |
|---|---:|---:|---:|
| Attacker ASTR | 2,000.000000000000000000 | 2,010.926776503393296270 | **+10.926776503393296270 ASTR** |
| Attacker nsASTR | 0 | 0 | 0 |
| Refund manager ASTR | 64,500.710874046953132517 | 62,489.784097543559836247 | −2,010.926776503393296270 ASTR |
| Refund manager nsASTR | 179,526,195.780430285503720612 | 179,528,510.847525932562397635 | +2,315.067095647058677023 nsASTR |
| `refundStatus.totalDeposited` | 179,526,095.780430285503720612 | 179,528,410.847525932562397635 | +2,315.067095647058677023 |
| `refundStatus.totalClaimed` | 155,940,980.615543303046867483 | 155,942,991.542319806440163753 | +2,010.926776503393296270 ASTR |
| Uniswap pool ASTR / nsASTR | 57,232.496777524457463002 / 173,309.190656333945924395 | price moves toward fixed rate | — |

The manager holds only **64,500.710874046953132517 ASTR** of refund liquidity. The pool gap and optimal size are small (see table), so one round captures ~10.93 ASTR and moves the pool price to/through the redemption rate; the one-shot extraction is bounded by pool depth, not by the 64.5k ASTR manager reserve.

## Economics (pinned block / 2026-12-21)

Exact QuoterV2 quotes at block 32,350,475 (fee 500):

| ASTR in | nsASTR out | Refund ASTR at 0.8686257 | Gross ASTR |
|---:|---:|---:|---:|
| 500 | 581.2866 | 504.9205 | +4.9205 |
| 1,000 | 1,160.8884 | 1,008.3775 | +8.3775 |
| 2,000 | 2,315.0671 | 2,010.9268 | **+10.9268** |
| 2,500 | 2,889.6622 | 2,510.0349 | +10.0349 |
| 4,000 | 4,603.6266 | 3,998.8284 | −1.1716 |

- Optimal size around **2,000 ASTR**; max gross ≈ **10.93 ASTR**.
- Reference prices: ASTR ≈ **$0.003406** (DefiLlama, 2026-12-21 timestamp 1797840768); ETH ≈ **$1,514.65**. Gross ≈ **$0.0372**.
- Soneium gas price at/around the block: **13,000,000 wei** (0.013 gwei), base fee ≈ 12,000,000 wei. A two-call atomic route plus approvals uses roughly 0.4–0.6M gas → L2 execution gas ≈ 0.000005–0.000008 ETH ≈ **$0.008–$0.012**; OP-Stack L1 data fee adds a few mills at current calldata size. Even at 1M gas, cost ≈ 0.000013 ETH ≈ $0.0197.
- **Net after gas: ≈ +$0.018 to +$0.030 per round** (gross $0.0372). It is positive under realistic gas and only dust in absolute terms.
- Capital required: 2,000 ASTR ≈ **$6.81**. A holder already on Soneium needs no bridge. A fresh attacker bridging/buying ASTR pays acquisition cost separately; it does not change the protocol-side pool extraction but can dominate the $0.03 edge for a one-off small transfer.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_6/work/neemo-finance/fuzz/test/NeemoArbProof.t.sol` (`test_RefundRateSpreadArb`) at Soneium fork block 32,350,475.
- Also `test/NeemoSoneiumFork.t.sol` (`NeemoSoneiumForkTest`, fuzz 1000 runs, and `NeemoSoneiumInvariantTest`) establishes pinned balances, refund accounting, paused roots, and known-positive controls.
- Run: see `waves/wave_6/work/neemo-finance/evidence/run_status.log` and `soneium.log` for the executed result (forge test with local anvil fork).
- Quote reproduction command:
  `cast call 0x715be426a0c8e0a14abc0130f08f06aa41b1f218 'quoteExactInputSingle((address,address,uint256,uint24,uint160))(uint256,uint160,uint32,uint256)' '(0x2CAE934a1e84F693fbb78CA5ED3B0A6893259441,0xc67476893C166c537afd9bc6bc87b3f228b44337,2000000000000000000000,500,0)' --rpc-url https://rpc.soneium.org`

## Risks / limits

- **Tiny absolute profit**: ~10.9 ASTR (~$0.037 gross; ~$0.02–$0.03 net). Sensitive to gas spikes, ETH/ASTR price, and pool fee/price impact.
- **One-shot price impact**: pool is shallow in active range; ≥4,000 ASTR turns the trade negative. The 64.5k ASTR manager balance cannot be drained through this pool gap; max one-shot ~10.93 ASTR.
- **Capital acquisition**: an attacker without Soneium ASTR must bridge/buy ~$6.8 of ASTR, whose cost can exceed the edge.
- **No admin/privileged path used**: both calls are permissionless; manager `paused()` is false and refund active at the pinned block.
- **Latent but blocked Neemo issue**: `CampaignRouter.claimRewards` on Astar computes cumulative phase rewards against a depositor who only deposited in phase 1 (phase-3 entitlement 0, computed 54.45 ASTR), but it reverts `ActionPaused(0xc6052bd8)` because the Astar manager is paused. Do not count it as live extraction without a governance unpause (model-change test only).
