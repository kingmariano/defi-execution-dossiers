// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

interface Vm {
    function envOr(string calldata name, uint256 defaultValue) external returns (uint256);
    function envOr(string calldata name, string calldata defaultValue) external returns (string memory);
    function envOr(string calldata name, address defaultValue) external returns (address);
    function addr(uint256 privateKey) external returns (address);
    function startBroadcast(uint256 privateKey) external;
    function stopBroadcast() external;
}

interface IHoldRouter {
    function owner() external view returns (address);
    function feeReceiver() external view returns (address);
    function permit2() external view returns (address);
    function swapTargets(address) external view returns (bool);
    function fillQuoteEthToToken(
        address buyToken,
        address target,
        bytes calldata swapCallData,
        uint256 partnerData,
        address partnerFeeReceiver
    ) external payable;
}

/// @notice Reproduction demo for EX-223 (NO-GO). Dry-run by default; no tx is sent unless both
/// CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX223_NO_GO and PRIVATE_KEY are set in env.
contract HoldstationZeroFeeDemo {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant LOG = 0x000000000000000000636F6e736F6c652e6c6f67;

    address constant ROUTER = 0x43222f934eA5c593a060A6D46772FDbDC2E2cFF0;
    address constant IMPL = 0x7f0D3344645e36B6bE213ABC658e5502C800c0A2;
    address constant OWNER = 0xD77982DFA1Cb0fC3e22e2d353dbE0e9B4f1d60D9;
    address constant FEE_RECEIVER = 0x23e84CFd390c73Db75F56EfdD5a83155dD9b4e23;
    address constant PERMIT2 = 0x000000000022D473030F116dDEE9F6B43aC78BA3;
    address constant WETH = 0x4200000000000000000000000000000000000006;
    bytes32 constant CONFIRM_HASH = keccak256("YES_I_UNDERSTAND_EX223_NO_GO");

    function _log(string memory s) internal view {
        (bool ok, ) = LOG.staticcall(abi.encodeWithSignature("log(string)", s));
        ok;
    }

    function run() external {
        require(block.chainid == 480, "ABORT: wrong chain id (want World Chain 480)");
        require(ROUTER.code.length == 806, "ABORT: proxy code size changed");
        require(IMPL.code.length == 10002, "ABORT: impl code size changed");
        require(IHoldRouter(ROUTER).owner() == OWNER, "ABORT: owner changed");
        require(IHoldRouter(ROUTER).feeReceiver() == FEE_RECEIVER, "ABORT: feeReceiver changed");
        require(IHoldRouter(ROUTER).permit2() == PERMIT2, "ABORT: Permit2 changed");
        require(IHoldRouter(ROUTER).swapTargets(WETH), "ABORT: WETH not allowlisted");

        string memory confirm = vm.envOr("CONFIRM_BROADCAST", string(""));
        uint256 pk = vm.envOr("PRIVATE_KEY", uint256(0));
        bool armed = keccak256(bytes(confirm)) == CONFIRM_HASH && pk != 0;
        if (!armed) {
            _log("DRY_RUN: preflight OK (World Chain 480, proxy 806B, impl 10002B, owner/feeReceiver/Permit2 unchanged). VERDICT NO-GO.");
            _log("Set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX223_NO_GO and PRIVATE_KEY only to broadcast demo.");
            return;
        }

        uint256 amount = vm.envOr("DEMO_AMOUNT_WEI", uint256(0.001 ether));
        require(amount > 0, "ABORT: zero amount");

        // fillQuoteEthToToken with fee=0 (low 240 bits of partnerData = 0) and zero partner receiver.
        vm.startBroadcast(pk);
        IHoldRouter(ROUTER).fillQuoteEthToToken{value: amount}(
            WETH, WETH, abi.encodeWithSignature("deposit()"), 0, address(0)
        );
        vm.stopBroadcast();
        _log("BROADCASTED demo: Holdstation fillQuoteEthToToken zero fee (NO-GO; demo only)");
    }
}
