// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface Vm {
    function envOr(string calldata name, uint256 defaultValue) external returns (uint256);
    function envOr(string calldata name, string calldata defaultValue) external returns (string memory);
    function envOr(string calldata name, address defaultValue) external returns (address);
    function addr(uint256 privateKey) external returns (address);
    function startBroadcast(uint256 privateKey) external;
    function stopBroadcast() external;
}

struct FeeParams {
    uint16 feeBps;
    bool feeFromInput;
    address treasury;
    address referrer;
    uint16 referrerShareBps;
    uint256 quotedOutNet;
    uint16 surplusShareBps;
}

interface IHelmRouter {
    function minFeeBps() external view returns (uint16);
    function treasury() external view returns (address);
    function MAX_FEE_BPS() external view returns (uint16);
    function version() external pure returns (string memory);
    function swapExactInput(
        address tokenIn,
        address tokenOut,
        uint256 amountIn,
        uint256 minAmountOutNet,
        address target,
        bytes calldata data,
        address recipient,
        FeeParams calldata fee
    ) external payable returns (uint256 amountOutNet);
}

interface ISwapRouter02 {
    struct ExactInputSingleParams {
        address tokenIn;
        address tokenOut;
        uint24 fee;
        address recipient;
        uint256 amountIn;
        uint256 amountOutMinimum;
        uint160 sqrtPriceLimitX96;
    }
    function exactInputSingle(ExactInputSingleParams calldata params) external payable returns (uint256 amountOut);
}

/// @notice Reproduction demo for EX-222 (NO-GO). Dry-run by default; no transaction is sent
/// unless CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX222_NO_GO and PRIVATE_KEY are both set in env.
contract HelmFeeBypassDemo {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant LOG = 0x000000000000000000636F6e736F6c652e6c6f67;

    address constant NATIVE = 0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE;
    address constant USDC = 0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913;
    address constant WETH = 0x4200000000000000000000000000000000000006;
    address constant ROUTER = 0xB8da0dc565232632281738Bc0237409673D91487;
    address constant SWAP_ROUTER = 0x2626664c2603336E57B271c5C0b26F421741e481;
    address constant TREASURY = 0xF0932924BFefb6405823D27fc1E53AF0986Ef237;
    bytes32 constant CONFIRM_HASH = keccak256("YES_I_UNDERSTAND_EX222_NO_GO");

    function _log(string memory s) internal view {
        (bool ok, ) = LOG.staticcall(abi.encodeWithSignature("log(string)", s));
        ok;
    }

    function run() external {
        require(block.chainid == 8453, "ABORT: wrong chain id (want Base 8453)");
        require(ROUTER.code.length == 18736, "ABORT: router bytecode size changed");
        require(IHelmRouter(ROUTER).minFeeBps() == 3, "ABORT: minFeeBps != 3");
        require(IHelmRouter(ROUTER).MAX_FEE_BPS() == 100, "ABORT: MAX_FEE_BPS != 100");
        require(IHelmRouter(ROUTER).treasury() == TREASURY, "ABORT: treasury changed");

        string memory confirm = vm.envOr("CONFIRM_BROADCAST", string(""));
        uint256 pk = vm.envOr("PRIVATE_KEY", uint256(0));
        bool armed = keccak256(bytes(confirm)) == CONFIRM_HASH && pk != 0;
        if (!armed) {
            _log("DRY_RUN: preflight OK (Base 8453, v1.6 minFeeBps=3, treasury fixed). VERDICT NO-GO.");
            _log("Set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX222_NO_GO and PRIVATE_KEY only to broadcast demo.");
            return;
        }

        uint256 amountIn = vm.envOr("DEMO_AMOUNT_WEI", uint256(0.001 ether));
        require(amountIn > 3_333, "ABORT: amount too small, 3 bps rounds to zero");
        uint256 inputFee = (amountIn * 3) / 10_000;
        require(inputFee > 0, "ABORT: FeeRoundsToZero");
        uint256 swapAmount = amountIn - inputFee;

        address recipient = vm.envOr("RECIPIENT", address(0));
        if (recipient == address(0)) recipient = vm.addr(pk);

        bytes memory swapData = abi.encodeCall(
            ISwapRouter02.exactInputSingle,
            (
                ISwapRouter02.ExactInputSingleParams({
                    tokenIn: WETH,
                    tokenOut: USDC,
                    fee: 500,
                    recipient: ROUTER,
                    amountIn: swapAmount,
                    amountOutMinimum: 0,
                    sqrtPriceLimitX96: 0
                })
            )
        );
        FeeParams memory fp = FeeParams({
            feeBps: 3,
            feeFromInput: true,
            treasury: TREASURY,
            referrer: address(0),
            referrerShareBps: 0,
            quotedOutNet: 0,
            surplusShareBps: 0
        });

        vm.startBroadcast(pk);
        uint256 out = IHelmRouter(ROUTER).swapExactInput{value: amountIn}(
            NATIVE, USDC, amountIn, 0, SWAP_ROUTER, swapData, recipient, fp
        );
        vm.stopBroadcast();
        require(out > 0, "swap returned zero USDC");
        _log("BROADCASTED demo: v1.6 feeBps=3 swap native ETH -> USDC (NO-GO; demo only)");
    }
}
