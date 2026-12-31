// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import "forge-std/console2.sol";

interface IERC20 {
    function transfer(address to, uint256 amount) external returns (bool);
    function approve(address spender, uint256 amount) external returns (bool);
    function balanceOf(address) external view returns (uint256);
}
interface ICT is IERC20 {
    function deposit(uint256 assets, address receiver) external returns (uint256);
    function totalAssets() external view returns (uint256);
    function assetsOf(address owner) external view returns (uint256);
    function maxWithdraw(address owner) external view returns (uint256);
}
interface IPool {
    function isSafeMode() external view returns (uint8);
    function numberOfLegs(address user) external view returns (uint256);
    function riskEngine() external view returns (address);
    function dispatch(
        uint256[] calldata positionIdList,
        uint256[] calldata finalPositionIdList,
        uint128[] calldata positionSizes,
        int24[3][] calldata tickAndSpreadLimits,
        bool usePremiaAsCollateral,
        uint256 builderCode
    ) external;
    function dispatchFrom(
        uint256[] calldata positionIdListFrom,
        address account,
        uint256[] calldata positionIdListTo,
        uint256[] calldata positionIdListToFinal,
        uint256 usePremiaAsCollateral
    ) external payable;
}
interface IBeacon { function implementation() external view returns (address); }

