//SPDX-License-Identifier: MIT
pragma solidity ~0.8.17;

/// @notice What the land contract needs from the forest.
interface IRobinForest {
    /// @dev Adds `amount` ROBIN (pulled from the caller) to the Seeds pool.
    function notifyReward(uint256 amount) external;

    /// @dev Adds the ETH sent with the call to the forest's ETH stream. Open to
    ///      anyone: the name controllers route a share of their revenue here.
    function notifyEthReward() external payable;

    /// @dev Called by the land contract after every plot transfer: pays the
    ///      previous owner what the plot had earned and dissolves the perch.
    function onPlotTransfer(uint256 plotId, address from, address to) external;
}

/// @notice What the forest needs from the land contract.
interface IRobinLand {
    function ownerOf(uint256 plotId) external view returns (address);

    function speciesOf(uint256 plotId) external view returns (uint8);

    function regionOf(uint256 plotId) external pure returns (uint8);
}
