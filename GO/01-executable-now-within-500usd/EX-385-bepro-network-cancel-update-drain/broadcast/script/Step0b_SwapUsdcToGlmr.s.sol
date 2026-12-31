// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface Vm {
    function startBroadcast() external;
    function stopBroadcast() external;
    function envUint(string calldata) external view returns (uint256);
    function envAddress(string calldata) external view returns (address);
}

interface IERC20 {
    function approve(address, uint256) external returns (bool);
}

interface IUniswapV2Router {
    function swapExactTokensForETH(uint256 amountIn, uint256 amountOutMin, address[] calldata path, address to, uint256 deadline)
        external
        returns (uint256[] memory amounts);
    function getAmountsOut(uint256 amountIn, address[] calldata path) external view returns (uint256[] memory amounts);
}

/// @notice Optional Moonbeam gas funding leg: swap USDC.wh (0x9317...) to native GLMR via Stellaswap V2.
/// Requires USDC.wh already delivered to attacker on Moonbeam (Wormhole/Axelar/aggregator).
/// Env: ATTACKER_ADDRESS, USDC_IN_WEI (6 decimals, e.g. 600000 = 0.6 USDC), MIN_GLMR_OUT_WEI.
contract Step0b_SwapUsdcToGlmr {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant USDC = 0x931715FEE2d06333043d11F658C8CE934aC61D0c;
    address constant WGLMR = 0xAcc15dC74880C9944775448304B263D191c6077F;
    address constant STELLA_ROUTER = 0x70085a09D30D6f8C4ecF6eE10120d1847383BB57;

    function run() external {
        address attacker = vm.envAddress("ATTACKER_ADDRESS");
        uint256 amountIn = vm.envUint("USDC_IN_WEI");
        uint256 minOut = vm.envUint("MIN_GLMR_OUT_WEI");
        uint256 deadline = block.timestamp + 900;
        address[] memory path = new address[](2);
        path[0] = USDC;
        path[1] = WGLMR;
        uint256[] memory out = IUniswapV2Router(STELLA_ROUTER).getAmountsOut(amountIn, path);
        require(out[out.length - 1] >= minOut, "minOut > quote");
        vm.startBroadcast();
        IERC20(USDC).approve(STELLA_ROUTER, amountIn);
        IUniswapV2Router(STELLA_ROUTER).swapExactTokensForETH(amountIn, minOut, path, attacker, deadline);
        vm.stopBroadcast();
    }
}
