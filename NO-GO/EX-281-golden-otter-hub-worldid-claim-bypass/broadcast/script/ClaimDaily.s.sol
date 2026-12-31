// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface Vm {
    function envUint(string calldata) external view returns (uint256);
    function envOr(string calldata, string calldata) external view returns (string memory);
    function addr(uint256) external view returns (address);
    function deal(address, uint256) external;
    function startBroadcast(uint256) external;
    function stopBroadcast() external;
}
interface IERC20V {
    function balanceOf(address) external view returns (uint256);
    function totalSupply() external view returns (uint256);
}

/// @notice Guarded broadcast script for EX-281 (Golden Otter Hub daily BOTR claim bypass).
///         NO-GO economically: one claim mints 1 BOTR (~$1.85e-6) while gas+L1 costs ~$0.00030.
///         Provided for audit/reproducibility only. Dry-run default; broadcast requires CONFIRM_BROADCAST=YES.
contract ClaimDaily {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant DAILY = 0xE970563e587fD975E38260df145EedA0fFa3341B;
    address constant BOTR = 0x00471C596755C5EB197a3e43683534b4858C2c0f;
    bytes32 constant DAILY_CODEHASH = 0x28AeA5Ba422A783819E3F59C1a7dFD5137f33C46b549117bd861c2c21ed4fd35;

    event log_named_string(string key, string val);
    event log_named_uint(string key, uint256 val);
    event log_named_address(string key, address val);

    function run() external {
        bool confirmed = keccak256(bytes(vm.envOr("CONFIRM_BROADCAST", string("")))) == keccak256(bytes("YES"));
        uint256 pk = 1;
        if (confirmed) pk = vm.envUint("PRIVATE_KEY");
        address sender = vm.addr(pk);
        require(block.chainid == 480, "World Chain chainId 480 required");
        require(DAILY.codehash == DAILY_CODEHASH, "DAILY codehash changed");
        uint256[8] memory proof;
        bytes memory cd = abi.encodeWithSelector(bytes4(0x752d7b7c), uint256(1), uint256(2), proof, bytes(""));
        if (!confirmed) {
            vm.deal(sender, 1 ether);
            emit log_named_string("mode", "DRY-RUN local script execution; no broadcast");
        } else {
            emit log_named_string("mode", "BROADCAST with CONFIRM_BROADCAST=YES (NO-GO economics; 1 BOTR = ~$1.85e-6 vs gas ~$0.00030)");
        }
        emit log_named_uint("chainid", block.chainid);
        emit log_named_address("sender", sender);
        emit log_named_uint("BOTR supply before", IERC20V(BOTR).totalSupply());
        emit log_named_uint("BOTR balance before", IERC20V(BOTR).balanceOf(sender));
        vm.startBroadcast(pk);
        (bool ok, bytes memory ret) = DAILY.call(cd);
        require(ok, string(ret));
        vm.stopBroadcast();
        emit log_named_uint("BOTR supply after", IERC20V(BOTR).totalSupply());
        emit log_named_uint("BOTR balance after", IERC20V(BOTR).balanceOf(sender));
    }
}
