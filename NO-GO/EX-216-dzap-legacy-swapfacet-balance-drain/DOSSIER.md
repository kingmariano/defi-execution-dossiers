# DZap — legacy SwapFacet unaccounted refund drains DZapDiamond balances

- **Slug:** `dzap` (queue rank 1470; wave 30, agent 11)
- **Track:** `aggregators` — DEX Aggregator
- **Verdict:** EXTRACTABLE — confidence HIGH
- **Chains:** Polygon (chainId 137) primary PoC; same legacy facet registered on Avalanche, Mantle, Celo (native balances also present)
- **Pinned state:** Polygon block **99,592,585** (the DRPC `debug_traceCall` block used for the traced PoCs below)
- **No EX number assigned** (parent assigns from EX-01)

## Protocol

DZap is a cross-chain DEX aggregator. Users call the per-chain `DZapDiamond` EIP-2535 router, currently at
`0xF708e11A7C94abdE8f6217B13e6fE39C8b9cC0a6` on Polygon (and on many other EVM chains). The diamond delegates
function selectors to registered facets. Its Ethereum/Polygon selector table still includes the legacy August-2025
`SwapFacet` facet:

- Diamond: `0xF708e11A7C94abdE8f6217B13e6fE39C8b9cC0a6` (Polygon; runtime size 194 bytes, keccak `0x0335e74ab5aac447fe2b33e52d09f3b25460dbc1a5a26801a4329c7c474f5864`)
- Legacy `SwapFacet` facet: `0xDFFD3a88dbF0C2E2Fadd5cD61FcB8aE50AEb7B27` (runtime 9,238 bytes, keccak `0x4622f2e96313e2d9e56a3fb63f57be58bd60a7e57c052dd62171a109a817ef77`)
  - selectors still live in `facets()`: `0x76dda4cd`, `0xa56c5742`, `0xbad9a133`
- Whitelisted DEX target used in the PoC: Uniswap SwapRouter02 `0x68b3465833fb72A70ecDF485E0e4C7bD8665Fc45` (`isDexWhitelisted == true` on Polygon at pin)
- DZap did not deregister this legacy facet when it added `SwapFacetV2` (`0x2d69dd...`) and `SwapFacetV3` (`0xB5ae785...`). There is no caller allowlist or role gate on the legacy swap selectors.

## Bug

Legacy `SwapFacet` exposes the batch swap with `bool withoutRevert`:

```
swap(bytes32 _transactionId, address _integrator, InputToken[] calldata _inputTokens,
     SwapData[] calldata _swapData, SwapExecutionData[] calldata _swapExecutionData, bool withoutRevert)
```

(selector `0x76dda4cd`; the third overload `0xa56c5742` has the same missing-deposit problem). In the deployed facet:

1. `SwapFacet.swap` calls `LibAsset.depositBatch(msg.sender, _inputTokens)` — the attacker passes an **empty**
   `_inputTokens` array, so nothing is deposited and no caller balance is required.
2. `_executeSwaps` validates only `_swapExecutionData.callTo` (DEX whitelist), `_swapData.recipient != 0`, and
   `_swapData.fromAmount != 0`. It does **not** require `_inputTokens` to cover `_swapData.fromAmount`.
3. `LibSwap.swap` computes `nativeValue = _fromAmount` for native `from` (or calls
   `maxApproveERC20(_from, approveTo, _fromAmount)` for ERC20), then calls the whitelisted DEX with the caller-supplied
   `swapCallData`. When that call **fails** and `withoutRevert == true` it executes:
   ```solidity
   if (_withoutRevert) {
       LibAsset.transferToken(_from, _user, _fromAmount); // _user == msg.sender
       return 0;
   }
   ```
   This "refund" is paid from the diamond's own balance, not from any deposit by `_user`. There is no accounting that
   `_fromAmount` was ever received in this call.
4. An attacker sets `_from = 0xEeee...EEeE` (native) and `_fromAmount` = the diamond's entire native balance, or
   `_from = <any ERC20>` and `_fromAmount` = diamond's entire token balance. `callTo` is a whitelisted DEX
   (`0x68b346...` on Polygon) and `swapCallData = 0xdeadbeef` deterministically reverts (unknown selector).
   The empty-deposit call returns success and transfers the diamond's full balance of `_from` to the attacker.

