// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IERC20Min {
    function balanceOf(address) external view returns (uint256);
    function transfer(address, uint256) external returns (bool);
    function approve(address, uint256) external returns (bool);
    function totalSupply() external view returns (uint256);
    function decimals() external view returns (uint8);
}

interface IUniV2Pair is IERC20Min {
    function token0() external view returns (address);
    function token1() external view returns (address);
    function getReserves() external view returns (uint112, uint112, uint32);
    function mint(address to) external returns (uint256 liquidity);
    function burn(address to) external returns (uint256 amount0, uint256 amount1);
}

interface IFirebirdVault is IERC20Min {
    function token() external view returns (address);
    function balance() external view returns (uint256);
    function deposit(uint256 amount, uint256 minShares) external returns (uint256);
    function withdraw(uint256 shares, uint256 minOut) external returns (uint256);
    function controller() external view returns (address);
    function governance() external view returns (address);
    function getVaultMaster() external view returns (address);
    function depositPaused() external view returns (bool);
    function withdrawPaused() external view returns (bool);
}

interface IVaultControllerMin {
    function balanceOf() external view returns (uint256);
    function withdrawalFee() external view returns (uint256);
    function investDisabled() external view returns (bool);
}

interface IVaultMasterMin {
    function withdrawalProtectionFee() external view returns (uint256);
}
