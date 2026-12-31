// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface Vm115 {
    function startBroadcast(uint256 privateKey) external;
    function stopBroadcast() external;
    function envUint(string calldata name) external returns (uint256);
    function envString(string calldata name) external returns (string memory);
    function addr(uint256 privateKey) external returns (address);
}

interface IWorker115 {
    function owner() external view returns (address);
    function operator() external view returns (address);
    function paused() external view returns (bool);
    function tick() external view returns (int24);
    function setReinvestorOk(address[] calldata users, bool ok) external;
    function setRebalanceeOk(address[] calldata users, bool ok) external;
    function reinvest() external;
    function rebalance(int24 lowerTick, int24 upperTick, uint256 minAmount) external;
}

/// @title EX-115 OpenWorld Farm guarded execution script (NO-GO: below $5 threshold)
/// @notice Reads PRIVATE_KEY from env only; RPC URL is supplied by forge CLI env RPC_URL.
///         Default WORKER_SET=optimized reinvests only the 8 positive-net workers; rebalance is net negative.
contract OpenWorldReinvest {
    Vm115 constant vm = Vm115(address(uint160(uint256(keccak256("hevm cheat code")))));
    uint256 constant CHAIN_ID = 42161;

    address[16] internal WORKERS = [
        0x7f9c4dE69F41653466c155B0E5E730CB8D5c351d,
        0x7b4Eb4C51b7EEc8dEAFB26B76339e8Ea6a475D7C,
        0xd9d2A9434b3662dDba99358032D11ddfB6d77900,
        0x4eD4648BE9e163e81c43631549E2c6AbaF7076c4,
        0xcE4AaFFe10d92c94778a05eC76d48711cF8Be675,
        0xF1Ac8507bFD7992f2Ac2A72550BBB15B30E34FCB,
        0xcF7D782C0d5e0f41a7CB058DF7124416517d7764,
        0x2dA7ecb1796eb73649aB5eb11a3B448ca9A01cBc,
        0x00006F4A02526529f1b6582536919DA903255731,
        0x570c80Fb5b05D658093489B4f72161dE171837ec,
        0x6A69485FaF5f0f15A8Cfa0ED9D8E68498100992e,
        0x75F8c2c7E47DC23439BAe98941D855796cD1f9DB,
        0x629bFc81d8f5f56cB068ed707cde27f91aE30Be8,
        0x4614D575E0249C2E1e5aCb93Bfa11963A1a54b06,
        0x01E413E4b4a0F676aeB05358f7c1a3974d3dF6CE,
        0x234a755721bEc49D1C3DE9E89b667F6eFEed4916
    ];
    uint256[8] internal OPT_IDS = [0, 1, 2, 3, 4, 5, 11, 12];

    event Claimed(uint256 indexed workerIndex, address indexed worker, address indexed caller, bool didRebalance);

    function run() external {
        require(block.chainid == CHAIN_ID, "wrong chain: require Arbitrum One 42161");
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address caller = vm.addr(pk);
        string memory set = vm.envString("WORKER_SET");
        bool includeRebalance = keccak256(bytes(vm.envString("INCLUDE_REBALANCE"))) == keccak256(bytes("1"));

        vm.startBroadcast(pk);
        if (keccak256(bytes(set)) == keccak256(bytes("all"))) {
            for (uint256 k = 0; k < 16; k++) _claim(k, WORKERS[k], caller, includeRebalance);
        } else {
            for (uint256 i = 0; i < 8; i++) {
                uint256 k = OPT_IDS[i];
                _claim(k, WORKERS[k], caller, includeRebalance);
            }
        }
        vm.stopBroadcast();
    }

    function _claim(uint256 k, address w, address caller, bool includeRebalance) internal {
        IWorker115 worker = IWorker115(w);
        require(worker.owner() != caller && worker.operator() != caller, "caller unexpectedly privileged");
        require(!worker.paused(), "worker paused");
        address[] memory a = new address[](1);
        a[0] = caller;
        worker.setReinvestorOk(a, true);
        worker.reinvest();
        if (includeRebalance) {
            int24 t = worker.tick();
            worker.setRebalanceeOk(a, true);
            worker.rebalance(t - 100, t + 100, 0);
        }
        emit Claimed(k, w, caller, includeRebalance);
    }
}
