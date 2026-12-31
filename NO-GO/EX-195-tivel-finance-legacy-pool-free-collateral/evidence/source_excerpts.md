# Pool.sol verified-source excerpts (Tivel Finance, zkSync Era)
Source: zkSync Era explorer verified source for `0x761b63F5800B2C1254021E99F3d0193710430048`
(saved in `research/campaigns/remaining-defi-categories/waves/wave_27/work/tivel-finance/src/pool_0x761b_explorer.json`,
ContractName `contracts/Pool.sol:Pool`, compiler 0.8.15). Live runtime keccak256 at fresh block 73512954:
`0x2b4dbbb64e671dafcace58204a7bc496b3e1bfd09aae64b15b9c26887af47546` (105,376 bytes).

Key live-bytecode-confirmed functions:

```solidity
function collect(address _to, uint256 _amount) external override lock {
    if (_amount > 0) {
        LiquidityPosition storage pos = liquidityPosition[msg.sender];
        ...
        if (_amount > pos.pendingFee || _amount > accFee) revert InsufficientOutput();
        pos.pendingFee -= _amount;
        TransferHelper.safeTransfer(quoteToken, _to, _amount);
        // accFee is never decremented here (lifetime accumulator)
        emit Collect(msg.sender, _to, _amount);
    }
}

function _checkInputTokens(IPositionStorage.OpenTradePositionParams memory _params)
    internal view returns (bool)
{
    if (_params.collateral != _params.baseToken) {
        uint256 collateralAmount = IERC20(_params.collateral).balanceOf(address(this));
        collateralAmount -= (collateralReserve[_params.collateral] + baseReserve[_params.collateral]);
        if (_params.collateral == _params.quoteToken) {
            collateralAmount -= (quoteReserve - quoteInDebt - accFee - accProtocolFee);
        }
        if (collateralAmount < _params.collateralAmount) return false;
        uint256 baseAmount = IERC20(_params.baseToken).balanceOf(address(this));
        baseAmount -= (collateralReserve[_params.baseToken] + baseReserve[_params.baseToken]);
        if (baseAmount < _params.baseAmount) return false;
    } else { ... }
    return true;
}

function open(IPositionStorage.OpenTradePositionParams memory _params)
    external override lock returns (bytes32 positionKey)
{
    ...
    if (!_checkInputTokens(_params)) revert InsufficientInput();
    IPositionStorage.TradePosition memory pos = _positionStorage.previewTradePosition(_params);
    ...
    uint256 realQuoteAmount = pos.quoteToken.amount - pos.fee;
    if (realQuoteAmount > _availableLiquidity()) revert InsufficientOutput();
    positionKey = _positionStorage.openTradePosition(pos);
    quoteInDebt += _params.quoteAmount;
    ...
    TransferHelper.safeTransfer(_quoteToken, _params.owner, realQuoteAmount);
}
```

At block 73512954: `quoteReserve=1,000,000`, `quoteInDebt=0`, `accFee=913,897`,
`accProtocolFee=0`, `withdrawingLiquidity=0`, USDC balance `1,001,897`, base/ collateral reserves 0.
Free collateral = `1,001,897 - 0 - 0 - (1,000,000 - 0 - 913,897 - 0) = 915,794` raw USDC.
