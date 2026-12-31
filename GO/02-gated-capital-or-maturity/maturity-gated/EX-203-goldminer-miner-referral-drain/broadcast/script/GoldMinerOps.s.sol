// SPDX-License-Identifier: MIT
pragma solidity ^0.8.18;

// EX-203 GoldMiner (Sonic chain id 146) guarded execution script.
// Read-only / fork-simulated by default. Broadcasting requires run.sh --broadcast,
// CONFIRM_BROADCAST=YES and keys from env only (never stored in files).
// No public mempool relay exists on Sonic; see README.

interface Vm {
    function startBroadcast(uint256 privateKey) external;
    function startBroadcast() external;
    function stopBroadcast() external;
    function envUint(string calldata name) external view returns (uint256);
    function envString(string calldata name) external view returns (string memory);
    function envAddress(string calldata name) external view returns (address);
    function envOr(string calldata name, bool defaultValue) external view returns (bool);
    function envOr(string calldata name, string calldata defaultValue) external view returns (string memory);
    function envOr(string calldata name, uint256 defaultValue) external view returns (uint256);
    function addr(uint256 privateKey) external view returns (address);
    function createSelectFork(string calldata urlOrAlias, uint256 blockNumber) external returns (uint256);
    function prank(address msgSender) external;
    function startPrank(address msgSender) external;
    function stopPrank() external;
    function deal(address who, uint256 newBalance) external;
    function warp(uint256 newTimestamp) external;
}

interface IERC20 {
    function balanceOf(address who) external view returns (uint256);
    function approve(address spender, uint256 amount) external returns (bool);
    function transfer(address to, uint256 amount) external returns (bool);
}

interface IGoldMiner {
    function hatchGold(address ref) external;
    function sellGold() external;
    function buyGold(address ref) external payable;
    function getMyMiners(address adr) external view returns (uint256);
    function getMyGold(address adr) external view returns (uint256);
    function owner() external view returns (address);
}

interface IGoldMinerUSDC {
    function hatchGold(address ref) external;
    function sellGold() external;
    function buyGold(address ref, uint256 amount) external;
    function getMyMiners(address adr) external view returns (uint256);
    function getMyGold(address adr) external view returns (uint256);
    function owner() external view returns (address);
    function getUsdcBalance() external view returns (uint256);
}

