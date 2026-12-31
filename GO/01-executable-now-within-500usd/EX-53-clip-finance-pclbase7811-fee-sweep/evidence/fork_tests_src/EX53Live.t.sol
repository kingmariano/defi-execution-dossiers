// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
import "forge-std/Test.sol";
import "../src/Clip.sol";

interface IPCL {
    function deposit(uint256) external;
    function depositPair(uint256,uint256,bool) external;
    function withdraw(uint256) external;
    function withdrawAll() external returns (uint256);
    function withdrawPair(uint256,bool,uint256,uint256) external returns (uint256,uint256,uint128);
    function balanceOf(address,uint256) external view returns (uint256);
    function totalTokens(address) external view returns (uint256);
    function totalSupply(uint256) external view returns (uint256);
    function compoundShareRate() external view returns (uint256);
    function liquidityHypervisor() external view returns (address);
    function getAllPendingReward() external view returns (uint256);
    function totalRewards() external view returns (uint256);
}
interface IHyp {
    function getTotalAmounts() external view returns (uint256,uint256,uint128);
    function totalSharesIssued() external view returns (uint256);
}
contract EX53Live is Test {
    uint256 constant PIN = 32957423;
    address constant ATK = address(0x1234567890AbcdEF1234567890aBcdef12345678);
    address constant USDC = 0x176211869cA2b568f2A7D4EE941E073a821EE1ff;
    address constant USDT = 0xA219439258ca9da29E9Cc4cE5596924745e12B93;
    address constant PCL = 0x7811D7B33747F854cf918b9b64Ee4531944467C0;
    address constant HYP = 0xEEea7dD3c998aFd9f298C041E4AA8A3c41b02A6C;
    address constant SIB = 0xb9741079a300Cb3B8f324CdDB847c0d1d273a05E;

    function setUp() public { vm.createSelectFork("https://rpc.linea.build", PIN); }

    function logState(string memory tag) internal {
        (uint256 t0,uint256 t1,)=IHyp(HYP).getTotalAmounts();
        emit log_named_string("ST", tag);
        emit log_named_uint("  hT0",t0); emit log_named_uint("  hT1",t1);
        emit log_named_uint("  hShares",IHyp(HYP).totalSharesIssued());
        emit log_named_uint("  pBal0",IERC20(USDC).balanceOf(PCL));
        emit log_named_uint("  pBal1",IERC20(USDT).balanceOf(PCL));
        emit log_named_uint("  pTS0",IPCL(PCL).totalSupply(0));
        emit log_named_uint("  pTS1",IPCL(PCL).totalSupply(1));
        emit log_named_uint("  rate",IPCL(PCL).compoundShareRate());
        emit log_named_uint("  pending",IPCL(PCL).getAllPendingReward());
        emit log_named_uint("  totalRewards",IPCL(PCL).totalRewards());
    }

    function test_Live_Minimal() public {
        uint256 D = 100_000;
        deal(USDC, ATK, D, false);
        vm.startPrank(ATK);
        IERC20(USDC).approve(PCL, type(uint256).max);
        uint256 g0=gasleft();
        IPCL(PCL).deposit(D);
        uint256 g1=gasleft();
        uint256 sh=IPCL(PCL).balanceOf(ATK,1);
        uint256 ret=IPCL(PCL).withdrawAll();
        uint256 g2=gasleft();
        uint256 fin=IERC20(USDC).balanceOf(ATK);
        vm.stopPrank();
        emit log_named_uint("deposit",D);
        emit log_named_uint("shares",sh);
        emit log_named_uint("finalUSDC",fin);
        emit log_named_int("profit",int256(fin)-int256(D));
        emit log_named_uint("gasDeposit",g0-g1);
        emit log_named_uint("gasWithdrawAll",g1-g2);
        emit log_named_uint("pclUSDT_after",IERC20(USDT).balanceOf(PCL));
        assertGt(fin,D,"minimal not profitable");
    }

    function test_Live_Pair5k() public {
        uint256 a0=5000e6; uint256 a1=5000e6;
        deal(USDC,ATK,a0,false); deal(USDT,ATK,a1,false);
        vm.startPrank(ATK);
        IERC20(USDC).approve(PCL,type(uint256).max);
        IERC20(USDT).approve(PCL,type(uint256).max);
        IPCL(PCL).depositPair(a0,a1,true);
        uint256 sh=IPCL(PCL).balanceOf(ATK,1);
        IPCL(PCL).withdrawPair(sh-1,true,0,0);
        IPCL(PCL).withdrawAll();
        uint256 u=IERC20(USDC).balanceOf(ATK);
        uint256 t=IERC20(USDT).balanceOf(ATK);
        vm.stopPrank();
        emit log_named_uint("shares",sh);
        emit log_named_uint("finalUSDC",u);
        emit log_named_uint("finalUSDT",t);
        emit log_named_int("profitUnit",int256(u+t)-int256(a0+a1));
        emit log_named_uint("pclUSDC",IERC20(USDC).balanceOf(PCL));
        emit log_named_uint("pclUSDT",IERC20(USDT).balanceOf(PCL));
    }

    function runSingle(uint256 D) internal returns (int256 delta, uint256 sh) {
        uint256 snap=vm.snapshotState();
        deal(USDC,ATK,D,false);
        vm.startPrank(ATK);
        IERC20(USDC).approve(PCL,type(uint256).max);
        (bool ok,)=PCL.call(abi.encodeWithSignature("deposit(uint256)",D));
        if (ok) {
            sh=IPCL(PCL).balanceOf(ATK,1);
            (bool ok2,)=PCL.call(abi.encodeWithSignature("withdrawAll()"));
            uint256 fin=IERC20(USDC).balanceOf(ATK);
            delta=int256(fin)-int256(D);
            if(!ok2) delta=-999999999;
        } else { delta=-888888888; }
        vm.stopPrank();
        vm.revertToState(snap);
    }
    function test_OptimizeSingle() public {
        uint256[14] memory ds=[uint256(1e2),1e3,1e4,1e5,5e5,1e6,5e6,1e7,5e7,1e8,2e8,3e8,3.1e8,3.2e8];
        for(uint i;i<ds.length;i++){
            (int256 d,uint256 sh)=runSingle(ds[i]);
            emit log_named_uint("D",ds[i]);
            emit log_named_uint("  sh",sh);
            emit log_named_int("  delta",d);
        }
    }

    function runPair(uint256 a0,uint256 a1) internal returns (int256 delta) {
        uint256 snap=vm.snapshotState();
        deal(USDC,ATK,a0,false); deal(USDT,ATK,a1,false);
        vm.startPrank(ATK);
        IERC20(USDC).approve(PCL,type(uint256).max); IERC20(USDT).approve(PCL,type(uint256).max);
        (bool ok,)=PCL.call(abi.encodeWithSignature("depositPair(uint256,uint256,bool)",a0,a1,true));
        if(ok){
            uint256 sh=IPCL(PCL).balanceOf(ATK,1);
            if(sh>1) PCL.call(abi.encodeWithSignature("withdrawPair(uint256,bool,uint256,uint256)",sh-1,true,0,0));
            PCL.call(abi.encodeWithSignature("withdrawAll()"));
            uint256 u=IERC20(USDC).balanceOf(ATK); uint256 t=IERC20(USDT).balanceOf(ATK);
            delta=int256(u+t)-int256(a0+a1);
        } else { delta=-888888888; }
        vm.stopPrank();
        vm.revertToState(snap);
    }
    function test_OptimizePair() public {
        uint256[8] memory xs=[uint256(1e8),1e9,5e9,1e10,5e10,1e11,5e11,1e12];
        for(uint i;i<xs.length;i++){
            int256 d=runPair(xs[i],xs[i]);
            emit log_named_uint("X",xs[i]);
            emit log_named_int("  delta",d);
        }
        // asymmetric probes
        emit log_named_int("asym_100_5000", runPair(100e6,5000e6));
        emit log_named_int("asym_5000_100", runPair(5000e6,100e6));
        emit log_named_int("asym_0_5000", runPair(0,5000e6));
        emit log_named_int("asym_5000_0", runPair(5000e6,0));
        emit log_named_int("asym_1000_10000", runPair(1000e6,10000e6));
        emit log_named_int("asym_10000_1000", runPair(10000e6,1000e6));
    }

    function test_NegZeroShares() public {
        uint256 snap=vm.snapshotState();
        vm.startPrank(ATK);
        (bool ok0, bytes memory r0)=PCL.call(abi.encodeWithSignature("withdrawAll()"));
        uint256 u0=IERC20(USDC).balanceOf(ATK); uint256 t0=IERC20(USDT).balanceOf(ATK);
        vm.stopPrank();
        emit log_named_uint("zeroShares_withdrawAll_ok",ok0?1:0);
        emit log_named_bytes("zeroShares_ret",r0);
        emit log_named_uint("zeroShares_usdcOut",u0);
        emit log_named_uint("zeroShares_usdtOut",t0);
        emit log_named_uint("pclUSDT_after_zeroCall",IERC20(USDT).balanceOf(PCL));
        vm.revertToState(snap);
    }
    function test_NegSibling() public {
        uint256 snap=vm.snapshotState();
        deal(USDC,ATK,100e6,false);
        vm.startPrank(ATK);
        IERC20(USDC).approve(SIB,type(uint256).max);
        (bool oks,)=SIB.call(abi.encodeWithSignature("deposit(uint256)",100e6));
        if(oks) SIB.call(abi.encodeWithSignature("withdrawAll()"));
        uint256 fS=IERC20(USDC).balanceOf(ATK);
        vm.stopPrank();
        emit log_named_uint("sibling_deposit_ok",oks?1:0);
        emit log_named_int("sibling_delta",int256(fS)-int256(100e6));
        vm.revertToState(snap);
    }
    function test_NegRepeat() public {
        uint256 snap=vm.snapshotState();
        deal(USDC,ATK,100_000,false);
        vm.startPrank(ATK);
        IERC20(USDC).approve(PCL,type(uint256).max);
        IPCL(PCL).deposit(100_000);
        IPCL(PCL).withdrawAll();
        uint256 after1=IERC20(USDC).balanceOf(ATK);
        (bool okr,)=PCL.call(abi.encodeWithSignature("withdrawAll()"));
        uint256 after2=IERC20(USDC).balanceOf(ATK);
        vm.stopPrank();
        emit log_named_uint("repeat_ok",okr?1:0);
        emit log_named_uint("after1",after1);
        emit log_named_uint("after2",after2);
        vm.revertToState(snap);
    }
    function test_NegFrontRun() public {
        uint256 snap=vm.snapshotState();
        address victim=address(0xBEEF);
        deal(USDC,victim,100_000,false);
        vm.startPrank(victim);
        IERC20(USDC).approve(PCL,type(uint256).max);
        IPCL(PCL).deposit(100_000);
        vm.stopPrank();
        uint256 pclUsdtAfterDep=IERC20(USDT).balanceOf(PCL);
        address thief=address(0xCAFE);
        vm.prank(thief);
        (bool okf,)=PCL.call(abi.encodeWithSignature("withdrawAll()"));
        uint256 thiefUsdc=IERC20(USDC).balanceOf(thief);
        uint256 thiefUsdt=IERC20(USDT).balanceOf(thief);
        emit log_named_uint("pclUSDT_after_victim_deposit",pclUsdtAfterDep);
        emit log_named_uint("zeroShare_thief_ok",okf?1:0);
        emit log_named_uint("thief_usdc",thiefUsdc);
        emit log_named_uint("thief_usdt",thiefUsdt);
        vm.revertToState(snap);
    }
    function test_StateSnapshot() public {
        logState("pinned");
        emit log_named_uint("USDC_PCL",IERC20(USDC).balanceOf(PCL));
        emit log_named_uint("USDT_PCL",IERC20(USDT).balanceOf(PCL));
        emit log_named_uint("USDC_HYP",IERC20(USDC).balanceOf(HYP));
        emit log_named_uint("USDT_HYP",IERC20(USDT).balanceOf(HYP));
    }
}
