// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface Vm {
    function envOr(string calldata name, string calldata defaultValue) external view returns (string memory);
}

interface IERC20View {
    function balanceOf(address) external view returns (uint256);
    function totalSupply() external view returns (uint256);
}

interface IGameView {
    function token() external view returns (address);
    function owner() external view returns (address);
    function poolBalance() external view returns (uint256);
    function totalShares() external view returns (uint256);
    function config() external view returns (uint256, uint256, uint256, uint256, uint256);
}

interface ILBPairView {
    function getTokenX() external view returns (address);
    function getTokenY() external view returns (address);
    function getReserves() external view returns (uint128, uint128);
    function getSwapOut(uint128 amountIn, bool swapForY) external view returns (uint128, uint128, uint128);
    function getSwapIn(uint128 amountOut, bool swapForY) external view returns (uint128, uint128, uint128);
}

/// @notice Read-only preflight simulation for EX-206 (NO-GO). Run via run.sh (no --broadcast).
contract Preflight {
    address constant GAME = 0x98B2973f55E1a47BF9722C71aC0E8C24FDa1844F;
    address constant CUSD = 0xBbdE1692Bce2D1D2e02DdDD8AeCebD21D1CaEF9C;
    address constant PAIR = 0xb7D9cf2Fe9f21aB6bc9DA51399b6eeaB40462366;

    function run() external view {
        require(block.chainid == 43114, "ABORT: wrong chain (expected Avalanche 43114)");
        IGameView g = IGameView(GAME);
        require(g.token() == CUSD, "ABORT: unexpected game token");
        uint256 pool = g.poolBalance();
        require(pool >= 10_000_000, "ABORT: pool below minBet*10");
        require(g.totalShares() > 0, "ABORT: no shares");
        (uint256 rtp, uint256 fee, uint256 maxWin, uint256 minBet, uint256 maxBetRatio) = g.config();
        require(rtp == 9000 && fee == 2500 && maxWin == 1000 && minBet == 1_000_000 && maxBetRatio == 1000, "ABORT: config changed");

        ILBPairView p = ILBPairView(PAIR);
        (uint128 reserveX, uint128 reserveY) = p.getReserves();
        uint256 pairCusd = IERC20View(CUSD).balanceOf(PAIR);
        uint256 pairUsdc = IERC20View(p.getTokenY()).balanceOf(PAIR);
        require(reserveX > 0 && reserveY > 0, "ABORT: pair empty");
        require(pairCusd > 0 && pairUsdc > 0, "ABORT: pair balances empty");
        // Hard-coded max USD realizable at pinned state is ~$1.70; if reserveY changes materially, re-run analysis.
        require(reserveY <= 5_000_000, "ABORT: pair USDC reserve changed > $5; re-evaluate verdict");
        // Quote sell of 290 cUSD (all of it cannot be filled; out is capped by reserveY)
        (uint128 left, uint128 out, ) = p.getSwapOut(290_000_000, true);
        require(left > 0, "ABORT: full 290 cUSD unexpectedly fillable");
        require(out <= reserveY, "ABORT: quote exceeds reserve");
        // Quote acquisition cost of 10 cUSD minimum 10-bet stake
        (uint128 cost, uint128 outLeft, ) = p.getSwapIn(10_000_000, false);
        require(outLeft == 0 && cost > 0, "ABORT: acquisition quote invalid");
    }
}
