// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "../src/AeroSandwich.sol";

interface VmS {
    function startBroadcast(uint256 privateKey) external;
    function stopBroadcast() external;
    function envOr(string calldata name, uint256 defaultValue) external view returns (uint256);
    function envOr(string calldata name, address defaultValue) external view returns (address);
    function envString(string calldata name) external view returns (string memory);
    function addr(uint256 privateKey) external returns (address);
}
interface IERC20Script {
    function approve(address spender, uint256 amount) external returns (bool);
}
interface IAeroSandwichScript {
    function frontRunWithFunding(uint256 cbIn, uint256 minEurcOut) external;
    function backRun(uint256 minCbOut) external returns (uint256);
    function sweep(address token) external;
}

/// @notice EX-63 guarded broadcast script for Base Aero keeper sandwich.
/// Default DRY_RUN=1 prints nothing on-chain and performs no tx. Broadcast requires
/// PRIVATE_KEY and STEP=deploy|front|back|sweep; run.sh enforces chain-id, codehash,
/// eligibility and explicit NO-GO acknowledgements.
contract EX63Sandwich {
    VmS constant vm = VmS(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant CBBTC = 0xcbB7C0000aB88B473b1f5aFd9ef808440eed33Bf;

    event StepPlanned(uint256 step, address helper, uint256 amount, string rpc);

    function run() external {
        bool dryRun = vm.envOr("DRY_RUN", uint256(1)) != 0;
        uint256 step = vm.envOr("STEP_CODE", uint256(0)); // 1=deploy 2=front 3=back 4=sweep
        address helper = vm.envOr("HELPER_ADDRESS", address(0));
        uint256 amount = vm.envOr("CBBTC_IN", uint256(16500000));
        uint256 minOut = vm.envOr("MIN_OUT", uint256(0));
        string memory rpc = vm.envString("RPC_URL");
        emit StepPlanned(step, helper, amount, rpc);

        if (dryRun) {
            return;
        }
        uint256 pk = vm.envOr("PRIVATE_KEY", uint256(0));
        require(pk != 0, "PRIVATE_KEY required");
        vm.startBroadcast(pk);
        if (step == 1) {
            new AeroSandwich();
        } else if (step == 2) {
            require(helper != address(0), "HELPER_ADDRESS");
            require(IERC20Script(CBBTC).approve(helper, amount), "approve");
            IAeroSandwichScript(helper).frontRunWithFunding(amount, minOut);
        } else if (step == 3) {
            require(helper != address(0), "HELPER_ADDRESS");
            IAeroSandwichScript(helper).backRun(minOut);
        } else if (step == 4) {
            require(helper != address(0), "HELPER_ADDRESS");
            IAeroSandwichScript(helper).sweep(CBBTC);
        } else {
            revert("STEP_CODE 1..4");
        }
        vm.stopBroadcast();
    }
}
