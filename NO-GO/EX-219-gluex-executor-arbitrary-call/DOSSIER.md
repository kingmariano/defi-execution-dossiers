# GlueX — permissionless `GluexExecutor.executeRoute` arbitrary-call drains residual user tokens

**Slug:** `gluex` · **Queue rank:** 1485 · **Category:** DEX Aggregator · **Track:** `aggregators`
**Wave:** 30 · **Agent:** 19 · **Verdict:** EXTRACTABLE · **Confidence:** HIGH

## Protocol / deployment

GlueX (GlueX Protocol; dead docs `docs.gluex.xyz` mirror `gluex.mintlify.app`, `router.gluex.xyz`/`dapp.gluex.xyz` dead) deployed a DEX-aggregator router/executor family on 14 readable EVM chains through its `UniversalDeployer` (`0x6ce2d3ad9981915ba3a57f3d087fdc3f5bd65d05`, Create3) owned by deployer EOA `0x18bfa96b867cfab2a8720a3599367e2a8e23c0ac`:

- Router v1 (`router-v0.5`) `0x6ec7612828b776cc746fe0ee5381cc93878844f7`, Router v1.1 `0xe95f6eaeae1e4d650576af600b33d9f7e5f9f7fd` (and older v0..v0.9/v1_1.* families).
- Executors: `GluexExecutor` versions v0..v1.1.4. **Base primary execution target:** `GluexExecutor v0.5` `0x6A5eFa07ba90c4E218185ad54E099C070B11e386` (verified source; `executeRoute((address,uint256,bytes)[],address)`).
- Ethereum additional balances: executor v0.1 `0x3d3916c5...`, executor v0.5 `0x6a5efa...`, executor v0.3 `0x656507...`, executor v1.1.4 `0x2102ab...`.

## Bug

`GluexExecutor.executeRoute(Interaction[] calldata interactions, IERC20 outputToken)` is a public, unauthenticated arbitrary-call loop:

```solidity
function executeRoute(Interaction[] calldata interactions, IERC20 outputToken) external payable {
    for (uint256 i; i < len; ) {
        (bool success, bytes memory response) = interactions[i].target.call{value: interactions[i].value}(interactions[i].callData);
        if (!success) revert FailedExecutionCall(...);
    }
    // measures balance delta of outputToken and transfers it to _gluexRouter
}
```

There is no caller restriction, no `msg.sender`/router check, no interaction whitelist, and no requirement that `interactions` be router-built. Anyone may call `executeRoute` directly with an interaction `target=token, callData=transfer(attacker, balanceOf(executor))` and `outputToken` set to a token whose executor balance is zero (so the post-loop delta is 0 and no extra transfer/revert occurs). The executor's pre-existing token balances (residual user output/input dust left by routes, explicitly known in the source audit M-05 "Tokens will get stuck in the Executor in certain instances of swaps") are therefore immediately transferable to any caller.

Additionally, the later executors v0.7/v0.9/v1.1/v1.1.3 (source-verified) and v1.1.4 compute the whole balance instead of `balanceAfter - balanceBefore` in `executeRoute` and send the entire balance to their immutable router; the matching router v1.1 measures only its own balance delta around that call, so calling `router.swap(executor=executor, outputToken=tokenHeldByExecutor, ...)` also sweeps any residual balance. Either path is unprivileged; the direct `executeRoute` path works on v0.5 with no signature or approval.

## Path (Base primary PoC)

1. Attacker calls `GluexExecutor v0.5` at `0x6A5eFa07ba90c4E218185ad54E099C070B11e386` with `interactions` containing `IERC20.transfer(attacker, token.balanceOf(executor))` for each residual token.
2. `outputToken = WETH` has zero balance in the executor, so `outputBalanceAfter - outputBalanceBefore == 0`, no post-loop transfer; function returns successfully.
3. Attacker receives all executor token balances.

## State delta (Base pin block 74527028; exact Base units from forge log)

Executor v0.5 residual balances drained:

