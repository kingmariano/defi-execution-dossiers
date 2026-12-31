# Vingt.io — ExchangeIssuanceZeroEx arbitrary AllowanceHolder call drains router residuals

- **Target:** Vingt.io (`vingt.io`, queue rank 1144, wave 23 agent 22)
- **Track / category:** `farm-leverage` / Indexes
- **Verdict:** EXTRACTABLE — confidence **HIGH**
- **Chains:** Arbitrum (42161), BNB Chain (56)
- **Pinned blocks:** Arbitrum **536067415** (2026-12-23); BNB Chain **141081292** (2026-12-23)
- **PoC:** `waves/wave_23/work/vingt.io/fuzz/test/VingtDrain.t.sol` (`testArbDrainRouterResiduals`, `testBscDrainRouterResiduals`), output `waves/wave_23/work/vingt.io/fuzz/poc_results.log`

## Bug

Vingt deploys the new 0x exchange-issuance router `ExchangeIssuanceZeroEx` on both chains:

- Arbitrum **0x72A476AB4085228F31562210E9B28D5C21Cb4d2E** (created by `0x22aF...` at block 352547817)
- BNB Chain **0x0d098EA275531eB2C4d82773A48C31524e035E3B**

Both use `swapTarget = 0x0000000000001fF3684f28c67538d4D072C22734` (0x **AllowanceHolder**), not the legacy 0x ExchangeProxy. In `ExchangeIssuanceZeroEx`:

- `issueExactSetFromToken` / `redeemExactSetForToken` / `...FromETH` / `...ForETH` accept caller-supplied `bytes[] _componentQuotes` and call `_fillQuote(_quote)`, which simply does `swapTarget.call(_quote)`.
- Before the quote, `_safeApprove(component/inputToken, swapTarget, required)` sets the ERC-20 allowance to **type(uint256).max** whenever it is below the required amount. Both routers already have max allowance to AllowanceHolder for USDC/USDT/DAI/WBTC/WBNB/ETH/BTCB/WETH/ARB.
- AllowanceHolder exposes a public `exec(address operator, address token, uint256 amount, address payable target, bytes data)` that sets an **ephemeral allowance for an arbitrary caller-supplied `operator`** over the caller's (`owner` = the router's) tokens, then calls attacker-chosen `target` with attacker-chosen `data`. The operator immediately calls back `AllowanceHolder.transferFrom(token, owner=router, recipient=attacker, amount)` and moves the router's token balance.
- The router's own checks are per-component: in `_sellComponentsForOutputToken`, only `components[i]` balance is compared to `maxAmountSell`. By redeeming a 1-wei SetToken quantity with a set whose `components[0]` is not the token being stolen (or outputting a token that is unchanged), the quote can drain any other approved token held by the router while the checked component delta remains 0 <= 0. The `minOutputReceive` is caller-supplied and can be 0.

The same pattern means any residual token balance in the new routers is unprivileged-obtainable; the residual balances at the pinned blocks are meaningful dust/trapped value (especially BSC ~$2.477) and were confirmed live by a fork PoC.

## Path (Arb; BSC analogous)

1. Acquire **1 wei** of a valid Vingt SetToken (e.g. BTX or ETX on Arb; SIT/BSK on BSC) via the permissionless `BasicIssuanceModule.issue(setToken, 1, attacker)` — for 1 wei setToken the required components round up to 1 wei each, which the attacker obtains externally. (For reproducibility the fork test sources that 1-wei dust by `vm.prank` transfer from the SetToken itself rather than a whale; this is test setup only, does not touch router balances/allowances, and an attacker can equivalently buy/source 1 wei from any holder/DEX.)
2. Call `ExchangeIssuanceZeroEx.redeemExactSetForToken(setToken, outputToken, 1, 0, [quote], basicIssuanceModule, false)`.
3. `quote` = `AllowanceHolder.exec(address(stealer), tokenToSteal, routerBalance, address(stealer), abi.encodeCall(Stealer.drain, (tokenToSteal, router, attacker, routerBalance)))`.
4. `Stealer.drain` calls `AllowanceHolder.transferFrom(tokenToSteal, router, attacker, routerBalance)`; AllowanceHolder's ephemeral allowance was set for `operator=stealer`, `sender=router`, token; router's max ERC20 allowance pays it out.
5. The redemption loop checks only `components[0]` (chosen != tokenToSteal); WBTC/ETH/etc. delta is 0, so `maxAmountSell(0) >= componentAmountSold(0)` passes; `outputToken` is a token whose balance is unchanged (e.g. WETH on Arb, CAKE on BSC) so output delta is 0 and `minOutputReceive=0` passes.
6. Router transfers 0 output; the stolen token already sits with attacker.

## Before/after state (pinned blocks)

### Arbitrum block 536067415 — router 0x72A476AB4085228F31562210E9B28D5C21Cb4d2E

| Token | Router balance before | Attacker gain | Allowance router→AllowanceHolder before |
|---|---:|---:|---:|
| USDC (0xaf88...) | 221,492 (0.221492) | 221,492 | `type(uint256).max - ~1.6e29` (~max) |
| WBTC (0x2f2a...) | 28 (0.00000028) | 28 | ~max |
| ARB (0x912ce...) | 122,754,793,083,177,044 (0.122754793083177044) | same | max |
| **USD at pinned prices** | **~$0.2478** | **~$0.2478** | |