contract LivePanopticTest is Test {
    IPool constant POOL = IPool(0x00000000000011a63e9aDe4C4983F3Da97D2ca9D);
    ICT constant CT0 = ICT(0xc8aA087fD264E23c007a121d0d56ecBd1D284E05);
    ICT constant CT1 = ICT(0x2970437595F3DC16983c2c5818aF6A9B59565B2d);
    IERC20 constant USDC = IERC20(0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48);
    IERC20 constant WETH = IERC20(0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2);
    address constant USER_C08 = 0xC08465295a2194C7C3Ce81fb7021E7E766dC3d89;
    address constant ATTACKER = address(0xBEEF);
    address constant HIST_ATTACKER = 0x5714e9f17EA7660450F03F241574ef6D05940163;
    address constant IMPL = 0x000000000000fb2D57fc55f94a69cFfD01d13268;
    address constant BEACON = 0x000000000000B0EDEAEEEB30dD448DD4afdB9BAB;
    uint256 constant PINNED = 26682350;

    function setUp() public {
        vm.createSelectFork("https://ethereum-rpc.publicnode.com", PINNED);
    }

    function _ids() internal pure returns (uint256[] memory ids) {
        ids = new uint256[](5);
        ids[0] = 5085942914058979791499283186397;
        ids[1] = 5085942914169660255941540496093;
        ids[2] = 5085942914317234208531216909021;
        ids[3] = 15340513109168697365051261661;
        ids[4] = 15340522572348407178051240669;
    }
    function _sizes() internal pure returns (uint128[] memory sizes) {
        sizes = new uint128[](5);
        sizes[0] = 25000000;
        sizes[1] = 15000000;
        sizes[2] = 16667;
        sizes[3] = 2400000000;
        sizes[4] = 650000000000000000;
    }

    function test_live_state() public view {
        console2.log("block", block.number);
        console2.log("safeMode", POOL.isSafeMode());
        console2.log("CT0 totalAssets", CT0.totalAssets());
        console2.log("CT1 totalAssets", CT1.totalAssets());
        console2.log("legs C084", POOL.numberOfLegs(USER_C08));
        console2.log("legs D4E2", POOL.numberOfLegs(0xD4e2c720A760049cc4151bcf61e3A9348Db9Cd92));
        console2.log("legs 236D", POOL.numberOfLegs(0x236d0558f06cd60780b232d4Ec4c92d2cb7e4D18));
        console2.log("legs historical attacker", POOL.numberOfLegs(HIST_ATTACKER));
        console2.log("beacon impl", IBeacon(BEACON).implementation());
        require(POOL.isSafeMode() == 3, "not locked");
        require(IBeacon(BEACON).implementation() == IMPL, "impl changed");
        require(CT0.totalAssets() == 85152725254, "CT0 changed");
        require(CT1.totalAssets() == 72067422697775154380, "CT1 changed");
    }

    function test_attacker_cannot_mint() public {
        uint256[] memory ids = new uint256[](1);
        ids[0] = _ids()[0]; // valid tokenId for this pool
        uint128[] memory sizes = new uint128[](1);
        sizes[0] = 1;
        int24[3][] memory limits = new int24[3][](1);
        limits[0][0] = -800000; limits[0][1] = 800000; limits[0][2] = 0;
        vm.prank(ATTACKER);
        (bool ok, bytes memory ret) = address(POOL).call(abi.encodeWithSignature(
            "dispatch(uint256[],uint256[],uint128[],int24[3][],bool,uint256)",
            ids, ids, sizes, limits, true, 0));
        console2.log("mint call ok?", ok);
        console2.logBytes(ret);
        require(!ok, "fresh attacker minted under lock");
        require(keccak256(ret) == keccak256(abi.encodeWithSignature("StaleOracle()")), "unexpected revert");
    }

    function test_attacker_cannot_settle_victim_via_dispatch() public {
        uint256[] memory ids = _ids();
        uint128[] memory sizes = _sizes();
        int24[3][] memory limits = new int24[3][](5);
        for (uint i = 0; i < 5; i++) { limits[i][0] = -800000; limits[i][1] = 800000; limits[i][2] = 0; }
        vm.prank(ATTACKER);
        (bool ok, bytes memory ret) = address(POOL).call(abi.encodeWithSignature(
            "dispatch(uint256[],uint256[],uint128[],int24[3][],bool,uint256)",
            ids, ids, sizes, limits, true, 0));
        console2.log("attacker settle victim ok?", ok);
        console2.logBytes(ret);
        require(!ok, "attacker settled victim position");
        require(keccak256(ret) == keccak256(abi.encodeWithSignature("StaleOracle()")), "unexpected revert");
    }

    function test_owner_settle_under_lock_measures_premium_delta() public {
        // fund C084 via storage slot discovery (fork simulation setup only)
        for (uint256 sl = 0; sl < 80; sl++) {
            bytes32 h = keccak256(abi.encode(USER_C08, sl));
            vm.store(address(USDC), h, bytes32(uint256(1000000000e6)));
            if (USDC.balanceOf(USER_C08) >= 1000000000e6) break;
        }
        for (uint256 sl = 0; sl < 20; sl++) {
            bytes32 h = keccak256(abi.encode(USER_C08, sl));
            vm.store(address(WETH), h, bytes32(uint256(1000e18)));
            if (WETH.balanceOf(USER_C08) >= 1000e18) break;
        }
        vm.startPrank(USER_C08);
        USDC.approve(address(CT0), type(uint256).max);
        WETH.approve(address(CT1), type(uint256).max);
        CT0.deposit(1000000000e6, USER_C08);
        CT1.deposit(1000e18, USER_C08);
        uint256 a0 = CT0.assetsOf(USER_C08);
        uint256 a1 = CT1.assetsOf(USER_C08);
        console2.log("C084 assets before settle", a0, a1);
        uint256[] memory ids = _ids();
        uint128[] memory sizes = _sizes();
        int24[3][] memory limits = new int24[3][](5);
        for (uint i = 0; i < 5; i++) { limits[i][0] = -800000; limits[i][1] = 800000; limits[i][2] = 0; }
        POOL.dispatch(ids, ids, sizes, limits, true, 0);
        uint256 a0b = CT0.assetsOf(USER_C08);
        uint256 a1b = CT1.assetsOf(USER_C08);
        console2.log("C084 assets after settle", a0b, a1b);
        console2.log("delta0", int256(a0b) - int256(a0));
        console2.log("delta1", int256(a1b) - int256(a1));
        vm.stopPrank();
        require(POOL.numberOfLegs(USER_C08) == 5, "legs changed");
    }

    function test_attacker_dispatchFrom_cannot_credit_attacker() public {
        uint256[] memory ids = _ids();
        uint256[] memory empty = new uint256[](0);
        uint256[] memory emptyFinal = new uint256[](0);
        vm.prank(ATTACKER);
        (bool ok, bytes memory ret) = address(POOL).call(abi.encodeWithSignature(
            "dispatchFrom(uint256[],address,uint256[],uint256[],uint256)",
            empty, USER_C08, ids, ids, 0));
        console2.log("attacker dispatchFrom ok?", ok);
        console2.logBytes(ret);
        console2.log("attacker CT0 assets", CT0.assetsOf(ATTACKER));
        console2.log("attacker CT1 assets", CT1.assetsOf(ATTACKER));
        require(CT0.assetsOf(ATTACKER) == 0 && CT1.assetsOf(ATTACKER) == 0, "attacker got assets");
    }

    function test_fresh_attacker_has_no_collateral_or_position() public view {
        require(CT0.assetsOf(ATTACKER) == 0, "CT0 nonzero");
        require(CT1.assetsOf(ATTACKER) == 0, "CT1 nonzero");
        require(POOL.numberOfLegs(ATTACKER) == 0, "legs nonzero");
        require(CT0.maxWithdraw(ATTACKER) == 0, "withdraw nonzero");
        require(POOL.numberOfLegs(HIST_ATTACKER) == 0, "hist legs nonzero");
    }
}
