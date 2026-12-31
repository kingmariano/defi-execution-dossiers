# EXTRACTABLE — Drops: liquidation proxy `extraRepayAmount` allows zero-cost seizure of borrower collateral

- **Protocol:** Drops (Drops Loans / Drops NFT Loans, Compound v2 fork with NFT liquidation proxy)
- **Chain:** Ethereum mainnet (chain id 1)
- **Status:** EXTRACTABLE, confidence **HIGH** for the exploit primitive; economic realization is **gated by D1-ETH liquidity** (see Economics).
- **Auditor / wave:** wave 14, agent 9

## Affected deployed contracts

| Role | Address |
|---|---|
| Pool 1 Comptroller (Unitroller) | `0xB70FB69a522ed8D4613C4C720F91F93a836EE2f5` |
| Pool 1 Comptroller implementation `ComptrollerG3LiquidationMain` | `0xbE36092d081B25BE69777fA05C51F96fC6D91f23` |
| Pool 1 liquidation proxy (vulnerable caller) | `0x11FF91f17E43C2C5C241850d261CaE5Febb9B439` |
| Liquidation proxy implementation `NFTLiquidationG1` | `0x55666407d146e19B0Ca5F618Ee29566C157c5d95` |
| D1-ETH cToken (collateral seized) | `0xD72929e284E8bc2f7458A6302bE961B91bccB339` |
| D1-USDC cToken (dummy `cTokenCollateral` argument used to pass transfer guard) | `0x7489c6BaAba57d9a431642b26E034aCD191039f7` |
| Underwater borrower / victim | `0xAc9d7336eC3DF01596bD3bF20Ff53ACc66bb4761` |

The same flaw exists in pools 2–5, whose Comptroller implementations also read the caller-dependent `extraRepayAmount` from their respective hard-coded liquidation proxies:

- Pool 2 proxy `0xfaD844e28b309269bF7D11A7BC6B2ed993175598` → impl `0x35ae171dda486a77693f8b7c7898867c2f95f4a8`
- Pool 3 proxy `0x17A78cEA1aBAd58A4F6d87DC94A4a748f2965b20` → impl `0xc5ecef9b0981d2834d2a83f2cfe85d4d97a19f65`
- Pool 4 proxy `0x6b724474f3DE82FE4D37001bbe7235eEC1dE6035` → impl `0xb6cdf387c607a1a1178a9e983f36aede65da57f1` (`seizeGuardianPaused=true`, so currently unusable)
- Pool 5 proxy `0xAa95c2d1B3F78e86C41b22f3d202D15200a23E23` → impl `0x3ae03ee1abef401d74ae297fd883e0a06d8c8df5`

Pool 0 (`0x79b56CB219901DBF42bB5951a0eDF27465F96206`) uses `ComptrollerG1` and does not contain `getLiquidationExtraRepayAmount`.

## Bug

`NFTLiquidationG1.liquidateWithSingleRepayFresh` trusts the caller-supplied `cTokenRepay`:

```solidity
uint256 borrowedAmount = ICErc20(cTokenRepay).borrowBalanceCurrent(borrower);
require(repayAmount >= borrowedAmount, "invalid token repay amount");
extraRepayAmount = repayAmount.sub(borrowedAmount);
...
ICErc20(cTokenRepay).liquidateBorrow(borrower, borrowedAmount, cTokenCollateral);
```

The Comptroller then adds that proxy-controlled `extraRepayAmount` to the actual repayment when calculating seized collateral:

```solidity
// ComptrollerG3LiquidationMain
function getLiquidationExtraRepayAmount() public view override returns (uint) {
    address liquidationProxy = 0x11FF91f17E43C2C5C241850d261CaE5Febb9B439;
    if (ILiquidationProxy(liquidationProxy).isNFTLiquidation()) {
        return ILiquidationProxy(liquidationProxy).extraRepayAmount();
    }
    return 0;
}

// ComptrollerG3Liquidation.liquidateCalculateSeizeTokens
uint extraRepayAmount = getLiquidationExtraRepayAmount();
uint totalRepayAmount = add_(actualRepayAmount, extraRepayAmount);
...
seizeTokens = mul_ScalarTruncate(ratio, totalRepayAmount) / extendingDecimal;
```

