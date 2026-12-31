// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {EcsdBatchDrain} from "../src/EcsdBatchDrain.sol";

interface Vm {
    function envUint(string calldata name) external view returns (uint256);
    function addr(uint256 privateKey) external view returns (address);
    function startBroadcast(uint256 privateKey) external;
    function stopBroadcast() external;
}

interface IERC20View {
    function totalSupply() external view returns (uint256);
}

interface IDjedView {
    function stableCoin() external view returns (address);
    function reserveCoin() external view returns (address);
    function rcInitialPrice() external view returns (uint256);
    function fee() external view returns (uint256);
    function treasuryFee() external view returns (uint256);
    function thresholdSupplySC() external view returns (uint256);
}

/// @notice Guarded Foundry script for EX-95 Ethereum Classic Stable Dollar legacy deployments.
/// @dev Chain: Ethereum Classic mainnet, chain id 61. Reads PRIVATE_KEY and RPC_URL from env.
///      Deploying EcsdBatchDrain executes the whole six-contract drain atomically in the
///      constructor and returns seed + profit to the broadcaster. Dry-run without --broadcast.
contract Drain {
    Vm internal constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    address internal constant D1 = 0x621e39a1A4e64f6C3279e55d6EAc97B7Ee8A37b5;
    address internal constant D2 = 0xC45C9E450a1Cbe0A9EF675A8d1a0aDd454E5e6FD;
    address internal constant D3 = 0x0699c23A6CAB375DA8368702372f5EC005371Ee0;
    address internal constant D4 = 0x5F510FBB62F4c5b9edcA9fD86cF47eF43207ed6A;
    address internal constant D5 = 0x44336c9E7376293fACe767Dc8E85910BeE71C792;
    address internal constant D6 = 0x847CceD1eF8Dde95FaB8Eb11B281aAA23Dd014D6;
    uint256 internal constant SEED_TOTAL = 0.006 ether;

    function _checkDjed(address d, uint256 expFee, uint256 expTfee) internal view {
        require(d.code.length > 0, "TARGET_NO_CODE");
        IDjedView j = IDjedView(d);
        require(
            IERC20View(j.stableCoin()).totalSupply() == 0,
            "STABLE_SUPPLY_NOT_ZERO"
        );
        require(
            IERC20View(j.reserveCoin()).totalSupply() == 0,
            "RESERVE_SUPPLY_NOT_ZERO"
        );
        require(j.rcInitialPrice() >= 1e18, "UNEXPECTED_RC_INITIAL_PRICE");
        require(j.fee() == expFee, "FEE_CHANGED");
        require(j.treasuryFee() > 0 && j.treasuryFee() <= expTfee, "TREASURY_FEE_CHANGED");
        require(j.thresholdSupplySC() > 0, "THRESHOLD_CHANGED");
    }

    function run() external {
        require(block.chainid == 61, "WRONG_CHAIN_ID_EXPECT_61");

        uint256 pk = vm.envUint("PRIVATE_KEY");
        address sender = vm.addr(pk);
        require(sender != address(0), "ZERO_SENDER");

        // Live-state invariants from the pinned analysis; any change aborts before broadcast.
        _checkDjed(D1, 12_500e18, 2_500e18);
        _checkDjed(D2, 12_500e18, 2_500e18);
        _checkDjed(D3, 15_000e18, 2_500e18);
        _checkDjed(D4, 15_000e18, 2_500e18);
        _checkDjed(D5, 15_000e18, 2_500e18);
        _checkDjed(D6, 15_000e18, 2_500e18);

        require(
            D1.balance + D2.balance + D3.balance + D4.balance + D5.balance + D6.balance >
                2.9 ether,
            "LEGACY_RESERVES_BELOW_FLOOR_OR_DRAINED"
        );
        require(D1.balance > 0.003 ether, "D1_RESERVE_LOW");
        require(D2.balance > 0.012 ether, "D2_RESERVE_LOW");
        require(D3.balance > 0.99 ether && D4.balance > 0.99 ether && D5.balance > 0.99 ether, "D345_RESERVE_LOW");
        require(D6.balance > 0.015 ether, "D6_RESERVE_LOW");
        require(sender.balance >= 0.02 ether, "SENDER_LOW_ETC_FUND_WITH_AT_LEAST_0.03_ETC");

        vm.startBroadcast(pk);
        new EcsdBatchDrain{value: SEED_TOTAL}();
        vm.stopBroadcast();
    }
}
