# Verified source excerpt — DZap legacy SwapFacet (Polygon)

Source verified on Polygon at facet `0xDFFD3a88dbF0C2E2Fadd5cD61FcB8aE50AEb7B27`
(Etherscan V2 `getsourcecode`, `chainid=137`, fetched during this audit). Runtime size
9,238 bytes, runtime keccak `0x4622f2e96313e2d9e56a3fb63f57be58bd60a7e57c052dd62171a109a817ef77`
(recomputed from `eth_getCode` at the pinned block; see `../pinned_live_state.json` and
`../siblings_*.json`).

The deployed facet still contains all three legacy `swap` overloads, including
`swap(bytes32,address,InputToken[],SwapData[],SwapExecutionData[],bool)` selector
`0x76dda4cd`:

```solidity
contract SwapFacet is ISwapFacet, Swapper, RefundNative, Pausable, ReentrancyGuard {
    function swap(
        bytes32 _transactionId,
        address _integrator,
        InputToken[] calldata _inputTokens,
        SwapData[] calldata _swapData,
        SwapExecutionData[] calldata _swapExecutionData,
        bool withoutRevert
    ) external payable refundExcessNative(msg.sender) whenNotPaused nonReentrant {
        LibAsset.depositBatch(msg.sender, _inputTokens);
        _executeSwaps(_transactionId, msg.sender, _integrator, _swapData, _swapExecutionData, withoutRevert);
    }
}
```

`depositBatch` is a no-op when `_inputTokens` is empty, and there is no check that the
deposited amount covers `_swapData[i].fromAmount`:

```solidity
function depositBatch(address _from, InputToken[] calldata erc20Tokens) internal {
    uint256 i;
    uint256 length = erc20Tokens.length;
    for (i; i < length; ) {
        deposit(_from, erc20Tokens[i].token, erc20Tokens[i].amount, erc20Tokens[i].permit);
        unchecked { ++i; }
    }
}
```

`_validateSwapData` only checks the DEX whitelist, non-zero recipient and non-zero
`fromAmount` — never caller balance/deposit accounting:

```solidity
function _validateSwapData(address _recipient, uint256 _fromAmount, SwapExecutionData memory _swapExecutionData) internal view {
    if (!LibAllowList.isDexWhitelisted(_swapExecutionData.callTo)) revert DexNotWhitelisted(_swapExecutionData.callTo);
    if (_recipient == address(0)) revert NullAddrIsNotAValidRecipient();
    if (_fromAmount == 0) revert NoSwapFromZeroAmount();
}
```

`LibSwap.swap` forwards `fromAmount` of the diamond's native/ERC20 balance to the
whitelisted DEX, and when the call fails with `withoutRevert == true` refunds
`fromAmount` to `_user == msg.sender` **from the diamond's own assets**:

```solidity
function swap(
    address _user, address _recipient, address _from, address _to,
    uint256 _fromAmount, uint256 _minToAmount,
    SwapExecutionData memory _swapExecutionData, bool _withoutRevert
) internal returns (uint256 returnToAmount) {
    address recipient = _swapExecutionData.isDirectTransfer ? _recipient : address(this);
    uint256 initialToBalance = LibAsset.getBalance(_to, recipient);
    uint256 nativeValue;

    if (LibAsset.isNativeToken(_from)) {
        nativeValue = _fromAmount;
    } else {
        LibAsset.maxApproveERC20(_from, _swapExecutionData.approveTo, _fromAmount);
    }

    (bool success, bytes memory res) = _swapExecutionData.callTo.call{ value: nativeValue }(_swapExecutionData.swapCallData);

    if (!success) {
        if (_withoutRevert) {
            LibAsset.transferToken(_from, _user, _fromAmount);
            return (0);
        }
        revert SwapCallFailed(_swapExecutionData.callTo, bytes4(_swapExecutionData.swapCallData), res);
    }
    ...
}
```

No caller allowlist/role gate exists on `swap` beyond `whenNotPaused` and the generic
reentrancy guard; the pinned `eth_call` and fork tests show the path is live.
