# RATS Finance Aggregator — token-to-token `feeCall` fee bypass

## Target

- Protocol: RATS Finance Aggregator (BSC / Binance Smart Chain, chain id 56)
- Queue: wave 32, agent 13, slug `rats-finance-aggregator`, rank 1574, category `DEX Aggregator`, track `aggregators`
- Core router: `0x5aFF6048F8ab4b8418456664d1c89df785C2A247` (verified `RatsRouter`, solc 0.8.28; runtime 13,444 bytes; keccak `0x0cc7c7b2538cf2c0592dc97541a43c871745268750eb4693b12a0795d4490e6d`)
- Referral proxy: `0x625e3a7dAf4A5f6cc63D2B7bA603265DBfCB64EC` (ERC1967Proxy → `RatsReferral` `0xfba4a6841d88fa5bf41e44730a3fc717d89c6795`, verified solc 0.8.28)
- Liquidity proxy: `0x10a0Fe4b3802Dc0141C45928ee6b7eA10f23521D` (ERC1967Proxy → `RatsLiquidity` `0x279849249837bc41c060d7adc434ab1f99170471`)
- Staking: `0x3e4245d041751B9bd0367D309D0d181EA7BC034b` (verified `RatsStaking`)
- Retired router (still `isRouter=true`, status Shutdown): `0x7efDEFDBB853cC59D77efa605f7AE004C32718F4`
- Season rewards/buyback contract (owner-gated, unrelated to swap path): `0x6C4b84Ff9861A6BD6f4359BEf972276076666666`
- Owner/deployer EOA: `0x53Fc32d7310A080336B857563ec30cA2c8637b81` (nonce 160; deployer of router/referral contracts)
- Pinned fork block: **141871768** (state snapshot used for PoC; note live post-pin anomaly below)

## Bug

`RatsRouter.swap()` accepts a user-supplied `SwapQuote`, `swapCall` and `feeCall`. For token-to-token swaps (`quote.tokenIn != NATIVE && quote.tokenOut != NATIVE`), `_swapTokenToToken` does:

1. Pulls `quote.amountIn` of `quote.tokenIn` from `msg.sender` and computes `received` from the router balance delta.
2. Requires `spent = swapAmountIn + feeAmountIn <= received`, and `_requireFee` only checks the **quote field** `feeAmountIn >= spent * feeBps / 10000`.
3. If `feeAmountIn > 0`, calls `_callWithApproval(feeCall, tokenIn, feeAmountIn)`, which approves `feeCall.spender` for exactly `feeAmountIn`, calls `feeCall.target` with user-supplied `feeCall.data`, and resets the allowance to 0.
4. Sets `result.feeBnb = address(this).balance - bnbBefore` — the BNB actually produced by `feeCall` — and passes that value to `_settleFee`.

The bug is that **nothing verifies that `feeCall` actually converted the fee tokens to BNB**. `feeCall.target` only has to be an allowlisted OKX `DexRouter` (`0x5994814f2C4040b863A0125A45DE152a8c2A4DEc`, `isSwapTarget == true`), and `feeCall.spender` only has to be the allowlisted OKX `TokenApprove` (`0x2c34A2Fb1d0b4f55de51E1d0bDEfaDDce6b7cDD6`, `isSwapSpender == true`). The caller can replace the fee-swap calldata with **any successful call to the allowlisted target that spends no tokens**, e.g. the OKX `DexRouter.owner()` view selector `0x8da5cb5b`. Then:

- `feeCall` succeeds, spends 0 of the approved `feeAmountIn` tokens, and produces 0 BNB (`result.feeBnb = 0`).
- `swapCall` still executes the real OKX swap for `swapAmountIn` using the caller's real quote data.
- The untouched `feeAmountIn` tokens stay in the router and are returned to the caller by `_refundLeftoverTokens`.
- `_settleFee(msg.sender, ... , feeBnb=0, volumeBnb=0)` calls `referral.settleFee{value:0}`; no protocol/referral fee is booked or paid.

Result: any unprivileged swapper can execute a token-to-token swap through the public `RatsRouter.swap` while paying **0% instead of 0.8%**, keeping the exact same output as an honest swap plus the entire `feeAmountIn` refund.

## PoC and reproduction

Harness: `waves/wave_32/work/rats-finance-aggregator/fuzz/test/RatsFeeBypass.t.sol`
(quoted live OKX calldata captured in `work/rats-finance-aggregator/evidence/quote_wbnb_usdt.json`).

Local run (block 141871768, deployed addresses; Foundry 1.10.1, solc 0.8.24):

```
cd $WS/research/campaigns/remaining-defi-categories/waves/wave_32/work/rats-finance-aggregator/fuzz
BSC_RPC=https://bsc.publicnode.com forge test --match-test 'test_fee_bypass|test_control_honest' -vvv
```

Observed (`evidence/poc_local_fee_bypass.log`):

