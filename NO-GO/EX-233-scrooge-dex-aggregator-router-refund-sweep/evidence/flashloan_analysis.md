# EX-233 flashloanability workbook (fresh state 2026-12-30)

Required upfront principal for the sweep = **0 wei / 0 tokens**:
- `ScroogeRouter.swap` with `tokenIn != ETH`: `_pull(tokenIn, msg.sender, amountIn)` pulls amountIn from msg.sender. Exploit sets `amountIn = 0`, so transferFrom(msg.sender, router, 0) requires no balance/allowance; `_approve(tokenIn, target, 0)`; target allowlisted V2 router call `factory()` (0xc45a0155) is a successful no-op view call; `received = 0`; `left = IERC20(tokenIn).balanceOf(address(this))` returns the router's full pre-existing balance and `_push`s it to msg.sender. Requires `msg.value = 0`.
- Fresh `eth_call` at block 149466882 from 0x…bEEF succeeds for **53/53** tokens; fresh fork test sweeps token 0xA1e87… (11e18), 0x0EF3… (36e18), and Multi 2-token path from zero-balance attacker and asserts exact router balance delta and router balance 0. Router native balance = 0, so latent ETH branch has no current value.
- No role/allowlist bypass: target is on allowlist; no victim approval; payer-bound transferFrom.

Hypothesis results:
1. **Atomic flashloan of required asset:** Not needed: required borrow = 0 tokens, 0 ETH. Any flashloan of X adds positive fee f and same-tx repayment X+f, while exploit already works with zero input; no lender address invented; fee = 0 in actual path. Exact math: principal $0, fee $0, net = exit - gas.
2. **Acquisition-only flashloan:** Not applicable/not needed: attacker acquires no token/position; tokens are already in router custody.
3. **LP/receipt/PT token flashloan:** Not applicable: no LP/receipt/PT token involved; no staking/lock.
4. **Flashloan + collateralized loop:** Not applicable: no yield/loop; router balance is a fixed one-time pot; 53 balances unchanged from dossier pin; after sweep router balances 0. Looping cannot mint balance.
5. **Cross-chain / non-atomic substitute:** No cross-chain or multi-block dependency; each sweep is an atomic single tx on Robinhood Chain. Only funding native ETH gas from Ethereum and repatriating proceeds are cross-chain; those fixed costs exceed the $0.18 gross.

Final determination: **unnecessary — capital is exactly $0; fee $0** (live eth_calls + fresh fork proof). Operating gas for optimal 16-token/2-batch local sweep is 2 × 1,309,052 gas × 20,132,000 wei = 0.0000527 ETH ≈ $0.0814; total all-53 gas ≈ $0.2850.
