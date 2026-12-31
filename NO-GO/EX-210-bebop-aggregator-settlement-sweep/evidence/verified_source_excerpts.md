# Verified source excerpts (Sourcify exact match at Base 8453)

BebopSettlement 0xbbbbbBB520d69a9775E85b458C58c648259FAD5F (solc 0.8.19, runtime 24,163 B, codehash 0x40b1c563...e970 at blocks 74495000/74512823/74760000):

```solidity
function swapSingleFromContract(Order.Single calldata order, Signature.MakerSignature calldata makerSignature)
    external override payable {
    if (msg.sender != order.taker_address) revert InvalidSender();
    _executeSingleOrder(
        order, makerSignature, IERC20(order.taker_token).balanceOf(address(this)),
        Commands.TRANSFER_FROM_CONTRACT, order.maker_amount
    );
}
```
`Commands.sol`: `TRANSFER_FROM_CONTRACT = 0x08; // transfer from bebop contract`.

JamSettlement 0xbeb0b0623f66bE8cE162EbDfA2ec543A522F4ea6 (solc 0.8.27, runtime 24,433 B, codehash 0x8ce8c382...523b at blocks 74495000/74760000):

```solidity
function settle(JamOrder calldata order, bytes calldata signature, JamInteraction.Data[] calldata interactions,
    bytes memory hooksData, address balanceRecipient) external payable nonReentrant {
    // ... validateOrder(order, signature, hooksHash)
    if (order.usingPermit2) { ... } else {
        balanceManager.transferTokens(order.sellTokens, order.sellAmounts, order.taker, balanceRecipient);
    }
    require(JamInteraction.runInteractions(interactions, balanceManager), InteractionsFailed());
    uint256[] memory buyAmounts = order.buyAmounts;
    transferTokensFromContract(order.buyTokens, order.buyAmounts, buyAmounts, order.receiver, order.partnerInfo, false);
}
```
`JamValidation.validateOrder`: signature check skipped when `order.taker == msg.sender && !order.usingPermit2`.
`JamTransfer.transferTokensFromContract`: when `transferExactAmounts=false`, `amounts[i] = IERC20(tokens[i]).balanceOf(address(this))` and requires only `amounts[i] >= minAmounts[i]` (0), then `safeTransfer(receiver, amounts[i])`.

Live fork execution proved both paths at block 74760000 (see fork_test.log).
