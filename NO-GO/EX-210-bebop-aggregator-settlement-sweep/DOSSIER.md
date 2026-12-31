# Bebop Aggregator — unprivileged sweep of settlement-held tokens (BebopSettlement & JamSettlement)

**Protocol:** Bebop Aggregator (`bebop-aggregator`, queue rank 1431, wave 29 agent 17, DEX Aggregator / `aggregators`)
**Verdict:** **EXTRACTABLE — HIGH**
**Primary chain / pinned block:** Base mainnet block **74495000** (state checks also across Ethereum, Polygon, Arbitrum, Optimism, BSC, Avalanche, Scroll, Taiko, Ink, Hyperliquid, Robinhood)
**PoC:** `waves/wave_29/work/bebop-aggregator/fuzz/test/BebopSettlementSweep.t.sol`, `waves/wave_29/work/bebop-aggregator/fuzz/test/JamSweep.t.sol`
**PoC logs:** `waves/wave_29/work/bebop-aggregator/evidence/poc_bebop_settlement_sweep_base_74495000.log`, `poc_jam_sweep_base_74495000.log`

## 1. Affected deployments

| Family | Address (same on all listed chains) | Chains (code verified) | Source / compiler |
|---|---|---|---|
| BebopSettlement (BebopBlend RFQ settlement) | `0xbbbbbBB520d69a9775E85b458C58c648259FAD5F` | Ethereum, Polygon, Arbitrum, Optimism, Base, BSC, Avalanche, Scroll, Taiko, Ink, Hyperliquid, Robinhood | Etherscan verified, solc 0.8.19+commit.7dd6d404, runtime 24,163 bytes, no proxy |
| JamSettlement (JAM aggregation settlement) | `0xbeb0b0623f66bE8cE162EbDfA2ec543A522F4ea6` | Ethereum, Polygon, Arbitrum, Optimism, Base, BSC, Avalanche, Scroll, Taiko, Hyperliquid, Robinhood | Etherscan verified, solc 0.8.27+commit.40a35a09, runtime 24,433 bytes, no proxy |
| BebopRouter (RFQ router) | `0xBeb0009ACa35087ce7cCF11637E24dd1Aad3bf2A` | Ethereum, Polygon, Arbitrum, Optimism, Base, BSC, Hyperliquid, Robinhood | Etherscan verified, solc 0.8.33+commit.64118f21, runtime 18,974 bytes, Ownable |
| JamBalanceManager | `0xC5a350853E4e36b73EB0C24aaA4b8816C9A3579a` | Ethereum, Polygon, Arbitrum, Optimism, Base, BSC, Avalanche, Scroll, Taiko, Hyperliquid, Robinhood | Constructor-created by JamSettlement, solc 0.8.27, runtime 10,731 bytes, onlyOperator |

Deployment lineage: `BebopSettlement` deployed by `0x20be22b36d155b812089782c29f95273c72dca9d` (Ethereum block 19783283); `BebopRouter` deployed by `0x1f0fafa95eb550405e738966a961eb7b4bd6ca63` (block 25323885) with 16 unverified helper/hook/oracle contracts from the same deployer (all zero native/token balances); `JamSettlement` deployed by `0xd6e92b2cc32e34fe47c0cb2be4b0c3d9807a8ec9` (block 21444718). Full evidence in `addresses/bebop-aggregator.json` and `waves/wave_29/work/bebop-aggregator/evidence/bebop_deployments_evidence.json`.

## 2. Bug

### 2A. `BebopSettlement.swapSingleFromContract` spends the settlement contract's own balance for any self-signed maker

`BebopSettlement.swapSingleFromContract(Order.Single calldata order, MakerSignature calldata makerSignature)` is an RFQ taker entrypoint:

```solidity
function swapSingleFromContract(Order.Single calldata order, MakerSignature calldata makerSignature) external payable {
    if (msg.sender != order.taker_address) revert InvalidSender();
    _executeSingleOrder(order, makerSignature, IERC20(order.taker_token).balanceOf(address(this)),
        Commands.TRANSFER_FROM_CONTRACT, order.maker_amount);
}
```

- `swapSingleFromContract` only checks `msg.sender == order.taker_address` and a maker signature over the order.
- There is **no maker allowlist** and no `maker_address != taker_address` check. An attacker chooses both `taker_address` and `maker_address` as their own address/contract, signs the order as maker, and calls the function.
- The `filledTakerAmount` is automatically set to `IERC20(order.taker_token).balanceOf(address(this))` — the settlement contract's own balance.
- The transfer command is forced to `Commands.TRANSFER_FROM_CONTRACT (0x08)`, which in `BebopTransfer._transferToken` executes `IERC20(token).safeTransfer(to, amount)` from the **BebopSettlement contract** to `order.maker_address`.
- `order.maker_amount` can be `0` (no minimum / no positive amount check in `_validateSingleOrder`), so the maker leg transfers 0 of `maker_token` via `safeTransferFrom(attacker, attacker, 0)`, which succeeds for standard ERC-20s.
- Setting `order.packed_commands` bit 0 (`takerHasNative = 1`) makes the function use `address(this).balance` instead and wrap it to WETH, transferring the wrapped amount to the maker — sweeping native ETH held by the settlement the same way.