The same facet also has an unauthenticated successful-swap path (`0xbad9a133` / `0x76dda4cd` with a valid DEX
calldata) that spends the diamond's native balance: in the parent PoC we swapped the diamond's 2.430291317202555037
MATIC through Uniswap SwapRouter02 with `recipient = attacker`, receiving 137,793 USDC.e (6 decimals). The failed-call
refund path is stronger because it needs no DEX liquidity, no deposit, and works for every standard ERC20 the diamond
holds.

## Path

```
attacker EOA
  -> DZapDiamond 0xF708... (Polygon) delegatecall selector 0x76dda4cd
     -> legacy SwapFacet 0xDFFD3a...
        -> depositBatch(msg.sender, [])            // no-op
        -> LibSwap.swap(_from=EEE/any token, _fromAmount=diamond balance, withoutRevert=true)
           -> callTo.call{value: nativeValue}(0xdeadbeef) -> revert
           -> LibAsset.transferToken(_from, msg.sender, _fromAmount)
              -> native transfer / SafeERC20 transfer of the diamond's whole balance to attacker
        -> emit DZapBatchTokenSwapped, return success (withoutRevert swallowed the call failure)
```

For an ERC20 `_from`, `maxApproveERC20` also grants the attacker's chosen `approveTo` a max allowance before the
failing call; the refund transfers the full balance directly, so the attacker can drain tokens in the same call.

## Pinned before/after state (Polygon block 99,592,585; hash `0x692aa03f3920edec8cbbab5f8a18c70fa40bcdd6a3937a03cf1e687fee849dba`, timestamp 1,798,094,406)

PoC 1 — failed-call native refund (`debug_traceCall` at block 99,592,585; call from `0x...dEaD`, value 0):

- Before: DZapDiamond native balance = **2,430,291,317,202,555,037 wei** (2.430291317202555037 POL)
- Outer call: `from 0x...dEaD -> 0xF708...`, sel `0x76dda4cd`
- Delegatecall to legacy facet `0xDFFD3a...`
- Call to whitelisted `0x68b346...` with `value = 2,430,291,317,202,555,037`, sel `0xdeadbeef` -> **reverts**
- Final call: `0xF708... -> 0x...dEaD`, `value = 2,430,291,317,202,555,037` -> **success**
- After: DZapDiamond native balance = **0**; attacker receives the full native balance. Gas used 78,697.

PoC 2 — successful DEX spend (`debug_traceCall` at same pin; call from `0x...dEaD`):

- Outer call selector `0xbad9a133` (legacy single swap), `from = EEE`, `to = USDC.e`, `recipient = attacker`,
  `callTo = 0x68b346...`, `approveTo = 0x68b346...`, `swapCallData = exactInputSingle(WPOL -> USDC.e fee 500,
  recipient=attacker, amountIn=2.430291317202555037)`.
- Trace shows the diamond forwarding **2,430,291,317,202,555,037 wei** to SwapRouter02, WMATIC deposit + V3 pool swap
  `0xa374...`, and USDC.e `transfer(attacker, 137793)` (USDC.e has 6 decimals; this is 0.137793 USDC.e, equal to the
  swapped MATIC value at pin). The attacker paid 0 value in the outer call.

Anvil fork reproduction (`work/dzap/poc/polygon_drain.sh`, fork block 99,592,603) independently confirmed:
diamond MATIC before `2,430,291,317,202,555,037` -> after `0`; attacker USDC.e `0 -> 137,793`.

## Extractable value at the pin (Polygon)

Verified token balances of `0xF708...` at block 99,592,585 via `balanceOf` batch calls and DefiLlama prices:

