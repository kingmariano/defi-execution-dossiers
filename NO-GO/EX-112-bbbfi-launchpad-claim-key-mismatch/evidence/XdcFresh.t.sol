// SPDX-License-Identifier: MIT
pragma solidity ^0.8.23;
import {Test, console2} from "forge-std/Test.sol";
interface IERC20 { function balanceOf(address) external view returns(uint256); function transfer(address,uint256) external returns(bool); }
interface IUniV2Pair { function getReserves() external view returns(uint112,uint112,uint32); function token0() external view returns(address); function token1() external view returns(address); function swap(uint256,uint256,address,bytes calldata) external; }
interface IPump {
    struct DropToken { uint256 index; address token; string name; string symbol; uint256 deployFee; address deployer; uint256 snapshotId; uint256 maxXdc; uint256 removed; uint256 xdcAmount; uint256 createTime; uint256 dropAmt; string imageUrl; string description; string website; string telegram; string twitter; }
    function claim(uint256,address) external;
    function claimed(address,uint256) external view returns(bool);
    function getClaimAmt(uint256,address) external view returns(uint256,uint256,uint256,uint256);
    function getDropToken(uint256) external view returns(DropToken memory);
    function getDropTokenLength() external view returns(uint256);
}
contract XdcActor {
    function claimLoop(address pump, uint256 index, address account, uint256 n) external { for(uint256 i=0;i<n;i++) IPump(pump).claim(index,account); }
    function swapTokenForWeth(address token,address pairAddr,uint256 amountIn) external returns(uint256 out) {
        IUniV2Pair p=IUniV2Pair(pairAddr); (uint112 r0,uint112 r1,)=p.getReserves(); bool t0=p.token0()==token;
        (uint112 rIn,uint112 rOut)=t0?(r0,r1):(r1,r0); uint256 a=amountIn*997;
        out=(a*uint256(rOut))/(uint256(rIn)*1000+a);
        require(IERC20(token).transfer(pairAddr,amountIn));
        if(t0) p.swap(0,out,address(this),""); else p.swap(out,0,address(this),"");
    }
    receive() external payable {}
}
contract XdcFreshTest is Test {
    address constant PUMP=0x2E24BFdE1EEDa0F1EA3E57Ba7Ff10ac6516ab5Ec;
    address constant SHIFU=0x8a731E5cED8B35E9106630989D98Cc08C5BB9768;
    address constant SHIFU_PAIR=0x70C0d7A6493C4510039932EC28A5a3934B65BeCA;
    address constant BTST=0x63549246B9893850d3cED4050B8242796d725018;
    address constant BTST_PAIR=0x36882f8fB918e4Fc98153bec7e323A4a8032c322;
    address constant V_SHIFU=0x4A559132f7105fF9DA5dD199cEc6Ed9402F2B358;
    address constant FOUND=0x2475Dcd4Fe333bE814Ef7C8f8CE8A1E9B5FcDEA0;
    address constant FB_PUMP=0x3ff5ed2b7352d57790cbfE312C80cC5f97Daf103;
    address constant FB_TOKEN=0x4998AaE2d70f4e9288089EaD8062D1B67CbB9cd8;
    address constant FB_PAIR=0x34569eD49F8e1995ad119321aaabA01154cA74f2;
    XdcActor actor;
    function setUp() public { vm.createSelectFork("https://erpc.xinfin.network"); actor=new XdcActor(); console2.log("FORK_BLOCK", block.number); }
    function test_state_and_metrics() public {
        console2.log("chainid", block.chainid);
        console2.log("pump dropLen", IPump(PUMP).getDropTokenLength());
        (uint256 ca20,uint256 da20,uint256 v20,uint256 s20)=IPump(PUMP).getClaimAmt(20,V_SHIFU);
        console2.log("SHIFU claimAmt",ca20); console2.log("dropAmt",da20); console2.log("votes",v20); console2.log("snapSupply",s20);
        (uint256 ca663,,,)=IPump(PUMP).getClaimAmt(663,V_SHIFU);
        console2.log("BTST claimAmt top0x4a559",ca663);
        (uint112 r0,uint112 r1,)=IUniV2Pair(SHIFU_PAIR).getReserves();
        console2.log("SHIFU pair r0",uint256(r0)); console2.log("SHIFU pair WETH",uint256(r1));
        (uint112 b0,uint112 b1,)=IUniV2Pair(BTST_PAIR).getReserves();
        console2.log("BTST pair r0",uint256(b0)); console2.log("BTST pair WETH",uint256(b1));
        uint256 gs=gasleft();
        actor.claimLoop(PUMP,20,V_SHIFU,100);
        uint256 cg=gs-gasleft();
        uint256 g2=gasleft();
        uint256 out=actor.swapTokenForWeth(SHIFU,SHIFU_PAIR,100*ca20);
        uint256 sg=g2-gasleft();
        console2.log("claimGas100",cg); console2.log("perClaim",cg/100);
        console2.log("swapOut100",out); console2.log("swapGas",sg);
        console2.log("claimedActor20",IPump(PUMP).claimed(address(actor),20));
        console2.log("claimedVictim20",IPump(PUMP).claimed(V_SHIFU,20));
        actor.claimLoop(PUMP,663,V_SHIFU,2);
        console2.log("BTST minted actor 2claims",IERC20(BTST).balanceOf(address(actor)));
        (uint256 cz,,,)=IPump(PUMP).getClaimAmt(1,V_SHIFU);
        console2.log("ungraduated claimAmt",cz);
    }
    function test_old_family() public {
        address[4] memory pumps=[0x19Ba186Ae80897b9565109DdAE8D58EF26A88Ff5,0x3ff5ed2b7352d57790cbfE312C80cC5f97Daf103,0x5F3FdF68f68d10b5B83670A061cd34d9EdfE75CD,0xB15179b1D4B1dd2Ce5C93ea2CA7E54b1c716E0Bc];
        address[4] memory toks=[0x7a1F34ACC9e045f06157Dc1F8164C3c0972EBEe9,0x4998AaE2d70f4e9288089EaD8062D1B67CbB9cd8,0x177467a2269844A20B62D252aa8995aEf42a37D6,0x19087969e88d144eDf63F70fE6eAF20c651b3959];
        uint256[4] memory idxs=[uint256(2),1,1,1];
        for(uint256 k=0;k<4;k++){
            uint256 gs=gasleft();
            try actor.claimLoop(pumps[k],idxs[k],FOUND,2) {
                uint256 g=gs-gasleft();
                console2.log("old pump idx",k);
                console2.log("  pump",pumps[k]);
                console2.log("  token",toks[k]);
                console2.log("  actor token bal",IERC20(toks[k]).balanceOf(address(actor)));
                console2.log("  2claims gas",g);
                console2.log("  actorClaimed",IPump(pumps[k]).claimed(address(actor),idxs[k]));
            } catch {
                console2.log("old pump REVERT idx",k);
                console2.log("  pump",pumps[k]);
            }
        }
    }
    function test_swap_gas_examples() public {
        uint256 ca=110646087939006395645; // FB getClaimAmt single-return, verified
        uint256 gs=gasleft();
        actor.claimLoop(FB_PUMP,1,FOUND,286);
        uint256 cg=gs-gasleft();
        uint256 g2=gasleft();
        uint256 out=actor.swapTokenForWeth(FB_TOKEN,FB_PAIR,286*ca);
        uint256 sg=g2-gasleft();
        console2.log("FB286 claimGas",cg);
        console2.log("  perClaim",cg/286);
        console2.log("  swapGas",sg);
        console2.log("  WETHout",out);
    }
}