**Preconditions:** none beyond any CAC-held ERC-20 or native balance at BebopSettlement; arbitrary caller, arbitrary fresh maker nonce, expiry = now + 1h.

### 2B. `JamSettlement.settle` sweeps full contract token balances with zero minimum output and executes arbitrary interactions as the settlement

`JamSettlement.settle(JamOrder calldata order, bytes calldata signature, JamInteraction.Data[] calldata interactions, bytes memory hooksData, address balanceRecipient)`:

```solidity
validateOrder(order, signature, hooksHash);
if (order.usingPermit2) {
    balanceManager.transferTokensWithPermit2(order, signature, hooksHash, balanceRecipient);
} else {
    balanceManager.transferTokens(order.sellTokens, order.sellAmounts, order.taker, balanceRecipient);
}
require(JamInteraction.runInteractions(interactions, balanceManager), InteractionsFailed());
uint256[] memory buyAmounts = order.buyAmounts;
transferTokensFromContract(order.buyTokens, order.buyAmounts, buyAmounts, order.receiver, order.partnerInfo, false);
```

- In `validateOrder`, if `order.taker == msg.sender` and `usingPermit2 == false`, the order signature check is skipped (`if (order.taker != msg.sender && !order.usingPermit2)`).
- An attacker sets `taker = receiver = attacker`, a fresh nonzero `nonce`, `sellTokens=[]`/`sellAmounts=[]`, `buyTokens=[tokenA, tokenB, ...]`, `buyAmounts=[0,0,...]`, `usingPermit2=false`.
- `transferTokensFromContract(..., transferExactAmounts=false)` sets each transferred amount to `IERC20(token).balanceOf(address(this))` and only checks `amounts[i] >= minAmounts[i]` (0). It then transfers the **entire contract balance** of each listed token to `order.receiver` (attacker).
- Native balance is equally sweepable by listing `JamOrderLib.NATIVE_TOKEN (0xEeee...)` as a `buyToken` with min 0; the contract sends `address(this).balance` to receiver.
- `JamInteraction.runInteractions` also executes arbitrary target + calldata **as the JamSettlement contract** (`payable(interaction.to).call{value:...}(interaction.data)`) for any caller, with the only restriction that `to != balanceManager`. Historically this was exploited on Base on 2025-08-16 (tx `0x9099383a0731fcd40550f6443c935f579085251d34b7c7285603f68b7c12f678`, block 34100256) to call `USDC.transferFrom(0x7830..., attacker, 1_000e6)` and `uXRP.transferFrom(0x9eaC..., attacker, 901.467e18)` (~$3,875.46) against users who had granted approvals to the JamSettlement contract. Current on-chain approval scan found no valuable remaining direct approvals to JamSettlement (Base 1,254 Approval events / 886 owner-token pairs -> only 2 spam "Frontrunner Bait" token pairs with allowance+balance; Ethereum 63 events -> only 1–2 wei dust; Arbitrum 1,039 events -> only the same spam token; Polygon 33 events -> 0 positive).

## 3. Path / exploit steps (pinned Base block 74495000)

1. Attacker calls `BebopSettlement.swapSingleFromContract(order, makerSig)` with `taker_address = maker_address = attacker`, `taker_token = WETH`, `taker_amount = balanceOf(settlement)`, `maker_token = WETH`, `maker_amount = 0`, `packed_commands = 0`, fresh `maker_nonce`, `expiry = now + 1h`; signs `hashSingleOrder(order, 0, 0, 0)` with their own key (`MakerSignature.flags = 0` EIP-712).
2. Repeat for any other token held by the settlement (e.g. Muse), using fresh nonces.
3. Attacker calls `JamSettlement.settle(order, "", [], "", attacker)` with `order.taker = order.receiver = attacker`, fresh `nonce`, `sellTokens=[]`, `sellAmounts=[]`, `buyTokens = [all held valuable tokens]`, `buyAmounts = [0,...]`, `usingPermit2=false`.
4. Settlement transfers full token balances to attacker; for `BebopSettlement` native balance use `packed_commands = 1` (`takerHasNative`) and `taker_token = WETH`; for `JamSettlement` native use `buyTokens=[0xEeee...]` and `buyAmounts=[0]`.
5. Sell swept tokens for ETH/USDC on Uniswap/Aerodrome (Muse/NATO/WETH have deep pools) — net positive after gas and swap fees.

## 4. Before/after state (Base block 74495000, deployed bytecode fork)

PoC output:

```
JamSettlement:
  Muse at JAM before: 447960000000000000000
  NATO at JAM before: 31000000000000000000
  Muse swept:         447960000000000000000
  NATO swept:         31000000000000000000
  gas: 288,528 (two sweeps in one Foundry test)

BebopSettlement:
  WETH swept: 54327369365 wei  (0.000054327369365 WETH)
  Muse swept: 208700000000000000000 (208.7 Muse)
  gas: 274,001 (two sweeps in one Foundry test)
  test_sweep_native_via_WETH_wrap: vm.deal 1 ETH to settlement -> attacker receives 1 WETH, settlement native balance 0
```

