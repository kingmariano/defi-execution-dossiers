// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
interface IERC20V2 { function balanceOf(address) external view returns (uint256); function approve(address,uint256) external returns (bool); function transfer(address,uint256) external returns (bool); function transferFrom(address,address,uint256) external returns (bool); }
interface IV2Pair { function getReserves() external view returns (uint112,uint112,uint32); function swap(uint256,uint256,address,bytes calldata) external; }
interface IRefundV2 { function requestRefund(uint256 amount) external; }
contract V2Executor {
    address constant ASTR = 0x2CAE934a1e84F693fbb78CA5ED3B0A6893259441;
    address constant NS = 0xc67476893C166c537afd9bc6bc87b3f228b44337;
    address constant REFUND = 0x87Fc20E38f158F088D0b66D7C626dA3f1AC238c6;
    address public immutable pair;
    uint256 public immutable feeNum; // e.g. 3 for 0.3%, out of 1000
    constructor(address _pair, uint256 _feeNum){ pair=_pair; feeNum=_feeNum; }
    function execute(uint256 amountIn, uint256 minProfit) external returns (uint256 profit, uint256 nsOut) {
        require(IERC20V2(ASTR).transferFrom(msg.sender,address(this),amountIn),"transferFrom");
        uint256 before = IERC20V2(ASTR).balanceOf(address(this));
        (uint112 r0,uint112 r1,) = IV2Pair(pair).getReserves();
        // token0=ASTR, token1=NS
        uint256 amountInWithFee = amountIn * (1000 - feeNum);
        uint256 out = amountInWithFee * uint256(r1) / (uint256(r0) * 1000 + amountInWithFee);
        IERC20V2(ASTR).transfer(pair, amountIn);
        IV2Pair(pair).swap(0, out, address(this), "");
        nsOut = IERC20V2(NS).balanceOf(address(this));
        IERC20V2(NS).approve(REFUND, type(uint256).max);
        IRefundV2(REFUND).requestRefund(nsOut);
        uint256 afterBal = IERC20V2(ASTR).balanceOf(address(this));
        if (afterBal < before) revert("LOSS");
        profit = afterBal - before;
        if (profit < minProfit) revert("MIN_PROFIT");
        IERC20V2(ASTR).transfer(msg.sender, afterBal);
    }
}