contract GoldMinerOps {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    uint256 constant PIN = 84578222;
    address constant NATIVE_MINER = 0x112ab27F55B30619AFc9Db89bEf89990627DeCd5;
    address constant USDC_MINER_A = 0x463e7241a203D2e42c39F369BA13F7AE38C5C17c;
    address constant USDC_MINER_B = 0xbb140C0698F526d10FC7De31DCc4370E60C83F95;
    address constant USDC = 0x29219dd400f2Bf60E5a23d13Be72B486D4038894;
    address constant WHALE = 0x98A529e3488c2d44566881FEAB335B17B1c3b430;

    // Recommended 14-compound-day deposits (fork-proven at block 84578222)
    uint256 constant DEP_A = 134381;                 // 0.134381 USDC
    uint256 constant DEP_B = 8536;                   // 0.008536 USDC
    uint256 constant DEP_N = 61207780597148337;      // 0.061207780597148337 S

    uint256 constant EXPECTED_NATIVE = 3825486287321771063;
    uint256 constant EXPECTED_USDC_A = 8398868;
    uint256 constant EXPECTED_USDC_B = 550768;

    address constant ATK1 = address(0xA110000000000000000000000000000000000001);
    address constant ATK2 = address(0xA110000000000000000000000000000000000002);

    event log_named_uint(string key, uint256 val);
    event log_named_string(string key, string val);
    receive() external payable {}

    function _preflight() internal view {
        require(block.chainid == 146, "wrong chain: expected Sonic 146");
        require(keccak256(address(NATIVE_MINER).code) == 0x676047630689c122a17ecf46df537936d5cc1538b3c49b4428ad63d1fe24d803, "native miner code changed");
        require(keccak256(address(USDC_MINER_A).code) == 0x1fc53e595a50e5528111b1573845da14cb813210a6af869561647afde818724a, "USDC miner A code changed");
        require(keccak256(address(USDC_MINER_B).code) == 0x1fc53e595a50e5528111b1573845da14cb813210a6af869561647afde818724a, "USDC miner B code changed");
        require(IGoldMiner(NATIVE_MINER).owner() == 0x0a327C7C9DD7EA7a78914Bacb400149157839391, "owner changed");
    }

    function run() external {
        string memory rpc = vm.envString("RPC_URL");
        require(bytes(rpc).length > 0, "RPC_URL env required");
        string memory op = vm.envOr("OP", string("simulate"));
        bool dryRun = vm.envOr("DRY_RUN", true);
        _preflight();

        if (dryRun) {
            if (keccak256(bytes(op)) == keccak256(bytes("simulate"))) {
                _simulate(rpc);
            } else {
                emit log_named_string("mode", "DRY_RUN_PREFLIGHT_ONLY");
                emit log_named_string("op", op);
                emit log_named_uint("native_miner_balance", NATIVE_MINER.balance);
                emit log_named_uint("usdcA_balance", IERC20(USDC).balanceOf(USDC_MINER_A));
                emit log_named_uint("usdcB_balance", IERC20(USDC).balanceOf(USDC_MINER_B));
                emit log_named_string("note", "No transactions broadcast; set OP=simulate for full fork run.");
            }
            return;
        }

        // ---- BROADCAST PATH (only run via run.sh --broadcast with CONFIRM_BROADCAST=YES) ----
        if (keccak256(bytes(op)) == keccak256(bytes("referral_sell"))) {
            uint256 pkB = vm.envUint("REFERRAL_PRIVATE_KEY");
            vm.startBroadcast(pkB);
            IGoldMinerUSDC(USDC_MINER_A).sellGold();
            IGoldMinerUSDC(USDC_MINER_B).sellGold();
            IGoldMiner(NATIVE_MINER).sellGold();
            vm.stopBroadcast();
            return;
        }

        uint256 pkA = vm.envUint("PRIVATE_KEY");
        address ref = vm.envAddress("REFERRAL_ADDRESS");
        require(ref != address(0) && ref != vm.addr(pkA), "REFERRAL_ADDRESS must be a distinct second address");

        vm.startBroadcast(pkA);
        if (keccak256(bytes(op)) == keccak256(bytes("approve"))) {
            IERC20(USDC).approve(USDC_MINER_A, type(uint256).max);
            IERC20(USDC).approve(USDC_MINER_B, type(uint256).max);
        } else if (keccak256(bytes(op)) == keccak256(bytes("open"))) {
            IGoldMinerUSDC(USDC_MINER_A).buyGold(ref, DEP_A);
            IGoldMinerUSDC(USDC_MINER_B).buyGold(ref, DEP_B);
            IGoldMiner(NATIVE_MINER).buyGold{value: DEP_N}(ref);
        } else if (keccak256(bytes(op)) == keccak256(bytes("hatch"))) {
            IGoldMinerUSDC(USDC_MINER_A).hatchGold(ref);
            IGoldMinerUSDC(USDC_MINER_B).hatchGold(ref);
            IGoldMiner(NATIVE_MINER).hatchGold(ref);
        } else if (keccak256(bytes(op)) == keccak256(bytes("collect"))) {
            IGoldMinerUSDC(USDC_MINER_A).sellGold();
            IGoldMinerUSDC(USDC_MINER_B).sellGold();
            IGoldMiner(NATIVE_MINER).sellGold();
        } else {
            revert("unknown OP (approve|open|referral_sell|hatch|collect)");
        }
        vm.stopBroadcast();
    }

    function _simulate(string memory rpc) internal {
        vm.createSelectFork(rpc, PIN);
        require(NATIVE_MINER.balance == EXPECTED_NATIVE, "native pool differs at pin");
        require(IERC20(USDC).balanceOf(USDC_MINER_A) == EXPECTED_USDC_A, "USDC A differs at pin");
        require(IERC20(USDC).balanceOf(USDC_MINER_B) == EXPECTED_USDC_B, "USDC B differs at pin");

        vm.prank(WHALE);
        IERC20(USDC).transfer(ATK1, 3_000_000);
        vm.deal(ATK1, 3 ether);
        uint256 startUsdc = IERC20(USDC).balanceOf(ATK1) + IERC20(USDC).balanceOf(ATK2);
        uint256 startNative = ATK1.balance + ATK2.balance;

        vm.startPrank(ATK1);
        IERC20(USDC).approve(USDC_MINER_A, type(uint256).max);
        IERC20(USDC).approve(USDC_MINER_B, type(uint256).max);
        IGoldMinerUSDC(USDC_MINER_A).buyGold(ATK2, DEP_A);
        IGoldMinerUSDC(USDC_MINER_B).buyGold(ATK2, DEP_B);
        IGoldMiner(NATIVE_MINER).buyGold{value: DEP_N}(ATK2);
        vm.stopPrank();

        vm.startPrank(ATK2);
        IGoldMinerUSDC(USDC_MINER_A).sellGold();
        IGoldMinerUSDC(USDC_MINER_B).sellGold();
        IGoldMiner(NATIVE_MINER).sellGold();
        vm.stopPrank();

        for (uint256 d = 0; d < 14; d++) {
            vm.warp(block.timestamp + 1 days);
            vm.startPrank(ATK1);
            IGoldMinerUSDC(USDC_MINER_A).hatchGold(ATK2);
            IGoldMinerUSDC(USDC_MINER_B).hatchGold(ATK2);
            IGoldMiner(NATIVE_MINER).hatchGold(ATK2);
            vm.stopPrank();
            vm.startPrank(ATK2);
            IGoldMinerUSDC(USDC_MINER_A).sellGold();
            IGoldMinerUSDC(USDC_MINER_B).sellGold();
            IGoldMiner(NATIVE_MINER).sellGold();
            vm.stopPrank();
        }
        for (uint256 d = 0; d < 8; d++) {
            vm.warp(block.timestamp + 1 days);
            vm.startPrank(ATK1);
            IGoldMinerUSDC(USDC_MINER_A).sellGold();
            IGoldMinerUSDC(USDC_MINER_B).sellGold();
            IGoldMiner(NATIVE_MINER).sellGold();
            vm.stopPrank();
        }
        uint256 endUsdc = IERC20(USDC).balanceOf(ATK1) + IERC20(USDC).balanceOf(ATK2);
        uint256 endNative = ATK1.balance + ATK2.balance;
        emit log_named_uint("SIM_USDC_PROFIT_RAW", endUsdc - startUsdc);
        emit log_named_uint("SIM_NATIVE_PROFIT_WEI", endNative - startNative);
        emit log_named_string("mode", "DRY_RUN_SIMULATION_ONLY_NO_BROADCAST");
    }
}
