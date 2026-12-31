# Pizza City — legacy PizzaTreasury permissionless arbitrary-call via 0x AllowanceHolder drains WETH

## Protocol / chain
- **Protocol:** Pizza City (DefiLlama Gamified Mining / `nft-gaming` track; Base-native Dutch-auction + PIZZA token ecosystem)
- **Chain:** Base mainnet (chain id 8453)
- **Pinned block:** `76315288` (`2026-12-28 10:23:53 UTC`)
- **Primary contract:** legacy generation-1 `PizzaTreasury` at `0x34326eB00bf41db7e98B47AdC0030632F7b9b13C`
  - deployed by EOA `0x1F538bD9a997388251D505557D08A6868b538180` at nonce 2 (CREATE address verified)
  - owner: `0x1F538bD9a997388251D505557D08A6868b538180` (EOA)
  - `pizzaToken()` = legacy gen1 `0x1eAc1390dB214E3603D9FDf769E7452746E82B07` ("uuu", ClankerToken clone; not the current PIZZA token)
  - `weth()` = `0x4200000000000000000000000000000000000006`
  - `zeroExRouter()` = `0x0000000000001fF3684f28c67538d4D072C22734` (0x **AllowanceHolder**)
  - `auction()` = legacy `BossBakerAuction` `0x4E2773F0a14E5e0d1d2B9208e1D09e3f9B10B257`; `getCurrentEra()` = **2**
  - `minProcessWeth()` = `1_000_000_000_000_000` wei (0.001 ETH)

## Bug
`PizzaTreasury.processTreasuryEthEra2With0x(bytes swapCalldata, uint256 minTokenOut)` is
permissionless (no `onlyOwner`) and, in Era 2, unwraps **all** WETH held by the treasury to ETH and
executes:

```solidity
IERC20(pizzaToken); // tokenBefore = balanceOf(this)
(bool success,) = zeroExRouter.call{value: wethBal}(swapCalldata);
// tokenAfter = balanceOf(this); tokenReceived = tokenAfter - tokenBefore
if (tokenReceived < minTokenOut) revert InsufficientTokenOutput();
```

The configured `zeroExRouter` is 0x's **AllowanceHolder** contract
(`0x0000000000001fF3684f28c67538d4D072C22734`). `AllowanceHolder.exec(operator, token, amount,
target, data)` treats `target` as an arbitrary callee and forwards its entire `callvalue()` to that
target (`call(gas(), target, callvalue(), ...)`). The only guard in AllowanceHolder is
`_rejectIfERC20(target, data)`, which rejects a target whose `balanceOf(address)` returns 32 bytes;
it does **not** restrict the target to 0x Settler or any allowlist.

An attacker therefore supplies `swapCalldata = AllowanceHolder.exec(..., target = attacker
fallback contract, data = "")` and `minTokenOut = 0`:

1. `processTreasuryEthEra2With0x` unwraps all WETH to ETH and records `tokenBefore`.
2. `AllowanceHolder.exec` calls the attacker fallback contract with `value = wethBal`. The
   preceding staticcall of `balanceOf(0xdead)` on that contract reverts/returns empty, so
   `CheckCall` returns false and `_rejectIfERC20` passes.
3. The fallback contract forwards the ETH to the attacker.
4. `tokenReceived = tokenAfter - tokenBefore = 0`, and `0 < minTokenOut(0)` is false, so the
   check passes.
5. `toBurn = 0`, `toStakers = 0`; the function succeeds and returns.

No token allowance is needed for the ETH path (and the treasury has zero allowance to
AllowanceHolder for both PIZZA/uuu and WETH anyway). No role, signature, capital, or flash loan is
required; only gas.