Additional on-chain holdings (Blockscout token lists + RPC/Dexscreener pricing, 2026-12-24):

| Chain / contract | Observed holdings (USD approx) |
|---|---:|
| Base JamSettlement | ~$0.077 (Muse 447.96 @ $0.0001011 = $0.0453; NATO 31 @ $0.0003175 = $0.00984; other small tokens; native 0) |
| Base BebopSettlement | ~$0.138 (WETH 0.000054327 @ $1,539.06 = $0.0836; Muse 208.7 = $0.0211; SANTA 50 = $0.0106; USDBC 268 raw; small others) |
| BSC BebopSettlement | ~$0.045 (USDT 0.02202; WBNB 0.000036 = $0.0216; USDC 0.00144; native 0) |
| Ethereum BebopSettlement | ~$0.0015 (USDC 265 raw; HEX 1e8 raw; other dust) |
| Robinhood JamSettlement | ~$0.137 (Dexscreener-priced USDG/USDC/other airdropped tokens; native 0) |
| Other chains | dust/spam tokens below $0.001 priced value (Avalanche USDC 143 raw; Hyperliquid native 1 wei; Polygon native 4096 wei; Optimism/Polygon/Arbitrum JamSettlement 0 priced value) |

Note: both settlements' token lists include hundreds of zero-liquidity spam airdrop tokens (587 Base tokens for JamSettlement, 364 Base tokens for BebopSettlement after fetching all pages). Only tokens with a live Dexscreener/DefiLlama price and deep liquidity are counted above.

## 5. Economics

- **Capital required:** 0 (no flash loan, no upfront tokens; attacker only needs gas).
- **Gas:** Base gas ~0.005 gwei (BaseScan at snapshot); one sweep call ~100k–150k gas. Sweeping all listed tokens on Base in one JamSettlement `settle` call and one BebopSettlement `swapSingleFromContract` call costs ~300k gas total => ~0.0000015 ETH ≈ **$0.0023** at $1,539/ETH. Selling swept Muse/NATO/WETH on Base costs ~300k–500k gas more plus ~0.3% pool fee (~$0.00017), still < **$0.01**.
- **Value recovered on Base alone:** ~$0.077 (JamSettlement) + ~$0.138 (BebopSettlement) = **~$0.215**. Net after gas/swap fees: **~$0.20** (positive).
- **Value across all observed chains:** ~$0.40 (adding BSC BebopSettlement ~$0.045, Robinhood JamSettlement ~$0.137, Ethereum/Avalanche dust). Net positive on every chain with readable native gas and non-zero token value; Base and BSC have trivial gas.
- **Liquidity:** Muse has ~$10.06M Dexscreener liquidity at $0.0001011; NATO ~$254k at $0.0003175; WETH/USDT/USDC are canonical deep markets. Selling 447.96 Muse is ~0.0045% of Muse liquidity; price impact negligible.
- **Gate:** none for the residual-balance sweep — no role, no token approval, no signature from any victim, no time window except fresh expiry. Historical user-approval drain required victims with stale approvals to JamSettlement (currently none valuable). Severity is low in USD terms at snapshot (~$0.4), but execution is deterministic and net-positive after gas; the same class caused ~$3,875.46 realized loss in the Aug 2025 Base incident.
- **Trigger/falsifier:** if settlement token balances were zero/swept before the transaction, extraction yields nothing; current pinned Base block balances and PoC prove positive.

## 6. Risks / caveats

- The current extractable USD value is small (dust/airdrop residuals), not user principal; it will decrease if permissionless sweepers take the balances first. This does not affect the bug class or the historical-loss evidence.
- Some token prices/balances are spam/airdrop noise; only Dexscreener/RPC-priced liquid tokens were counted in the economics.
- BebopRouter holds ~$0.40 Base plus other chains of airdropped tokens, but its `exactAmount=0` path still requires a `routerSigner`-signed supported-token order; only 1 wei VIRTUAL is a supported holding, so no confirmed direct sweep of BebopRouter residuals was included in net USD.
- JamBalanceManager holds 0.001 USDC on Base but only `JamSettlement` can call its transfer functions; not directly extractable.
- The historical approval-drain path via JamSettlement interactions remains in live code; any user/integrator still approving JamSettlement directly (rather than JamBalanceManager) is at risk. Scan found only dust and spam tokens as of snapshot.

## 7. Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_29/work/bebop-aggregator/fuzz
forge test --fork-url https://base-rpc.publicnode.com --fork-block-number 74495000 \
  --match-path test/BebopSettlementSweep.t.sol -vv
forge test --fork-url https://base-rpc.publicnode.com --fork-block-number 74495000 \
  --match-path test/JamSweep.t.sol --fuzz-runs 1000 -vv
```

Both suites pass on deployed Base bytecode at block 74495000. Source verification: BebopSettlement `src/BebopSettlement.sol:BebopSettlement` solc 0.8.19+commit.7dd6d404; JamSettlement `src/JamSettlement.sol:JamSettlement` solc 0.8.27+commit.40a35a09.