| Token | Raw balance | Human / USD (DefiLlama current) |
|---|---:|---:|
| USDT `0xfde4...9bb2` | 38,985 (6 dec) | 0.038985 USDT ≈ $0.03897 |
| sUSDS `0x5875...467a` | 29,810,389,753,188,452 (18) | 0.0298104 ≈ $0.03342 |
| cbBTC `0xcbB7...33Bf` | 49 (8) | 0.00000049 BTC ≈ $0.02331 |
| USDC `0x8335...2913` | 21,761 (6) | 0.021761 ≈ $0.02176 |
| crvUSD `0x417A...f93` | 18,328,008,748,304,912 (18) | 0.018328 ≈ $0.01826 |
| SPX `0x50dA...bb2C` | 4,792,429 (8) | 0.0479243 ≈ $0.01209 |
| YOBTC `0xbCbc...BcbC` | 25 (8) | 0.00000025 ≈ $0.01209 |
| LBTC `0xecAc...1c1` | 24 (8) | 0.00000024 ≈ $0.01143 |
| USDbC `0xd9aA...b6CA` | 10,883 (6) | 0.010883 ≈ $0.01088 |
| SQD `0xd455...3E78` | 829,426,061,306,367,720 (18) | 0.829426 ≈ $0.00843 |
| VIRTUAL `0x0b3e...7E1b` | 23,451,056,755,807,720 (18) | 0.023451 ≈ $0.00733 |
| DAI `0x50c5...0Cb` | 5,234,764,221,575,783 (18) | 0.005235 ≈ $0.00524 |

**Gross ~$0.2032**; complete Base executor-v0.5 set is 203 tokens (~$0.248 total). Other chains hold further executor-v0.5 residues: Ethereum exec-v0.5 ~$0.227 + exec-v0.1 ~$0.16 + exec-v0.3 ~$0.002; Arbitrum ~$0.103; Polygon ~$0.052; Optimism ~$0.053; Unichain ~$0.006; Base ~$0.248 (mapped via Blockscout token-balances); aggregate gross >$0.8 across readable chains (dust tokens only, not routers' protocol fees).

## Economics (net after gas)

PoC invoked 12 transfers in one `executeRoute`, gas used **530,168** gas. Base gas price at block 74527028 = 6,040,462 wei. Gas cost = 530,168 × 6,040,462 = 3.202e12 wei = 0.000003202 ETH ≈ **$0.0049** (ETH ~$1545). Net = $0.2032 − $0.0049 ≈ **+$0.198**. On Base L2 gas cost is negligible; no flashloan/slippage/bridging/capital lockup needed. Positive net after gas.

## Gate

None: permissionless direct call on deployed code; capital = zero (gas only); no role/admin/governance/allowlist required. Protocol dead does not remove deployed state or approvals/balances.

## PoC

- `waves/wave_30/work/gluex/fuzz/test/GluexDrain.t.sol`
- Tests:
  - `test_drain_deployed_executor_v05()` — PASS via Base fork block 74527028; logs balances and attacker receipts.
  - `testFuzz_anyCallerDrainsMockToken(address,uint256)` — 1,000 runs against deployed executor at fork (local mock token) all PASS.
  - `test_knownPositiveControl_drains_vulnerable_executor()` — PASS.

## Repro

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_30/work/gluex/fuzz
forge test --fork-url https://base-rpc.publicnode.com --fork-block-number 74527028 --fuzz-runs 1000 -vv
```

## Risks / notes

- Residual balances are per-version/per-chain; some executor versions hold only spam airdrops (zero price/liquidity) and are not economically extractable. Token pricing used DefiLlama current; actual fill of small amounts into Base pools may incur small slippage; top stable/BTC tokens are liquid.
- Router balances (router-v0.5 Ethereum ~$22 in fee tokens, router-v0.1 ~$8) are **not** unprivileged-drainable: `collectFees` is `onlyTreasury` (Safe `0x84dbae...` / EIP-7702 delegated EOA `0x3Cff...` with `onlyEntryPointOrSelf`); router math bounds payouts to measured output delta. Settlement-v1 holds ~$134 dust across 163 tokens but all value functions are whitelist-only (`0xd9d4528c` custom error verified on attacker eth_call).
- No exact EX number assigned (parent assigns from EX-01).
