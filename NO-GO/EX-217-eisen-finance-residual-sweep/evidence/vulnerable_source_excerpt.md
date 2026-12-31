# Verified source excerpt — EISEN Finance facets (Base verified source; same selectors live on target chains)

Sources verified on Base (Etherscan V2 `getsourcecode` evidence in the dossier tree and
re-fetched bytecode in `../pinned_live_state.json`). The four primary chains plus 19
other readable chains expose the same selector set (`0x295f8433`, `0xd33ee2a4`,
`0x53e9d16c`, `0x707ea9bd`) in `facets()` at the pinned blocks; see
`../pinned_live_state.json` `selectors_present`.

## 1. Public `WithdrawFacet.wrapETH` (selector `0x295f8433`)

`WithdrawFacet.sol` has no access control on `wrapETH` or `unwrapETH` (only `withdraw`
checks owner/access control):

```solidity
function wrapETH(
    uint256 amountIn,
    Recipient recipient
) public payable returns (address inputToken, address outputToken, uint256 amountOut) {
    amountOut = amountIn;
    inputToken = Constants.ETH_ADDRESS;
    outputToken = LibPayments.WETH();
    LibPayments.wrapETH(recipient.map(), amountIn);
}

function unwrapETH(
    uint256 amountIn,
    Recipient recipient,
    Payer payer
) public payable returns (address inputToken, address outputToken, uint256 amountOut) {
    inputToken = LibPayments.WETH();
    outputToken = Constants.ETH_ADDRESS;
    LibPayments.permit2TransferFrom(
        inputToken,
        Payer.unwrap(payer.payerMap()),
        address(this),
        amountIn.toUint160()
    );
    amountOut = amountIn;
    LibPayments.unwrapWETH9(recipient.map(), amountIn);
}
```

## 2. `LibPayments` sentinel handling (no access control)

```solidity
function wrapETH(Recipient recipient, uint256 amount) internal returns (uint256 amountOut) {
    if (amount == Constants.CONTRACT_BALANCE) {
        amount = address(this).balance;
    } else if (amount > address(this).balance) {
        revert GenericErrors.GenericError(GenericErrors.INSUFFICIENT_VALUE);
    }
    if (amount > 0) {
        PaymentStorage storage ps = paymentStorage();
        IWETH9(ps.WETH9).deposit{value: amount}();
        if (Recipient.unwrap(recipient) != address(this)) {
            IWETH9(ps.WETH9).transfer(Recipient.unwrap(recipient), amount);
        }
    }
    amountOut = amount;
}

function unwrapWETH9(Recipient recipient, uint256 amount) internal returns (uint256 amountOut) {
    PaymentStorage storage ps = paymentStorage();
    if (IWETH9(ps.WETH9).balanceOf(address(this)) < amount) {
        revert GenericErrors.GenericError(GenericErrors.INSUFFICIENT_VALUE);
    }
    IWETH9(ps.WETH9).withdraw(amount);
    if (Recipient.unwrap(recipient) != address(this)) {
        Recipient.unwrap(recipient).safeTransferETH(amount);
    }
    amountOut = amount;
}

function payerMap(Payer payer) internal view returns (Payer outPayer) {
    if (Payer.unwrap(payer) == Constants.MSG_SENDER) {
        outPayer = Payer.wrap(msg.sender);
    } else if (Payer.unwrap(payer) == Constants.ADDRESS_THIS) {
        outPayer = Payer.wrap(address(this));
    } else {
        revert GenericErrors.GenericError(GenericErrors.INVALID_PARAMS);
    }
}
```

`CONTRACT_BALANCE = 0x8000...0000` makes `wrapETH(CONTRACT_BALANCE, attacker)` wrap the
diamond's entire native balance into WETH/WMON and transfer it to the caller-supplied
recipient. `Payer = address(2)` (`ADDRESS_THIS`) makes `unwrapETH` withdraw the diamond's
own WETH/WMON and send the native asset to the recipient; `permit2TransferFrom` is a
no-op when `from == to == diamond`.

## 3. Public swap facets spending diamond balances

`UniV2Facet.uniV2SwapExactInput(uint256,address,address[],address,address)` (selector
`0x53e9d16c`) and `uniswapV3SwapExactInput(uint256,bytes,address,address)` (selector
`0x707ea9bd`) validate the payer sentinel through `payerMap()` (only `address(1)` =
msg.sender and `address(2)` = `address(this)` accepted). With `payer = address(2)` on a
direct public call the facet pulls the diamond's own input token balance and swaps it to
an attacker-controlled recipient. Fork evidence in `../forge_fork_monad.log` and
`../forge_fork_bsc_soneium_mode.log` proves the exact sweeps.
