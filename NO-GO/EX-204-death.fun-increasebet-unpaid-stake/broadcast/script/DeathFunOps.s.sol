// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

// EX-204 death.fun (Abstract chain id 2741) guarded audit script.
// FINDING IS NO-GO: proxy residual is 0.0000624 ETH (<$0.10), server signer is gone,
// historical signature deadline expired (SignatureExpired). Script is preflight-only by default.
// Broadcasting requires run.sh --broadcast + CONFIRM_BROADCAST=YES + OVERRIDE_NOGO=YES + env key.
// Keys from env only; never stored in files.

interface Vm {
    function startBroadcast(uint256 privateKey) external;
    function stopBroadcast() external;
    function envUint(string calldata name) external view returns (uint256);
    function envString(string calldata name) external view returns (string memory);
    function envBytes(string calldata name) external view returns (bytes memory);
    function envAddress(string calldata name) external view returns (address);
    function envOr(string calldata name, bool defaultValue) external view returns (bool);
    function envOr(string calldata name, string calldata defaultValue) external view returns (string memory);
    function envOr(string calldata name, uint256 defaultValue) external view returns (uint256);
    function addr(uint256 privateKey) external view returns (address);
}

interface IDeathFun {
    function increaseBet(uint256 gameId, uint256 amount, uint256 deadline, bytes calldata sig) external payable;
}

contract DeathFunOps {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    address constant PROXY = 0x27EDd16eE56958fddCBA08947f12C43DDeC2B20C;
    address constant IMPL = 0x2c133230CFca00b9bf78c46DAe03A97019D96551;
    bytes32 constant PROXY_HASH = 0x0b824fbd6e8d2aa9428e36782745c4341feedaaa2a10d9079d068f93190f747c;
    bytes32 constant IMPL_HASH = 0x776249852c643b542a05cb578cdcd5a7df214d43baafff84962354c8790c7a88;
    uint256 constant PIN_DUST_WEI = 62423266286571;

    event log_named_uint(string key, uint256 val);
    event log_named_string(string key, string val);
    event log_named_bytes32(string key, bytes32 val);
    receive() external payable {}

    function run() external {
        string memory rpc = vm.envString("RPC_URL");
        require(bytes(rpc).length > 0, "RPC_URL env required");
        string memory op = vm.envOr("OP", string("preflight"));
        bool dryRun = vm.envOr("DRY_RUN", true);

        require(block.chainid == 2741, "wrong chain: expected Abstract 2741");
        require(keccak256(PROXY.code) == PROXY_HASH, "proxy code hash changed");
        require(keccak256(IMPL.code) == IMPL_HASH, "implementation code hash changed");

        uint256 bal = PROXY.balance;
        emit log_named_uint("proxy_balance_wei", bal);
        emit log_named_bytes32("proxy_codehash", keccak256(PROXY.code));
        emit log_named_bytes32("impl_codehash", keccak256(IMPL.code));
        emit log_named_string("status", "NO-GO: residual dust (<$0.10) + off-chain server signature gate; historical sig expired");
        emit log_named_uint("pin_dust_wei_reference", PIN_DUST_WEI);

        if (dryRun || keccak256(bytes(op)) == keccak256(bytes("preflight"))) {
            emit log_named_string("mode", "DRY_RUN_PREFLIGHT_ONLY_NO_BROADCAST");
            return;
        }

        require(vm.envOr("OVERRIDE_NOGO", false), "NO-GO: set OVERRIDE_NOGO=true only for audited reproduction; residual < $5 and no signer");
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address sender = vm.addr(pk);
        emit log_named_string("broadcast_sender", "derived-from-env");

        if (keccak256(bytes(op)) == keccak256(bytes("increaseBet"))) {
            uint256 gameId = vm.envUint("GAME_ID");
            uint256 amount = vm.envUint("AMOUNT");
            uint256 deadline = vm.envUint("DEADLINE");
            bytes memory sig = vm.envBytes("SIG");
            uint256 value = vm.envOr("VALUE_WEI", uint256(0));
            vm.startBroadcast(pk);
            IDeathFun(PROXY).increaseBet{value: value}(gameId, amount, deadline, sig);
            vm.stopBroadcast();
            emit log_named_string("broadcast_sent_by", "env key");
            sender;
        } else {
            revert("unknown OP: only preflight or increaseBet exists in this NO-GO audit package");
        }
    }
}
