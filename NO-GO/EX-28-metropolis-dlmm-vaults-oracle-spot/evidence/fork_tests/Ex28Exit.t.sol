// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;
interface Vm { function createSelectFork(string calldata, uint256) external returns (uint256); function prank(address) external; function snapshotState() external returns (uint256); function revertToState(uint256) external returns (bool); }
interface IERC20 { function balanceOf(address) external view returns (uint256); function transfer(address,uint256) external returns (bool); }
interface ILBPair { function swap(bool,address) external returns (bytes32); function getTokenX() external view returns(address); function getTokenY() external view returns(address); function getActiveId() external view returns(uint24); }
contract Ex28Exit {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant USSD = 0x000000000eCcFf26B795F73fb0A70d48da657fEf;
    address constant USDC = 0x29219dd400f2Bf60E5a23d13Be72B486D4038894;
    address constant PAIR = 0x12F1CaCDA05242ccfe4c7139a46b8545bD2b2537;
    address constant USSD_H1 = 0x26c5899d8Cf2c948e828caEeB7EC299935997B92;
    address constant USSD_H2 = 0xeaD4f665D24055bBAE840ac652fFa15702927494;
    address constant USDC_H = 0x324963c267C354c7660Ce8CA3F5f167E05649970; // wS/USDC pool
    event log_named_uint(string key, uint256 val);
    function setUp() public { vm.createSelectFork("https://sonic-rpc.publicnode.com", 84435990); }
    function _getUSSD(uint256 amt) internal {
        uint256 b1 = IERC20(USSD).balanceOf(USSD_H1);
        uint256 t1 = amt < b1 ? amt : b1;
        vm.prank(USSD_H1); IERC20(USSD).transfer(address(this), t1);
        if (t1 < amt) { vm.prank(USSD_H2); IERC20(USSD).transfer(address(this), amt-t1); }
    }
    function _getUSDC(uint256 amt) internal {
        vm.prank(USDC_H); IERC20(USDC).transfer(address(this), amt);
    }
    function test_sell_ussd_for_usdc() public {
        uint256[4] memory amts = [uint256(5500e18), 6000e18, 6500e18, 7000e18];
        for (uint256 i=0;i<amts.length;i++) {
            uint256 snap = vm.snapshotState();
            _getUSSD(amts[i]);
            IERC20(USSD).transfer(PAIR, amts[i]);
            uint256 beforeUsdc = IERC20(USDC).balanceOf(address(this));
            ILBPair(PAIR).swap(true, address(this));
            uint256 got = IERC20(USDC).balanceOf(address(this)) - beforeUsdc;
            emit log_named_uint("sell_ussd_in_1e18", amts[i]);
            emit log_named_uint("usdc_out_1e6", got);
            vm.revertToState(snap);
        }
    }
    function test_buy_ussd_with_usdc() public {
        uint256[4] memory amts = [uint256(6000e6), 7000e6, 8000e6, 10000e6];
        for (uint256 i=0;i<amts.length;i++) {
            uint256 snap = vm.snapshotState();
            _getUSDC(amts[i]);
            IERC20(USDC).transfer(PAIR, amts[i]);
            uint256 beforeUssd = IERC20(USSD).balanceOf(address(this));
            ILBPair(PAIR).swap(false, address(this));
            uint256 got = IERC20(USSD).balanceOf(address(this)) - beforeUssd;
            emit log_named_uint("buy_usdc_in_1e6", amts[i]);
            emit log_named_uint("ussd_out_1e18", got);
            vm.revertToState(snap);
        }
    }
}
