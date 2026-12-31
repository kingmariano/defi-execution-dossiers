// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

// Optional standalone Foundry script for ERC20 residual dust sweeps using the
// multiple-ERC20 path (requiresDeposit=false). Set TARGET_DIAMOND, TARGET_TOKEN
// and TARGET_FEE_FORWARDER env vars for the chosen chain. Dry-run default.

interface Vm {
    function envUint(string calldata name) external view returns (uint256);
    function envOr(string calldata name, uint256 defaultValue) external view returns (uint256);
    function envAddress(string calldata name) external view returns (address);
    function envString(string calldata name) external view returns (string calldata);
    function addr(uint256 privateKey) external view returns (address);
    function startBroadcast(uint256 privateKey) external;
    function stopBroadcast() external;
}

interface IERC20 {
    function balanceOf(address) external view returns (uint256);
}

interface IFeeForwarder {
    struct FeeDistribution { address recipient; uint256 amount; }
    function forwardNativeFees(FeeDistribution[] calldata distributions) external payable;
}

struct SwapData {
    address callTo;
    address approveTo;
    address sendingAssetId;
    address receivingAssetId;
    uint256 fromAmount;
    bytes callData;
    bool requiresDeposit;
}

interface ILiFiDiamond {
    function swapTokensMultipleV3ERC20ToERC20(
        bytes32 _transactionId,
        string calldata _integrator,
        string calldata _referrer,
        address payable _receiver,
        uint256 _minAmountOut,
        SwapData[] calldata _swapData
    ) external;
}

contract SweepERC20 {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    function run() external {
        address diamond = vm.envAddress("TARGET_DIAMOND");
        address token = vm.envAddress("TARGET_TOKEN");
        address feeForwarder = vm.envAddress("TARGET_FEE_FORWARDER");
        string memory chainTag = vm.envString("TARGET_TAG");
        require(diamond.code.length > 0 && token.code.length > 0 && feeForwarder.code.length > 0, "missing code");
        uint256 before = IERC20(token).balanceOf(diamond);
        require(before > 0, "no token dust on diamond");

        uint256 pk = vm.envOr("PRIVATE_KEY", uint256(1));
        address receiver = vm.addr(pk);
        IFeeForwarder.FeeDistribution[] memory empty = new IFeeForwarder.FeeDistribution[](0);
        SwapData[] memory swaps = new SwapData[](1);
        swaps[0] = SwapData({
            callTo: feeForwarder,
            approveTo: feeForwarder,
            sendingAssetId: token,
            receivingAssetId: token,
            fromAmount: 0,
            callData: abi.encodeCall(IFeeForwarder.forwardNativeFees, (empty)),
            requiresDeposit: false
        });
        vm.startBroadcast(pk);
        ILiFiDiamond(diamond).swapTokensMultipleV3ERC20ToERC20(
            bytes32(0), "group21", chainTag, payable(receiver), 0, swaps
        );
        vm.stopBroadcast();
        require(IERC20(token).balanceOf(diamond) < before, "token dust not reduced");
    }
}