```
[PASS] test_control_honest_fee_call_pays_fee() (gas: 2120504)
  honest_usdt_out: 4635292712065686176229
[PASS] test_fee_bypass() (gas: 2078342)
  attacker_usdt_out: 4635292712065686176229
  attacker_wbnb_refund: 80000000000000000
Suite result: ok. 2 passed
```

- Input: 10 WBNB (`AMOUNT_IN = 10e18`), swap amount `9.92e18`, fee amount `0.08e18`, tokenOut USDT.
- **Honest control** (`feeCall` = live OKX `swapWrap` fee calldata `0x01617fab...`): output `4,635,292,712,065,686,176,229` raw USDT; attacker WBNB balance after = `0`; protocol `totalFeesBnb` increased and `treasuryWallet` received BNB.
- **Bypass** (`feeCall.target=OKX DexRouter`, `feeCall.spender=OKX TokenApprove`, `feeCall.data=0x8da5cb5b` = `owner()`): identical output `4,635,292,712,065,686,176,229` raw USDT; attacker WBNB balance after = `80,000,000,000,000,000` wei (`0.08 WBNB`, full `feeAmountIn` refunded); router `totalFeesBnb` unchanged; treasury received 0; router kept no extra WBNB.
- Both tests run on the deployed `RatsRouter` / `RatsReferral` / OKX `DexRouter` / `TokenApprove` and live WBNB/USDT contracts at BSC block 141871768; no model contracts are used for the swap path.

Additional verification (`evidence/fuzz_referral_local.log`): `testFuzz_referral_split_conserves` 100 fuzz runs PASS (referral split settlements conserve fee); `test_router_admin_only_owner` 1,000 fuzz runs PASS (non-owner calls to `setFee`, `pause`, `rescue` revert).

## Economics

- At the quote used (`10 WBNB → USDT`): 10 WBNB produces `4,635.292712` USDT, so WBNB ≈ `$463.53`; the bypassed fee is `0.08 WBNB ≈ $37.08` per 10-WBNB swap.
- Gas on BSC for the swap is on the order of 0.4–2.1M gas; even at conservative 3 gwei and BNB ≈ $650 that is <$0.40, and at typical BSC gas prices (<0.1 gwei) it is <$0.02. Net gain is positive and scales linearly with token-to-token trade size.
- No capital lockup, no flash loan needed, no role or allowlist needed: the attacker simply uses the public OKX quote calldata returned by `https://rats.finance/api/quote` and substitutes `feeCall.data` with the view selector.
- Protocol/referrer loss: all fees on token-to-token swaps are avoided, including the 0.8% split to treasury, Level-1/Level-2 inviters and Give Back; `volumeBnb` is also recorded as 0 because `result.feeBnb=0`.

## Impact / classification

- Unprivileged external actor, no privilege required: **fee/revenue bypass** on every token-to-token swap.
- Not direct theft from another user's deposit; it suppresses the protocol fee owed to treasury/referrers on the attacker's own trade. Per the campaign rule that positive-net secondary findings must be promoted to EXTRACTABLE, this is submitted as an EXTRACTABLE finding.
- Secondary observations (audited, not independently extractable):
  - `RatsStaking` hold ~97,842 RATS (~$0.00017 at $1.74e-9/RATS); all owner/admin paths reverts for non-owner; reward accounting caps by `totalStaked` and `rewardReserve`; no unprivileged drain found.
  - `RatsLiquidity` holds no tokens; owner-only `rescue`, `pause`, `setFee`; nonReentrant; fixed base allowlist (USDT/USDC/USD1/WBNB/NATIVE).
  - `RatsReferral` proposals/rewards are owner/`isRouter` gated; `claim` pays only `claimableOf[msg.sender]`; `setGiveBack` only increases; no free claim found.
  - `RatsStaking`'s `isRouter` leftovers: retired router `0x7efDEF...` still has `isRouter=true` but `status=2` Shutdown; `swap` reverts `NotLive`, balance 0, `totalPendingRewards=0`, `treasuryBalance=0`; no attacker path found.
  - Live-state observation (post-pin): after the local pinned run (block 141871768, ~22:30 UTC), BSC providers returned empty code/zero balance/nonce 0 for referral proxy `0x625e...` (router still returns it from `referral()`, `swapCount` stayed 2548, no tx to the proxy found in blocks 141871700–141875132 or logs in 141868000–141874200). The exact cause of that account becoming empty was not determined; the pinned-block proof and source-level bug stand and are recorded at block 141871768.

## Fix

Require `feeCall` to actually produce BNB / consume `quote.feeAmountIn`, e.g. assert `result.feeBnb > 0` when `feeAmountIn > 0` and enforce a minimum expected BNB fee from an on-chain balance delta / quote; or derive the fee entirely inside the router (use `_swapToBnb` style fee calculation from actual proceeds) rather than trusting a caller-supplied arbitrary call to convert it. Restrict `feeCall.data`/function selector to the fee-conversion path rather than any call on an allowlisted target.
