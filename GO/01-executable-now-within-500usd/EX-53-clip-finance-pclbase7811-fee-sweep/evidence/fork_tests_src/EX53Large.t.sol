// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
import "forge-std/Test.sol";
interface IERC20g { function balanceOf(address) external view returns(uint256); function approve(address,uint256) external returns(bool); }
interface IPCLg {
    function depositPair(uint256,uint256,bool) external;
    function withdrawAll() external returns (uint256);
    function withdrawPair(uint256,bool,uint256,uint256) external returns (uint256,uint256);
    function balanceOf(address,uint256) external view returns (uint256);
}
contract EX53Large is Test {
    address constant ATK=address(0x1234567890AbcdEF1234567890aBcdef12345678);
    address constant USDC=0x176211869cA2b568f2A7D4EE941E073a821EE1ff;
    address constant USDT=0xA219439258ca9da29E9Cc4cE5596924745e12B93;
    address constant PCL=0x7811D7B33747F854cf918b9b64Ee4531944467C0;
    function setUp() public { vm.createSelectFork("https://rpc.linea.build", 32957423); }
    function runPair(uint256 a0,uint256 a1) internal returns (int256 delta) {
        uint256 snap=vm.snapshotState();
        deal(USDC,ATK,a0,false); deal(USDT,ATK,a1,false);
        vm.startPrank(ATK);
        IERC20g(USDC).approve(PCL,type(uint256).max); IERC20g(USDT).approve(PCL,type(uint256).max);
        (bool ok,)=PCL.call(abi.encodeWithSignature("depositPair(uint256,uint256,bool)",a0,a1,true));
        if(ok){
            uint256 sh=IPCLg(PCL).balanceOf(ATK,1);
            if(sh>1) PCL.call(abi.encodeWithSignature("withdrawPair(uint256,bool,uint256,uint256)",sh-1,true,0,0));
            PCL.call(abi.encodeWithSignature("withdrawAll()"));
            uint256 u=IERC20g(USDC).balanceOf(ATK); uint256 t=IERC20g(USDT).balanceOf(ATK);
            delta=int256(u+t)-int256(a0+a1);
        } else { delta=-888888888; }
        vm.stopPrank(); vm.revertToState(snap);
    }
    function test_LargerGrid() public {
        uint256[8] memory ps=[uint256(500e6),700e6,1000e6,1500e6,2000e6,3000e6,5000e6,10000e6];
        for(uint i;i<ps.length;i++){
            uint256 a0=ps[i]/45;
            uint256 a1=ps[i]-a0;
            int256 d=runPair(a0,a1);
            emit log_named_uint("P",ps[i]); emit log_named_int("  delta",d);
        }
    }
}
