# Dark Matter — Zap `alienOut` unprivileged arbitrary router/pair drain

**Target:** Dark Matter (`dark-matter`), Fantom (chain 250), Farm/farm-leverage
**Verdict:** EXTRACTABLE — confidence HIGH
**Pinned block:** `124494612` (timestamp `1798036303`)
**Vulnerable contract:** Zap router `0x0027Ade05fB997453b8CaFcaEA207F2380ce78d3` (owner = MasterChef feeAddress `0x1173581bacc46453a2e83550c03fa8b996644b1c`; created by DMD deployer `0x365e82ad...`; absent from DefiLlama TVL)
**Impact:** Any unprivileged caller can drain the Zap contract's entire native balance, DMD balance, WETH balance and any ERC20 it holds/approves.

## Bug
`Zap.alienOut(address _from, uint256 amount, address routerAddr, address _recipient)` (verified source, solc 0.8.9) trusts caller-supplied `_from` LP, `routerAddr`, `_recipient` with no access control:
1. `IERC20(_from).safeTransferFrom(msg.sender, address(this), amount)` — `amount = 0`, fake pair returns true.
2. `_approveTokenIfNeeded(_from, routerAddr)`, then reads `token0`/`token1` from attacker `_from`, and calls `_approveTokenIfNeeded(token0/token1, routerAddr)` which grants `type(uint256).max` allowance to attacker router.
3. Calls attacker router `removeLiquidityETH` / `removeLiquidity` and `_swapTokenForNative`; fake router can return arbitrary `amtETH`, then `TransferHelper.safeTransferETH(_recipient, amtETH)` sends native ETH from Zap to attacker.
4. With the max allowance granted in step 2, attacker router calls `token.transferFrom(Zap, attacker, balanceOf(Zap))` for DMD and WETH.

## Path (single tx, block 124494612)
- `zap.alienOut(fakeLP(DMD, WFTM), 0, maliciousRouter, attacker)` → grants max DMD allowance, fake `removeLiquidityETH` returns `amtETH = zap.balance`, `TransferHelper.safeTransferETH(attacker, amtETH)` drains native; `maliciousRouter.pull(DMD)` drains DMD.
- `zap.alienOut(fakeLP(WETH, WFTM), 0, maliciousRouter, attacker)` → grants max WETH allowance; `maliciousRouter.pull(WETH)` drains WETH.
- Attacker is any EOA/contract; no role, stake, signature, or state prerequisite.

## Before / After (pinned block 124494612)
| Asset | Zap before | Zap after | Attacker gain |
|---|---:|---:|---:|
| Native FTM wei | 1,997,357,594,596,050,927 | 0 | 1,997,357,594,596,050,927 |
| DMD wei | 2,107,452,540,187,603,953,749 | 0 | 2,107,452,540,187,603,953,749 |
| WETH wei | 32,869,737,984,977 | 0 | 32,869,737,984,977 |

## Economics
At DefiLlama/CoinGecko pinned prices (FTM $0.019718639, ETH $1493.34, DMD $0.00001593):
- 1.997357594596050927 FTM ≈ $0.03938
- 2,107.452540187603953749 DMD ≈ $0.03357
- 0.000032869737984977 WETH ≈ $0.04908
- **Total ≈ $0.122** (gas ~1.24M gas at Fantom gas price ~1.025 Gwei ≈ negligible $0.000003). Value is small relative to TVL ($396.63), but Zap is protocol-family value custody and fully drainable by anyone; also drains any future ERC20 sent to or approved to Zap.

## PoC
- `work/dark-matter/fuzz/test/ZapExploit.t.sol` (`test_exploit_alienOut_drains_zap_eth`), Forge fork at block `124494612`.
- Log: `work/dark-matter/evidence/zap_poc.log` — PASS, drains native wei `1997357594596050927`, DMD `2107452540187603953749`, WETH `32869737984977`.
- Reproduction:
  ```
  cd work/dark-matter/fuzz
  FANTOM_RPC=$(cat /tmp/fantom_rpc_url) forge test --match-test test_exploit_alienOut_drains_zap_eth -vv
  ```

## Related finding (not extraction)
Three DMD Lottery contracts (`0x6862f4...`, `0xf1c218...`, `0x07c76f...`) expose `fulfillRandomness(bytes32,uint256)` without caller/request authentication: any caller can set `randomNumber = 1000 + random % 1000` (tested `eth_call` success from `0xBEEF`). Drawing (`drawing(bool)`) is owner/alien-gated (alien=0), prize exits (`withdraw`, `WithdrawERC20`, `clearNativeCoin`) are owner-only, and `claimWinnerReward` reverts for attacker. Rounds are past endTime. This is a fairness/randomness authorization bug, not an unprivileged extraction path.

## Risks / caveats
- The Zap contract is verified-source (`Zap.sol`) and part of the DMD deployer lineage; DefiLlama TVL does not count it. Audit treats lineage value-holding contracts as in-scope protocol family per campaign rules.
- Value is low in USD at pin; exploit severity is unprivileged complete drain of Zap custody.
- Invariant harness for MasterChef was not executed due `/tmp/phase6-heavy-{1,2}.lock` busy; core MasterChef fuzz (8 fuzz tests × 1,000 runs) and known-positive control passed.

## Files
- `work/dark-matter/fuzz/test/ZapExploit.t.sol`
- `work/dark-matter/fuzz/test/DarkMatter.t.sol`
- `work/dark-matter/evidence/zap_poc.log`, `pinned_state.json`, `pools_pinned.json`, `lineage_codehash.json`, `zap_token_balances.json`
- `addresses/dark-matter.json`, `waves/wave_20/results/dark-matter.json`
