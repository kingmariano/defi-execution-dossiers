// SPDX-License-Identifier: MIT
pragma solidity 0.8.19;
interface Vm {
    function createSelectFork(string calldata, uint256) external returns (uint256);
    function envString(string calldata) external view returns (string memory);
    function store(address, bytes32, bytes32) external;
    function prank(address) external;
}
interface IERC20 { function balanceOf(address) external view returns (uint256); function approve(address,uint256) external returns (bool); function transfer(address,uint256) external returns (bool); }
interface IV3Flash {
    function flash(address recipient, uint256 amount0, uint256 amount1, bytes calldata data) external;
    function fee() external view returns (uint24);
}
interface IGame {
    function placeBet(uint256, bytes8, uint256, bool) external returns (uint256);
    function executeBet(uint256, bytes calldata, bytes calldata) external payable;
    function cancelBet(uint256) external;
    function cancelBuffer() external view returns (uint24);
}
contract FlashloanProof {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant TOSHI = 0x8544FE9D190fD7EC52860abBf45088E81Ee24a8c;
    address constant V3A = 0x5F0a153A64fD734c111b770da11de2C385Ca8042;
    address constant GAME = 0x119C8F1a2A05304ba5A2C0507D3192A539000F94;
    uint256 constant PIN = 77062031;
    uint256 public expectedFee;
    event log_named_uint(string key, uint256 val);
    event log_named_bytes(string key, bytes val);
    function setUp() public {
        vm.createSelectFork(vm.envString("BASE_RPC"), PIN);
        vm.store(TOSHI, keccak256(abi.encode(address(this), uint256(0))), bytes32(uint256(20_000_000e18)));
    }
    function test_v3_flash_10M_fee() public {
        uint256 p0 = IERC20(TOSHI).balanceOf(V3A);
        emit log_named_uint("pool_toshi_before", p0);
        emit log_named_uint("fee_bps_tier", IV3Flash(V3A).fee());
        IV3Flash(V3A).flash(address(this), 0, 10_000_000e18, abi.encode(uint256(10_000_000e18)));
        emit log_named_uint("fee_paid_toshi", expectedFee);
        emit log_named_uint("pool_toshi_after", IERC20(TOSHI).balanceOf(V3A));
        require(IERC20(TOSHI).balanceOf(V3A) == p0 + expectedFee, "fee mismatch");
        require(expectedFee == 100_000e18, "1% fee mismatch");
    }
    function uniswapV3FlashCallback(uint256 fee0, uint256 fee1, bytes calldata data) external {
        require(msg.sender == V3A, "bad pool");
        uint256 amt = abi.decode(data,(uint256));
        expectedFee = fee1;
        require(fee0 == 0, "no weth fee");
        IERC20(TOSHI).transfer(msg.sender, amt + fee1);
    }
    function test_same_block_execute_and_cancel_revert() public {
        // fund attacker for placement
        vm.store(TOSHI, keccak256(abi.encode(address(0xA11CE), uint256(0))), bytes32(uint256(10_000_000e18)));
        vm.prank(address(0xA11CE)); IERC20(TOSHI).approve(GAME, type(uint256).max);
        vm.prank(address(0xA11CE)); uint256 b1 = IGame(GAME).placeBet(5_000_000e18, bytes8(0x4254435553440000), 60, true);
        vm.prank(address(0xA11CE)); IGame(GAME).placeBet(5_000_000e18, bytes8(0x4254435553440000), 60, false);
        vm.prank(address(0xA11CE));
        (bool okExec, bytes memory r1) = GAME.call(abi.encodeWithSelector(IGame.executeBet.selector, b1, hex"01", hex"02"));
        emit log_named_uint("same_block_execute_ok", okExec?1:0);
        emit log_named_bytes("same_block_execute_ret", r1);
        vm.prank(address(0xA11CE));
        (bool okCancel, bytes memory r2) = GAME.call(abi.encodeWithSelector(IGame.cancelBet.selector, b1));
        emit log_named_uint("same_block_cancel_ok", okCancel?1:0);
        emit log_named_bytes("same_block_cancel_ret", r2);
        require(!okExec && !okCancel, "same-block should revert");
    }
}