`liquidateBorrowAllowed` also skips the close-factor cap whenever `getLiquidationExtraRepayAmount() != 0`.

With a malicious `cTokenRepay` contract that:

1. returns `0` from `borrowBalanceCurrent`,
2. returns an attacker token from `underlying()` whose `transferFrom` / `approve` / `transfer` are no-ops, and
3. in `liquidateBorrow` calls the real `D1-ETH.liquidateBorrow{value: 1 wei}(victim, D1-ETH)`,

the attacker passes an arbitrary `repayAmount`, pays only 1 wei of ETH to the real cETH market, and the Comptroller computes `seizeTokens` on `1 wei + extraRepayAmount` (the full value of the victim's collateral). The trailing `transferSeizedTokenFresh(cTokenCollateral, false)` in `liquidateWithSingleRepay` is given a dummy `D1-USDC` collateral address; it sees zero `D1-USDC`/USDC balances at the proxy and returns successfully, while the seized cETH is already held by the attacker-controlled `liquidator` (the malicious `cTokenRepay`).

## Path

1. Attacker deploys the malicious `cTokenRepay` (and no-op token).
2. Attacker calls `NFTLiquidationProxy(0x11FF...).liquidateWithSingleRepay(victim, D1-USDC, maliciousCToken, repayAmount)`.
3. Proxy computes `borrowedAmount = 0`, sets `extraRepayAmount = repayAmount`, records no real token transfer because underlying is the no-op token, and calls `maliciousCToken.liquidateBorrow(victim, 0, D1-USDC)`.
4. Inside that call, `maliciousCToken` calls `D1-ETH.liquidateBorrow{value: 1 wei}(victim, D1-ETH)`.
5. `D1-ETH` asks the Comptroller for `liquidateCalculateSeizeTokens(D1-ETH, D1-ETH, 1)`. The Comptroller reads proxy `extraRepayAmount = repayAmount` and returns seize tokens worth `(1 + repayAmount)` (capped by the victim's actual cETH balance rules), then `seize` transfers ~95% of the victim's cETH to the liquidator (`maliciousCToken`) and 5% to protocol reserves.
6. Back in the proxy, `extraRepayAmount` is reset to 0, `borrowBalanceCurrent` is checked on the malicious token (returns 0), and the dummy `transferSeizedTokenFresh(D1-USDC)` guard passes because the proxy holds no D1-USDC or USDC.
7. Attacker controls cETH now held by `maliciousCToken`.

## Before / after state (fork block 26,681,935)

- Victim `D1-ETH` balance before: `422,236,280` cETH (8 decimals; claim value `422,236,280 * 3.73017940591671714604018153e26 / 1e18 = 0.157501707608688462 ETH`)
- Attacker-paid real repayment: `1 wei` ETH (sent from `maliciousCToken` to `D1-ETH`)
- Victim `D1-ETH` balance after: `1` cETH unit (99.9999998% seized)
- Attacker-controlled `maliciousCToken` `D1-ETH` balance after: `401,124,466` cETH
- Protocol `D1-ETH` reserves seized: `21,111,813` cETH (5% protocol seize share)
- Seized cETH claim value: `401,124,466 * 3.73017940591671714604018153e26 / 1e18 = 0.149626622228254040 ETH`
- USD value at Drops/Chainlink ETH/USD `$1,479.05240487`: **≈ $221.31**
- Attacker net profit in ETH after a third-party cash inflow (modeled): **`0.149626622228990381 ETH`** (the extra 0.000000000000736341 ETH is the 1 wei seed/account rounding); see PoC test 2.
- Proxy `extraRepayAmount` returns to `0` after the transaction.

## Economics and gate

- **Cost:** 1 wei ETH to `D1-ETH` (plus gas; no real ERC20 repayment because the attacker token's `transferFrom` is a no-op).
- **Face value:** `0.14962662222825404 ETH` ≈ `$221.31` at the on-chain oracle/Chainlink ETH price.
- **Gate (current state):** at block 26,681,935 `D1-ETH` has `getCash() = 9 wei` (almost fully borrowed: `totalBorrows = 66.156638295658758740 ETH`, reserves `0.820007859760554459 ETH`; total cETH supply claims `~65.336 ETH`). The five largest borrowers (`0xce841f...`, `0x0ebbac...`, `0x29409d...`, `0x5f90dc...`, `0x50a269...`) account for ~`66.04 ETH` of debt with **zero remaining collateral**, so the cETH market is largely backed by bad debt and immediate `redeem` returns error code `14` (`TOKEN_INSUFFICIENT_CASH`).
- **Trigger for cash realization:** any borrower repayment or new supplier that raises `D1-ETH.getCash()` above `0.1496266 ETH` allows the attacker to redeem the seized cETH for that much ETH. Test 2 simulates a third-party `mint{value: 0.2 ether}()` into `D1-ETH` and confirms the attacker then redeems `0.149626622228990381 ETH`. The attacker can also hold/transfer the seized cETH (transferGuardianPaused=false) or use it as collateral to borrow the ~1 USDT cash available in D1-USDT (immediate borrow is small, gas-negative). The protocol cannot reclaim the seized cETH from the attacker without the attacker's action.
- **Severity rationale:** the vulnerability lets an unprivileged caller steal up to ~95% of any underwater borrower's collateral in pools 1–5 for a 1 wei repayment, bypassing close factor and full repayment; the victim in pool 1 loses `0.1575 ETH` of collateral claim for a `1 wei` payment while still retaining the debt. The exploit is also applicable to any future borrower with liquid collateral (e.g. pool 4 has 0.7765 ETH cash but currently `seizeGuardianPaused=true`, and no current shortfall borrower with collateral).
- **Gas:** PoC fork gas is `1,659,351` for the seizure test and `1,808,767` for cash-inflow realization; at Ethereum gas prices this is small relative to `$221` face value once liquidity is available.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_14/work/drops/poc/test/DropsExploit.t.sol`
- Config: `research/campaigns/remaining-defi-categories/waves/wave_14/work/drops/poc/foundry.toml`
- Run (pinned fork): 

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_14/work/drops/poc
forge test --fork-url https://ethereum-rpc.publicnode.com --fork-block-number 26681935 -vv
```

Observed:

```
[PASS] testExploitSeizesCollateral() (gas: 1659351)
  attacker_cETH_seized: 401124466
  seized_claim_value_wei: 149626622228254040
  d1_eth_cash_wei: 9
  redeem_error_code: 14
[PASS] testRealizationWithThirdPartyCashInflow() (gas: 1808767)
  attacker_eth_profit_after_cash_inflow: 149626622228990381
```

The pinned-block state was also confirmed at block 26,681,500 (same victim cETH balance `422236280`, same exploit behavior; the first run's redeem reverted with error 4/14 because `D1-ETH` cash was only 8 wei). Evidence and detailed addresses/lineage are in `addresses/drops.json` and `work/drops/`.

## Risks / caveats

- D1-ETH is currently cash-starved and largely bad-debt-backed; the paper claim is worth 0.1496 ETH but immediate ETH redemption is unavailable. Do not treat immediate current-block cash as liquid without the cash-inflow trigger.
- The victim's remaining debt is not repaid by the attack; liquidating with 1 wei leaves the victim underwater and may create protocol bad debt.
- D1-USDC/D1-USDT cash is near zero (1 USDT in D1-USDT); the attacker's seized cETH is a claim on future D1-ETH cash.
- The same function is also reachable through `liquidateWithSingleRepayV2` (identical internal `liquidateWithSingleRepayFresh` path), so any fix must patch the shared helper and the Comptroller's trust of proxy-supplied `extraRepayAmount`.
- Residual privileged/non-extracting observations found during lineage sweep: legacy Drops NFT Loans cTokens (`0x8f074d...` 250 USDC, `0x985297...` 0.01436034 WBTC, `0xa56131...` 0.1 ETH, `0x41b9db...` 125.397 ENJ) are seeded into old Unitrollers whose current implementation `0xe35058...` lacks `borrowAllowed`/`redeemAllowed` (calls revert; funds trapped); old liquidation proxy `0xdcbf67...` holds 1.1263 ETH + 1e11 WETH wei but `emergencyWithdraw` is only admin `0xd1f6...`; old DOP/veDOP/vesting/FeeDistributor contracts hold DOP (~$0.00048/DOP Uniswap V2/V3) with standard owner/beneficiary gates. These are recorded in `work/drops/lineage.json`.
