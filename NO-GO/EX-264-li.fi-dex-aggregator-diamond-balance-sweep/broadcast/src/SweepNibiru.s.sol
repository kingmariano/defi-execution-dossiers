// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

// Standalone Foundry script: sweeps the pre-existing native NIBI balance of the
// LI.FI LiFiDiamond on Nibiru (chainId 6900) via GenericSwapFacetV3.
// No forge-std dependency. Reads PRIVATE_KEY from env only for broadcast;
// dry-run uses a dummy key so no secret is required for simulation.

interface Vm {
    function envUint(string calldata name) external view returns (uint256);
    function envOr(string calldata name, uint256 defaultValue) external view returns (uint256);
    function addr(uint256 privateKey) external view returns (address);
    function startBroadcast(uint256 privateKey) external;
    function stopBroadcast() external;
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
    function swapTokensMultipleV3ERC20ToNative(
        bytes32 _transactionId,
        string calldata _integrator,
        string calldata _referrer,
        address payable _receiver,
        uint256 _minAmountOut,
        SwapData[] calldata _swapData
    ) external;
}

contract SweepNibiru {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant DIAMOND = 0x926c22Dc753E543Cf9CaB75CeEB46ecf865d006a;
    address constant FEE_FORWARDER = 0xC8023EBcD005A572F0Ac3abB4bE7B86Ae5eF209F;
    uint256 constant NIBIRU_CHAIN_ID = 6900;

    event Swept(uint256 diamondBalanceBefore, uint256 diamondBalanceAfter, address receiver);

    function run() external {
        require(block.chainid == NIBIRU_CHAIN_ID, "wrong chain: expected Nibiru 6900");
        require(DIAMOND.code.length == 5176, "diamond bytecode size changed");
        require(FEE_FORWARDER.code.length == 4390, "fee forwarder bytecode size changed");
        uint256 before = DIAMOND.balance;
        require(before > 0, "diamond holds no native balance");

        uint256 pk = vm.envOr("PRIVATE_KEY", uint256(1));
        address receiver = vm.addr(pk);
        IFeeForwarder.FeeDistribution[] memory empty = new IFeeForwarder.FeeDistribution[](0);
        SwapData[] memory swaps = new SwapData[](1);
        swaps[0] = SwapData({
            callTo: FEE_FORWARDER,
            approveTo: FEE_FORWARDER,
            sendingAssetId: address(0),
            receivingAssetId: address(0),
            fromAmount: 0,
            callData: abi.encodeCall(IFeeForwarder.forwardNativeFees, (empty)),
            requiresDeposit: false
        });

        vm.startBroadcast(pk);
        ILiFiDiamond(DIAMOND).swapTokensMultipleV3ERC20ToNative(
            bytes32(0), "group21", "group21", payable(receiver), 0, swaps
        );
        vm.stopBroadcast();

        emit Swept(before, DIAMOND.balance, receiver);
        require(DIAMOND.balance < before, "diamond balance did not decrease");
    }
}
