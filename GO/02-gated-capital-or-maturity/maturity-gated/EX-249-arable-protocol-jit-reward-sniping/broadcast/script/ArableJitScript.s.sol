// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import {ArableJit} from "../src/ArableJit.sol";

interface VmJ {
    function envOr(string calldata, string calldata) external returns (string memory);
    function envOr(string calldata, uint256) external returns (uint256);
    function envUint(string calldata) external returns (uint256);
    function envAddress(string calldata) external returns (address);
    function startBroadcast(uint256) external;
    function stopBroadcast() external;
}
interface IERC20JS { function balanceOf(address) external view returns (uint256); function approve(address,uint256) external returns (bool); }
interface IVestingJS { function paused() external view returns (bool); function startTime() external view returns (uint256); function totalAmount() external view returns (uint256); function startAmount() external view returns (uint256); function totalReleased() external view returns (uint256); function divider() external view returns (uint256); function numerator() external view returns (uint256); }
interface IFarmingJS { function paused() external view returns (bool); function getTotalDistributableRewards() external view returns (uint256); function totalAllocPoint() external view returns (uint256); }
interface IRootJS { function getReleasableAmount(address) external view returns (uint256); }

/// @notice EX-249 GO (maturity_gated) guarded script. DRY-RUN default PREFLIGHT (no key read, no tx).
///         Modes: PREFLIGHT | ATTACK | EXIT. Broadcast requires CONFIRM_BROADCAST =
///         YES_I_UNDERSTAND_EX249_GO_MATURITY_GATED and PRIVATE_KEY from env. Default plan:
///         80.229497670250896057 WAVAX, buyX=30.588736e18, swapU=4.758304e18, minRelease=200M ACRE,
///         minReward=15M ACRE (override via env EX249_*). Must approve helper for WAVAX if calling
///         attack() directly; script handles approve in ATTACK mode.
contract ArableJitScript {
    VmJ constant vm = VmJ(address(uint160(uint256(keccak256("hevm cheat code")))));
    event log_named_uint(string key, uint256 val);
    event log_named_address(string key, address val);
    event log_named_string(string key, string val);

    address constant ACRE = 0x00EE200Df31b869a321B10400Da10b561F3ee60d;
    address constant WAVAX = 0xB31f66AA3C1e785363F0875A1B74E27b85FD66c7;
    address constant FARMING = 0x598EBAC38cF211749b1277c9a34d217226A476Af;
    address constant VESTING = 0xad1cDD8Fd63d21B39967222c9169735A7f5656CB;
    address constant ROOT = 0x842C14962E09FeA54eC9E320a8beE90aD8B32316;

    uint256 constant DEFAULT_WAVAX = 80507823748442030080;
    uint256 constant DEFAULT_BUY_X = 30694852119070019584;
    uint256 constant DEFAULT_SWAP_U = 4774811146743015424;
    uint256 constant DEFAULT_MIN_RELEASE = 200_000_000 ether;
    uint256 constant DEFAULT_MIN_REWARD = 15_000_000 ether;

    function run() external {
        require(block.chainid == 43114, "chain != 43114");
        emit log_named_uint("chainid", block.chainid);
        emit log_named_uint("vesting.paused", IVestingJS(VESTING).paused() ? 1 : 0);
        emit log_named_uint("vesting.releasable_estimate", _releasableNow());
        emit log_named_uint("root.releasableFarming", IRootJS(ROOT).getReleasableAmount(FARMING));
        emit log_named_uint("farming.distributable", IFarmingJS(FARMING).getTotalDistributableRewards());
        emit log_named_uint("farming.paused", IFarmingJS(FARMING).paused() ? 1 : 0);
        emit log_named_uint("farming.totalAllocPoint", IFarmingJS(FARMING).totalAllocPoint());
        emit log_named_uint("ACRE.vestingBalance", IERC20JS(ACRE).balanceOf(VESTING));

        string memory mode = vm.envOr("EX249_MODE", string("PREFLIGHT"));
        if (keccak256(bytes(mode)) == keccak256(bytes("PREFLIGHT"))) {
            emit log_named_uint("plan.wavax_wei", vm.envOr("EX249_WAVAX_WEI", DEFAULT_WAVAX));
            emit log_named_uint("plan.buyX_wei", vm.envOr("EX249_BUY_X_WEI", DEFAULT_BUY_X));
            emit log_named_uint("plan.swapU_wei", vm.envOr("EX249_SWAP_U_WEI", DEFAULT_SWAP_U));
            emit log_named_string("note", "Dry-run preflight only. 14-day LP lock via TokenLocker; expected net ~$8.68 (range $8.68-$9.83 across quote snapshots; evidence/calculations.json).");
            return;
        }
        require(keccak256(bytes(mode)) == keccak256(bytes("ATTACK")) || keccak256(bytes(mode)) == keccak256(bytes("EXIT")), "mode");
        string memory confirm = vm.envOr("CONFIRM_BROADCAST", string(""));
        require(keccak256(bytes(confirm)) == keccak256(bytes("YES_I_UNDERSTAND_EX249_GO_MATURITY_GATED")), "confirm");
        uint256 pk = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(pk);
        if (keccak256(bytes(mode)) == keccak256(bytes("ATTACK"))) {
            require(!IVestingJS(VESTING).paused() && !IFarmingJS(FARMING).paused(), "paused");
            uint256 w = vm.envOr("EX249_WAVAX_WEI", DEFAULT_WAVAX);
            uint256 x = vm.envOr("EX249_BUY_X_WEI", DEFAULT_BUY_X);
            uint256 u = vm.envOr("EX249_SWAP_U_WEI", DEFAULT_SWAP_U);
            uint256 minRel = vm.envOr("EX249_MIN_RELEASE", DEFAULT_MIN_RELEASE);
            uint256 minRew = vm.envOr("EX249_MIN_REWARD", DEFAULT_MIN_REWARD);
            ArableJit h = new ArableJit();
            IERC20JS(WAVAX).approve(address(h), w);
            h.attack(w, x, u, minRel, minRew);
            emit log_named_address("arable_jit", address(h));
        } else {
            ArableJit h = ArableJit(payable(vm.envAddress("ARABLE_JIT")));
            h.exit();
            emit log_named_address("arable_jit", address(h));
        }
        vm.stopBroadcast();
    }

    function _releasableNow() internal view returns (uint256) {
        uint256 startTime = IVestingJS(VESTING).startTime();
        if (block.timestamp <= startTime) return 0;
        uint256 yearIndex = (block.timestamp - startTime) / 365 days;
        uint256 yearAmount = IVestingJS(VESTING).startAmount();
        uint256 pastYearsAmount;
        for (uint256 i = 0; i < yearIndex; i++) {
            pastYearsAmount += yearAmount;
            yearAmount = yearAmount * IVestingJS(VESTING).numerator() / IVestingJS(VESTING).divider();
        }
        uint256 totalAmount = IVestingJS(VESTING).totalAmount();
        if (pastYearsAmount + yearAmount > totalAmount) yearAmount = totalAmount - pastYearsAmount;
        uint256 currentYearAmount = yearAmount * (block.timestamp - yearIndex * 365 days - startTime) / 365 days;
        return pastYearsAmount + currentYearAmount - IVestingJS(VESTING).totalReleased();
    }
}
