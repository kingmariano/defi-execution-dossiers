// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IERC20B {
    function approve(address spender, uint256 amount) external returns (bool);
    function transfer(address to, uint256 amount) external returns (bool);
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
    function balanceOf(address account) external view returns (uint256);
}

interface ISimpleTradeB {
    function proposeMatch(address sell_token, address buy_token, uint256 lz_cid, uint256 src_ix, uint256 dst_ix, uint256 src_match, address receiver) external returns (uint256);
    function executeMatch(address sell_token, address buy_token, uint256 lz_cid, uint256 index, address guarantor, uint256 nonce) external;
    function finalizeMatch(address sell_token, address buy_token, uint256 lz_cid, uint256 index, uint256 nonce) external payable;
}

/// @notice Atomic batch drain of Mach legacy SimpleTradeContract standing approvals.
/// Deploy once, approve tokens from the owner EOA to this contract, then call sweep().
/// sweep() pulls any shortfall of working capital from the owner, runs
/// proposeMatch -> executeMatch -> finalizeMatch for each instruction in one transaction,
/// and returns all token balances (principal + profit) to the owner.
contract MachBatch {
    address public immutable legacy;
    address public immutable owner;

    struct Instruction {
        address src;
        address dst;
        uint256 lz;
        uint256 idx;
        uint256 amount;
    }

    event Swept(address indexed src, uint256 amount, uint256 nonce);

    constructor(address _legacy) {
        legacy = _legacy;
        owner = msg.sender;
    }

    function sweep(Instruction[] calldata instructions, address[] calldata tokens) external {
        require(msg.sender == owner, "not owner");
        for (uint256 i = 0; i < tokens.length; i++) {
            require(IERC20B(tokens[i]).approve(legacy, type(uint256).max), "approve");
        }
        for (uint256 i = 0; i < instructions.length; i++) {
            Instruction calldata ins = instructions[i];
            uint256 bal = IERC20B(ins.src).balanceOf(address(this));
            if (bal < ins.amount) {
                require(IERC20B(ins.src).transferFrom(msg.sender, address(this), ins.amount - bal), "fund");
            }
            uint256 nonce = ISimpleTradeB(legacy).proposeMatch(ins.src, ins.dst, ins.lz, ins.idx, 0, ins.amount, address(this));
            ISimpleTradeB(legacy).executeMatch(ins.src, ins.dst, ins.lz, ins.idx, address(this), nonce);
            ISimpleTradeB(legacy).finalizeMatch(ins.src, ins.dst, ins.lz, ins.idx, nonce);
            emit Swept(ins.src, ins.amount, nonce);
        }
        for (uint256 i = 0; i < tokens.length; i++) {
            uint256 b = IERC20B(tokens[i]).balanceOf(address(this));
            if (b > 0) require(IERC20B(tokens[i]).transfer(msg.sender, b), "return");
        }
    }
}