## Path / reproduction
- **PoC source:** `research/campaigns/remaining-defi-categories/waves/wave_43/work/pizza-city/poc/test/OldTreasuryExploit.t.sol`
- **CI run:** `52277493536` (github-actions, fork of Base block `76315288`)
  - artifact: `research/campaigns/remaining-defi-categories/waves/wave_43/work/pizza-city/ci-artifacts/run-52277493536/audit-ci-w43-pizza-city-poc2/ci-run-poc2.log`
- **Command:** `cd poc && forge test --fork-url "$BASE_RPC" --fork-block-number 76315288 --match-test "test_poc|test_negative" -vv` (in CI; `$BASE_RPC` is the CI secret Base archive RPC)
- **Result:** `[PASS] test_poc_processTreasuryEthEra2With0x_arbitrary_target_drains_weth()` and
  `[PASS] test_negative_control_erc20_target_rejected()` (2/2 passed; PoC gas 332,195).
- **Negative control:** using WETH as `target` is rejected by `AllowanceHolder._rejectIfERC20`
  (`ConfusedDeputy`), proving the guard only rejects ERC20-shaped targets, not arbitrary
  fallback contracts.

## Before / after state (pinned block 76315288)
| Item | Before | After |
|---|---:|---:|
| legacy treasury `0x3432...` WETH balance | `5,056,722,283,131,410` wei (0.0050567228313141 WETH) | `0` |
| legacy treasury `0x3432...` native ETH balance | `0` | `0` |
| attacker EOA native ETH delta | `0` | `+5,056,722,283,131,410` wei |
| legacy treasury `pizzaBalance()` (uuu dust) | `1,543,740` wei | unchanged `1,543,740` wei |

## Economics
- Gross extraction: **0.0050567228313141 ETH** (all WETH in the legacy treasury).
- Gas: 332,195 gas on Base; at the pinned block base fee ~5,000,000 wei (0.005 gwei) gas cost is
  ~`1.66e9` wei = ~0.0000000017 ETH (even at 0.1 gwei, ~0.000033 ETH). No flash fee, slippage,
  bridge, or capital lockup is required.
- Net profit: **≈0.005055 ETH** (~$15 at $3,000/ETH; positive at any non-pathological Base gas
  price). The attack drains principal, not a reward pool.

## Related same-root-cause observations
- Current `PizzaTreasury` `0xc6b4694b906EA134595D3400364d7Acc319684ec` has the same
  `processTreasuryEthWith0x` arbitrary-target pattern (`zeroExRouter` = AllowanceHolder,
  `maxSwapBps = 5000`, same code source), but at pin it holds only `706,977,053,102,182` wei WETH
  (< `minProcessWeth = 1e15`). Topping it up to 0.001 ETH and draining 50% would net only
  ~0.000207 ETH; all its PIZZA/WETH allowances to AllowanceHolder/PolManager/Staking/Permit2 were
  verified `0`, so its 169.7M PIZZA balance is not movable through this path.
- Another legacy treasury `0x1b3A9445F1a1325Cfde1F3971faEeB0ecAB00eE7` has the same source as
  current but only `150,820,572,885,816` wei WETH (below min) and 2.284M legacy `www` dust token;
  no profitable extraction from its WETH.

## Why this is in scope
- Legacy deployments are part of the lineage sweep from the deployer/factory family (deployer
  `0x1F538b...` nonce 2; legacy gen1 Pizza City contracts). The contract still holds real WETH
  and exposes a permissionless value-moving entrypoint; no admin/owner or governance action is
  used.
- **Falsifier (what would overturn this finding):** observing `zeroExRouter != AllowanceHolder` or
  `getCurrentEra() != 2` or `wethBalance < minProcessWeth` at the pinned block, or `AllowanceHolder`
  rejecting a non-ERC20 target, would make the drain revert; all were verified live at block
  76315288 and the fork test reproduced the full balance transfer.

## Risks / notes
- This is a real on-chain extraction from a deprecated contract; the current UI/front end does not
  list the legacy treasury, which is why it was missed until lineage expansion.
- No mainnet transaction was broadcast; only a read-only fork PoC was executed.
