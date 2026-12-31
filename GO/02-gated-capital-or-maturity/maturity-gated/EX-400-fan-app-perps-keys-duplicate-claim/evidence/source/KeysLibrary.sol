// SPDX-License-Identifier: BUSL-1.1
pragma solidity =0.8.28;

import {UD60x18, ud, unwrap, convert} from "lib/prb-math/src/UD60x18.sol";

/// @title KeysLibrary - Bonding curve calculations for the Keys Protocol
/// @notice Implements the mathematical functions for key pricing using a bonding curve
library KeysLibrary {
    // Scaling constants
    /// @dev Scaling factor for fixed-point arithmetic (18 decimals)
    uint256 private constant SCALE = 1e18;

    // Bonding curve parameters
    /// @dev Exponent in the bonding curve formula (2.0 in fixed point)
    uint256 private constant CURVE_EXPONENT = 2_000_000_000_000_000_000;

    /// @dev Price multiplier in the bonding curve formula
    uint256 private constant PRICE_MULTIPLIER = 150_000;

    /// @dev Base price for each key in the bonding curve (0.001 in fixed point)
    uint256 private constant BASE_PRICE = 1_000_000_000_000_000;

    /// @dev Pre-calculated denominator: (CURVE_EXPONENT * PRICE_MULTIPLIER) / SCALE
    /// @notice This is a gas optimization to avoid repeated calculations
    uint256 private constant CURVE_DENOMINATOR = 300_000;

    /// @notice Calculates the total cost of buying a given amount of keys
    /// @param supply The current total supply of keys
    /// @param amount The amount of keys to buy
    /// @return The total cost in wei
    function getTotalCost(uint256 supply, uint256 amount) internal pure returns (uint256) {
        // Convert supply and newSupply to fixed-point format
        UD60x18 supplyFP = convert(supply);
        UD60x18 newSupplyFP = convert(supply + amount);
        UD60x18 exponentFP = ud(CURVE_EXPONENT);

        // Compute (supply + amount)^(CURVE_EXPONENT) and supply^(CURVE_EXPONENT)
        UD60x18 newSupplyPowFP = newSupplyFP.pow(exponentFP);
        UD60x18 supplyPowFP = supplyFP.pow(exponentFP);

        // Unwrap the results and compute the difference
        uint256 numeratorDifference = unwrap(newSupplyPowFP) - unwrap(supplyPowFP);

        // Compute the first term of total cost
        uint256 firstTerm = numeratorDifference / CURVE_DENOMINATOR;

        // Compute base price component
        uint256 baseComponent = (BASE_PRICE * amount) / SCALE;

        // Return total cost: firstTerm + baseComponent + BASE_PRICE * amount
        return firstTerm + baseComponent + (BASE_PRICE * amount);
    }

    /// @notice Calculates the total value of selling a given amount of keys
    /// @param amount The amount of keys to sell
    /// @param supply The current total supply of keys
    /// @return The total value in wei
    function getSellPriceWithSupply(uint256 amount, uint256 supply) internal pure returns (uint256) {
        // Calculate total value of all keys
        uint256 totalValue = getTotalCost(0, supply);

        // Calculate value of remaining keys
        uint256 remainingValue = getTotalCost(0, supply - amount);

        // Return the difference
        return totalValue - remainingValue;
    }
}
