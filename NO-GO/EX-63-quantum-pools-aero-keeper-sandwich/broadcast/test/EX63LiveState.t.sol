// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

interface Vm63 {
    function prank(address sender) external;
    function expectRevert(bytes4 selector) external;
}
interface IERC20T {
    function balanceOf(address) external view returns (uint256);
}
interface ICLPoolT {
    function slot0() external view returns (uint160 sqrtPriceX96, int24 tick, uint16 a, uint16 b, uint16 c, bool unlocked);
    function liquidity() external view returns (uint128);
}
interface INPMT {
    function positions(uint256 tokenId)
        external
        view
        returns (
            uint96 nonce, address operator, address token0, address token1, int24 tickSpacing,
            int24 tickLower, int24 tickUpper, uint128 liquidity, uint256 feeGrowthInside0LastX128,
            uint256 feeGrowthInside1LastX128, uint128 tokensOwed0, uint128 tokensOwed1
        );
}
interface IVaultT {
    struct RebalanceParams { uint256 a; uint256 b; uint256 c; uint256 d; uint256 deadline; }
    function executeKeeperAction(uint256 tokenId, uint8 action, RebalanceParams calldata rp) external returns (uint256);
    function paused() external view returns (bool);
    function totalActivePositions() external view returns (uint256);
    function allTokenIds() external view returns (uint256[] memory);
    function strategies(uint256) external view returns (int24, uint32, uint40, bool, bool, uint8, uint16, bool, bool, bool);
    function authorizedKeepers(address) external view returns (bool);
}
error NotTracking();
error NotOutOfRange();
error NotKeeper();

contract EX63LiveTest {
    Vm63 constant vm = Vm63(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant VAULT = 0xeBdfa133432bC0321ed1073Fe776F4701956E0e7;
    address constant POOL = 0xCc8C6092fB6Aeddad8D55B95655A91c6c4CDC90C;
    address constant NPM = 0x4857DB576eE0e45F10525eC59527BfD10beeC60b;
    address constant KEEPER = 0x9606c0315c55bF94Df0fd48419323c2FC45bd24F;
    address constant CBBTC = 0xcbB7C0000aB88B473b1f5aFd9ef808440eed33Bf;
    uint256 constant TID = 8476370;
    uint256 constant FUTURE_DEADLINE = 2000000000;

    function test_live_state_pinned() public {
        require(VAULT.code.length == 24416, "vault code size");
        require(VAULT.codehash == 0x03851f6b526438d055ca62fbddfb4b772d3af40800fec14fe795635b5d038a9c, "vault codehash");
        require(IVaultT(VAULT).paused() == false, "paused");
        require(IVaultT(VAULT).totalActivePositions() == 1, "active count");
        uint256[] memory ids = IVaultT(VAULT).allTokenIds();
        require(ids.length == 1 && ids[0] == TID, "token id");
        (uint160 sqrtP, int24 tick,,,, bool unlocked) = ICLPoolT(POOL).slot0();
        unlocked; sqrtP;
        (,,,,, int24 lower, int24 upper,,,,,) = INPMT(NPM).positions(TID);
        (int24 rw, uint32 delay, uint40 oorSince, bool autoSnuggle, bool autoCompound, uint8 feeMode, uint16 compoundBps, bool armed, bool armedAbove, bool feeModeSet) = IVaultT(VAULT).strategies(TID);
        rw; delay; autoSnuggle; autoCompound; feeMode; compoundBps; armed; armedAbove; feeModeSet;
        require(tick >= lower && tick < upper, "position NOT in range at pin");
        require(oorSince == 0, "outOfRangeSince not zero");
        require(IVaultT(VAULT).authorizedKeepers(KEEPER), "keeper not authorized");
    }

    function test_keeper_action2_reverts_NotTracking() public {
        vm.prank(KEEPER);
        vm.expectRevert(NotTracking.selector);
        IVaultT(VAULT).executeKeeperAction(TID, 2, IVaultT.RebalanceParams(0, 0, 0, 0, FUTURE_DEADLINE));
    }

    function test_keeper_action1_reverts_NotOutOfRange() public {
        vm.prank(KEEPER);
        vm.expectRevert(NotOutOfRange.selector);
        IVaultT(VAULT).executeKeeperAction(TID, 1, IVaultT.RebalanceParams(0, 0, 0, 0, FUTURE_DEADLINE));
    }

    function test_attacker_action2_reverts_NotKeeper() public {
        vm.prank(address(0x000000000000000000000000000000000000dEaD));
        vm.expectRevert(NotKeeper.selector);
        IVaultT(VAULT).executeKeeperAction(TID, 2, IVaultT.RebalanceParams(0, 0, 0, 0, FUTURE_DEADLINE));
    }
}
