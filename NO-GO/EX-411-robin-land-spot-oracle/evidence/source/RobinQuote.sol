//SPDX-License-Identifier: MIT
pragma solidity ~0.8.17;

import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {IStateView} from "./uniswap/IPoolManagerMinimal.sol";

/// @dev The Chainlink AggregatorV3 slice Robin reads (8-decimal ETH/USD).
interface IEthUsdFeed {
    function latestRoundData()
        external
        view
        returns (uint80 roundId, int256 answer, uint256 startedAt, uint256 updatedAt, uint80 answeredInRound);
}

/// @title RobinQuote
/// @notice Dollars → ETH → ROBIN at the pool's spot price. The Chainlink
///         ETH/USD feed turns cents into wei (checked the way RobinPriceOracle
///         checks it), and the Uniswap v4 pool's sqrt price turns wei into
///         ROBIN with the arithmetic RobinTokenController uses:
///         price = (sqrtP / 2^96)^2 token1 (ROBIN) per token0 (ETH).
library RobinQuote {
    error InvalidFeedAnswer(int256 answer);
    error StaleFeed(uint256 updatedAt, uint256 maxAge);

    /// @dev cents → attoUSD is ×1e16; attoUSD → wei is ×1e8 / answer (8-decimal feed).
    function usdCentsToWei(uint256 usdCents, IEthUsdFeed feed, uint256 maxFeedAge) internal view returns (uint256) {
        (, int256 answer, , uint256 updatedAt, ) = feed.latestRoundData();
        if (answer <= 0) revert InvalidFeedAnswer(answer);
        if (updatedAt > block.timestamp || block.timestamp - updatedAt > maxFeedAge) revert StaleFeed(updatedAt, maxFeedAge);
        return Math.mulDiv(usdCents * 1e16, 1e8, uint256(answer));
    }

    function weiToRobin(uint256 weiAmount, IStateView stateView, bytes32 poolId) internal view returns (uint256) {
        if (weiAmount == 0) return 0;
        (uint160 sqrtPriceX96, , , ) = stateView.getSlot0(poolId);
        uint256 q = Math.mulDiv(weiAmount, sqrtPriceX96, 1 << 96);
        return Math.mulDiv(q, sqrtPriceX96, 1 << 96);
    }

    function usdCentsToRobin(
        uint256 usdCents,
        IEthUsdFeed feed,
        uint256 maxFeedAge,
        IStateView stateView,
        bytes32 poolId
    ) internal view returns (uint256 robin, uint256 weiAmount) {
        weiAmount = usdCentsToWei(usdCents, feed, maxFeedAge);
        robin = weiToRobin(weiAmount, stateView, poolId);
    }
}