Post-PoC: router balances 0 for all three; attacker received full balances in `testArbDrainRouterResiduals` (PASS, gas 2,474,686 for setup+3 drains).

### BNB Chain block 141081292 — router 0x0d098EA275531eB2C4d82773A48C31524e035E3B

| Token | Router balance before | Attacker gain | Allowance router→AllowanceHolder before |
|---|---:|---:|---:|
| USDT (0x55d3...) | 749,597,398,690,208,136 (0.749597398690208136) | same | ~max |
| USDC (0x8AC7...) | 205,360,105,346,901,125 (0.205360105346901125) | same | ~max |
| DAI (0x1AF3...) | 198,269,414,663,273,290 (0.19826941466327329) | same | ~max |
| WBNB (0xbb4C...) | 1,786,893,596,544,581 (0.001786893596544581) | same | max |
| Binance-Peg ETH (0x2170...) | 126,561,532,771,145 (0.000126561532771145) | same | ~max |
| BTCB (0x7130...) | 6,902,349,772,610 (0.000006902349772610) | same | ~max |
| **USD at pinned prices** | **~$2.4770** | **~$2.4770** | |

Post-PoC: router balances left only 0-20 wei of component dust (redemption added 1-10 wei), attacker received full pre-existing balance of each token in `testBscDrainRouterResiduals` (PASS, gas 5,684,029 for setup+6 drains).

**Combined extractable:** ~**$2.72** at pinned block (Arb $0.2478 + BSC $2.4770).

## Economics / gate

- No capital lockup beyond ~$0.01 of 1-wei setToken components (and BSC/Arb gas). The attacker's ETH/ERC-20 funding is recovered in the SetToken redemption (dust); the stolen balances are net gain.
- Gas: measured Foundry gas includes handler/setup; even conservatively 300k-1M gas per drain at pinned gas prices is < $0.10 total on both chains. Net after gas ~**$2.6 positive**. Gate: only the routers' residual token balances; no flash loan/whale capital required. If router balances are swept by owner first, gain falls to 0.
- Attacker needs tiny amounts of the SetToken components to issue 1 wei setToken; can buy/obtain dust permissionlessly (or use any existing holder's transfer of 1 wei). No privileged role required.

## Non-realizable residuals (explicitly excluded from economics)

- BNB Chain old router `0xaa8BfcB1Bc18F0710699ba6852f1F91379266216` holds ~$6.05 of USDT/USDC/DAI/WBNB/ETH/BTCB/ADA/MATIC/XRP/DOT/AVAX/SOL/INJ plus 0.001 BNB, but its `swapTarget` is legacy 0x ExchangeProxy `0xDef1C0ded9bec7F1a1670819833240f027b25EfF`, whose `getFunctionImplementation(selector)` returns address(0) for `transformERC20`, `sellToPancakeSwap`, `sellToUniswap`, `multicall`, `bootstrap`, `migrate`, etc. at block 141081292; calls revert `NotImplementedError`. No public path exists to move those balances. Old Arb router `0x4f90...` has zero token balances. `FlashMintLeveragedExtended 0xB861...` holds only dust (2 USDC units, 16 sats WBTC, 21 wei aWETH, 2 aUSDC units, 8 sats aWBTC); `BatchFlashMint` ETH balance 0.

## Risks / caveats

- Router token balances are residual, not core protocol TVL; if owner sweeps or upgrades/router state changes, extraction value changes. At pinned blocks the balances and max allowances were verified directly by RPC; PoC succeeds deterministically against deployed bytecode.
- Attacker contract is needed to receive the AllowanceHolder target callback (Stealer in PoC); `AllowanceHolder._rejectIfERC20` only rejects ERC-20-like targets, not arbitrary contracts (validated in PoC).
- We did not count Aave leverage positions, SetToken backing, or strategy extensions as extractable; those are standard Set Protocol/Aave modules with no unprivileged drain found (sync permissionless, issuance hooks, manager-only paths).
- The Vingt documentation's "0x Flash Mint" describes these routers as exchange issuance helpers; the legacy 0x router is sunset. No admin/insider path is used.

## Reproduction

```
cd research/campaigns/remaining-defi-categories/waves/wave_23/work/vingt.io/fuzz
forge test --fork-url https://arb1.arbitrum.io/rpc --fork-block-number 536067415 --match-test testArbDrainRouterResiduals -vv
forge test --fork-url https://bsc-rpc.publicnode.com --fork-block-number 141081292 --match-test testBscDrainRouterResiduals -vv
```
Expected: both PASS; exact state in `state_pinned`/PoC logs; test asserts router token balance drained and attacker balance increased by full pre-existing amount.

## Scope / address discovery

All Vingt deployments from DefiLlama + docs + explorer lineage were mapped: both SetTokenControllers (Arb 10 sets, BSC 5 sets; including BTX/ETX/ARBX, BNBX, legacy ETH2X, dead SYI), SetTokenCreator factories, 5 modules/chain (BasicIssuance, DebtIssuanceV3, StreamingFee, Trade, AaveV3Leverage where applicable), 6 BaseManagerV2 managers, 6 FeeSplitExtensions, 6 AaveV3LeverageStrategyExtensions, 6 SupplyCapIssuanceHooks, adapters, FlashMintLeveragedExtended, BatchFlashMint, old/new ExchangeIssuanceZeroEx and Safes. Full inventory in `addresses/vingt.io.json`.