| Asset | Balance | Note |
|---|---:|---|
| Native POL | 2.430291317202555037 | direct failed-refund drain |
| WPOL `0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270` | 7.737538249 | ERC20 path (approveTo=attacker / refund) |
| WETH `0x7ceB23fD6bC0adD59E62ac25578270cFf1b9f619` | 0.000001030272955006 | ERC20 path |
| USDT0 `0xc2132D05D31c914a87C6611C10748AEb04B58e8F` | 0.000001 | ERC20 path |
| 24 additional nonzero ERC20 tokens | nonzero | of 94 tokens checked (27 nonzero total incl. WPOL/WETH/USDT0): spam/meme tokens (e.g. AI 50,025,012; CES 1,000,000; SANTA 900,000; ENERGY 614,426; NB3 576,547; MOONCAT 109,086; POLYS 100,000; SHFL 100,000) — all drainable with the same ERC20 call; Dexscreener quotes most at <$0.02 each |

Known priced value at pin: WPOL 7.737538249 × $0.0566663 ≈ **$0.4384**; native POL
2.430291317202555037 × ~$0.0567 ≈ **$0.1378**; WETH ≈ **$0.0016**; total ≈ **$0.58** plus the spam tokens. On
Polygon, the failed-refund PoC uses **78,697 gas**; at the observed RPC gas price `279,210,937,500 wei` (= 2.7921e-7 POL/gas), execution gas costs
≈ 0.021974 POL (~$0.00125), and including the 21,000 intrinsic gas the total is ~99,697 gas ≈ 0.027836 POL
(~$0.00158), leaving ~**2.402 POL + 7.74 WPOL** net positive, even before the meme tokens.

Other confirmed registered legacy-facet chains also hold native balances at the snapshot: Avalanche
`0xF708...` 0.013430345539829225 AVAX; Mantle `0xF708...` 0.114860298518690224 MNT; Celo `0xF708...`
0.376535810099588631 CELO. The same legacy facet address/size (9,238 bytes) and selector set is present in each
diamond's `facets()` at the time checked.

## Economics / gate

- **Gate:** none. No signature, no fee-validator authorization, no deposit, no allowance, no flash loan, no price/oracle
  manipulation. The only preconditions are (a) the legacy selector remains in the diamond, (b) the diamond holds any
  native or ERC20 balance, and (c) `callTo` is a whitelisted DEX with a reverting call (Uniswap SwapRouter02 on
  Polygon; any whitelisted DEX works).
- **Net:** attacker gas ~78.7k execution + 21k intrinsic ≈ 0.0278 POL (~$0.0016) at the observed gas price; gross native +
  WPOL = ~10.17 POL equivalent (~$0.58 at pin) plus every ERC20 balance. Net > 0. It scales with the diamond's token/native balances and
  is repeatable token-by-token.
- **Risks:** none to attacker beyond gas and permissionless front-running; the legacy facet has no owner/caller check on
  the swap function, and balances can be drained token by token. If another actor drains first, value goes to them.

## Reproduction

Work artifacts are under `research/campaigns/remaining-defi-categories/waves/wave_30/work/dzap/`:

- `poc/polygon_drain.sh` — anvil fork sweep script; calls the legacy single-swap selector (`0xbad9a133`) from a local
  attacker on a fork and checks diamond/attacker balances.
- `poc/native_tx.json` — anvil receipt/log evidence for the swap (`USDC.e Transfer` to attacker `137793`).
- `evidence/traces.txt` — concise `debug_traceCall` summaries for both the failed-call refund (native drained) and the
  successful Uniswap swap path, at Polygon block 99,592,585.
- `evidence/polygon_diamond_balances.json` — nonzero ERC20 balance snapshot (94 tokens) and native balance.

A reader can reproduce the failed-call drain with eth_call/debug_traceCall:

```bash
# ABI selector 0x76dda4cd (legacy SwapFacet.swap with InputToken[]/SwapData[]/SwapExecutionData[]/bool)
# args: txId=0, integrator=attacker, inputTokens=[], swapData=[(recipient=attacker, from=0xEeee...,
#        to=0xEeee..., fromAmount=<diamond native balance>, minToAmount=0)],
#        swapExecutionData=[("x", 0x68b346..., attacker, 0xdeadbeef, false)], withoutRevert=true
# Call from attacker with value=0 to DZapDiamond 0xF708... at Polygon block 99,592,585.
# trace: diamond -> 0x68b346... {value: balance} reverts -> diamond -> attacker {value: balance}
```

No private key or mainnet transaction was used; all state checks were read-only (`eth_call`, `debug_traceCall`,
`balanceOf`, local anvil fork).
