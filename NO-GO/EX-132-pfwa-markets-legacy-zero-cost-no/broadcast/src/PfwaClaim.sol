// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

interface IERC20 {
    function balanceOf(address) external view returns (uint256);
    function totalSupply() external view returns (uint256);
    function name() external view returns (string memory);
}
interface IBondingCurveToken is IERC20 {
    function buy(uint256 tokenAmount) external payable;
    function claimWinnings() external;
    function costToBuy(uint256 tokenAmount) external view returns (uint256);
    function costToBuyWithFee(uint256 tokenAmount) external view returns (uint256);
    function marketResolved() external view returns (bool);
    function fixedRedemptionPrice() external view returns (uint256);
    function marketFactory() external view returns (address);
    function marketId() external view returns (uint256);
    function optionId() external view returns (uint256);
    function expirationTime() external view returns (uint256);
}
interface IPFWA {
    function getMarket(uint256 marketId) external view returns (string memory, uint8, uint256, bool, address, uint256, uint256);
    function getOptionTokenAddresses(uint256 marketId) external view returns (address[] memory);
    function postExpirationGrace() external view returns (uint256);
    function owner() external view returns (address);
    function relayer() external view returns (address);
}
