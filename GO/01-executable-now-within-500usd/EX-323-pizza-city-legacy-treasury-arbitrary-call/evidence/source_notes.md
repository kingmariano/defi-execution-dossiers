# EX-323 source notes

- Legacy treasury source: `PizzaTreasury_0x34326e.sol` (verified source, matches runtime codehash
  `0x0e985f71…a82b3` at pin 77023950). Key path:
  - `processTreasuryEthEra2With0x(bytes swapCalldata, uint256 minTokenOut)` is `external nonReentrant`, no owner/role check.
  - checks `isEraOne()`: in this legacy source `isEraOne() { return getCurrentEra() == 1; }`; `getCurrentEra()` delegates to `auction.getCurrentEra()` = 2 at pin.
  - `wethBal = WETH.balanceOf(this)`; requires `>= minProcessWeth` (1e15).
  - `WETH.withdraw(wethBal)`; records `tokenBefore = pizzaToken.balanceOf(this)`.
  - `(bool success,) = zeroExRouter.call{value: wethBal}(swapCalldata);` — zeroExRouter is `0x0000000000001fF3684f28c67538d4D072C22734` (0x AllowanceHolder).
  - `tokenReceived = tokenAfter - tokenBefore`; `require(tokenReceived >= minTokenOut)`; with `minTokenOut=0` and no token returned, passes; `toBurn=0`, `toStakers=0`; returns.
- AllowanceHolder source (verified, `AllowanceHolder_sources.json`, runtime codehash `0x99f5e8ed…f799` at pin):
  - `exec(operator, token, amount, target, data)` → `_exec`:
    - `_rejectIfERC20(target, data)` computes test token `0xdead` (when data empty), then `maybeERC20.checkCall(abi.encodeCall(IERC20.balanceOf, 0xdead), 0x20)`.
    - `CheckCall.checkCall` staticcalls target.balanceOf(0xdead). A contract whose fallback reverts on zero-value call returns `success=false` with no returndata and **without** out-of-gas; `checkCall` returns false → no `ConfusedDeputy` revert.
    - An EOA target returns success=true + 0 returndata; `checkCall` then sees `extcodesize(target)==0` and reverts (fork test `test_negative_eoa_target_reverts` confirms revert; the Sink contract is required).
    - An ERC20-shaped target (e.g., WETH) returns 32 bytes for balanceOf → `ConfusedDeputy` revert (fork test `test_negative_erc20_target_rejected`).
    - `_exec` performs `call(gas(), target, callvalue(), result, data.length+0x14, ...)`: forwards the full ETH `callvalue()` (the treasury's `wethBal`) to target, appending 20 bytes of sender.
  - No allowance required: the ETH path uses `callvalue`, not ERC20 `transferFrom`. Treasury allowances to AllowanceHolder and polManager for uuu/WETH are 0 at pin.
- Legacy source does **not** have `buybackEnabled` (that is a current-generation getter); the legacy Era check is purely `getCurrentEra()==1`.
- All four treasury codehashes verified against live `eth_getCode`; legacy treasury `0x3432` runtime size 12,593 B; current/other legacy 14,699 B.
- Fork test (`broadcast/test/PizzaDrainFork.t.sol`, log `pizza_fork_test.log`) at pin 77023950: 5/5 PASS — pin state, single-tx drain via compiled `PizzaDrainer` constructor (gas 334,858 test body), EOA target revert, ERC20 target revert, siblings below threshold revert.
