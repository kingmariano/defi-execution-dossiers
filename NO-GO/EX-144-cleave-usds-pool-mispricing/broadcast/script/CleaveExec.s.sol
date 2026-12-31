// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

interface Vm {
    function envOr(string calldata name, string calldata defaultValue) external returns (string memory);
    function envOr(string calldata name, address defaultValue) external returns (address);
    function parseUint(string calldata value) external pure returns (uint256);
    function addr(uint256 privateKey) external returns (address);
    function startBroadcast(uint256 privateKey) external;
    function startBroadcast(address signer) external;
    function stopBroadcast() external;
}

interface IERC20 {
    function balanceOf(address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
}

interface IWETH is IERC20 {
    function deposit() external payable;
    function withdraw(uint256) external;
}

interface ISeries {
    function maturity() external view returns (uint256);
    function settled() external view returns (bool);
    function settle() external;
    function redeem(uint256 pAmount, uint256 nAmount) external;
    function P() external view returns (address);
    function N() external view returns (address);
}

interface IRouter {
    struct PoolKey {
        address currency0;
        address currency1;
        uint24 fee;
        int24 tickSpacing;
        address hooks;
    }
    function buyPWithToken(
        ISeries series,
        PoolKey calldata key,
        uint256 collateralAmount,
        uint256 minPOut,
        uint256 deadline
    ) external returns (uint256 pOut);
}

interface ISwapRouter {
    struct ExactInputSingleParams {
        address tokenIn;
        address tokenOut;
        uint24 fee;
        address recipient;
        uint256 deadline;
        uint256 amountIn;
        uint256 amountOutMinimum;
        uint160 sqrtPriceLimitX96;
    }
    function exactInputSingle(ExactInputSingleParams calldata params) external payable returns (uint256 amountOut);
}

abstract contract Base {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    address constant USDS = 0xdC035D45d973E3EC169d2276DDab16f1e407384F;
    address constant USDC = 0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48;
    address constant WETH = 0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2;
    address constant SERIES = 0x9799236cfe61625f14ddDbCee7f6Dd7de5d158d2;
    address constant P = 0xD2Bd918435F3DB43f6b04d5AF6831a6b2eAE4D71;
    address constant N = 0x518044329ECF82D3C0584E98E914Da1aa0dbb712;
    address constant ROUTER = 0x7E7F3dCF8a00A06e526e0a21e0f120e4273A3498;
    address constant SWAP_ROUTER = 0xE592427A0AEce92De3Edee1F18E0157C05861564;

    function _start() internal returns (address sender) {
        string memory pkStr = vm.envOr("PRIVATE_KEY", string(""));
        if (bytes(pkStr).length > 0) {
            uint256 pk = vm.parseUint(pkStr);
            sender = vm.addr(pk);
            vm.startBroadcast(pk);
        } else {
            sender = vm.envOr("SENDER", address(0x000000000000000000000000000000000000bEEF));
            vm.startBroadcast(sender);
        }
    }
}

/// @notice Phase 1 (before maturity 1798185600 = 2026-12-25 08:00:00 UTC):
/// approve USDS to OptionRouter and split 20 USDS, selling the 20 N into the mispriced v4 pool.
/// This is a NO-GO package (net ~$0.15 << $5 floor); guarded by submit.sh ACK_BELOW_5USD=yes.
contract SplitBuy is Base {
    function run() external {
        require(block.chainid == 1, "wrong chain");
        ISeries s = ISeries(SERIES);
        uint256 maturity = s.maturity();
        require(block.timestamp < maturity, "past maturity: TradingClosed");
        uint256 x = 20e18;
        address sender = _start();
        IERC20(USDS).approve(ROUTER, type(uint256).max);
        IRouter.PoolKey memory key = IRouter.PoolKey({
            currency0: N,
            currency1: P,
            fee: 10000,
            tickSpacing: 200,
            hooks: address(0)
        });
        uint256 pOut = IRouter(ROUTER).buyPWithToken(s, key, x, 0, maturity - 1);
        require(pOut > x, "no P gain");
        require(IERC20(P).balanceOf(sender) >= pOut, "P balance mismatch");
        vm.stopBroadcast();
    }
}

/// @notice Phase 2 (after maturity): permissionless settle if needed, then redeem all P (and any N).
contract SettleRedeem is Base {
    function run() external {
        require(block.chainid == 1, "wrong chain");
        ISeries s = ISeries(SERIES);
        require(block.timestamp >= s.maturity(), "not matured");
        address sender = _start();
        if (!s.settled()) {
            s.settle();
        }
        require(s.settled(), "not settled");
        uint256 pBal = IERC20(s.P()).balanceOf(sender);
        uint256 nBal = IERC20(s.N()).balanceOf(sender);
        require(pBal > 0 || nBal > 0, "nothing to redeem");
        s.redeem(pBal, nBal);
        vm.stopBroadcast();
    }
}

/// @notice Phase 3: realize USDS profit into native ETH via Uniswap V3 (USDS->USDC 0.3%, USDC->WETH 0.05%).
contract ExitSwap is Base {
    function run() external {
        require(block.chainid == 1, "wrong chain");
        address sender = _start();
        uint256 usdsBal = IERC20(USDS).balanceOf(sender);
        require(usdsBal > 0, "no USDS");
        IERC20(USDS).approve(SWAP_ROUTER, type(uint256).max);
        uint256 usdcOut = ISwapRouter(SWAP_ROUTER).exactInputSingle(
            ISwapRouter.ExactInputSingleParams({
                tokenIn: USDS,
                tokenOut: USDC,
                fee: 3000,
                recipient: sender,
                deadline: block.timestamp,
                amountIn: usdsBal,
                amountOutMinimum: 280_000, // 0.28 USDC floor (expected ~0.2933 USDC at pin)
                sqrtPriceLimitX96: 0
            })
        );
        require(usdcOut >= 280_000, "USDC slippage");
        IERC20(USDC).approve(SWAP_ROUTER, type(uint256).max);
        uint256 wethOut = ISwapRouter(SWAP_ROUTER).exactInputSingle(
            ISwapRouter.ExactInputSingleParams({
                tokenIn: USDC,
                tokenOut: WETH,
                fee: 500,
                recipient: sender,
                deadline: block.timestamp,
                amountIn: usdcOut,
                amountOutMinimum: 0.00018e18, // expected ~0.00019117 WETH at pin
                sqrtPriceLimitX96: 0
            })
        );
        require(wethOut >= 0.00018e18, "WETH slippage");
        IWETH(WETH).withdraw(IERC20(WETH).balanceOf(sender));
        vm.stopBroadcast();
    }
}
