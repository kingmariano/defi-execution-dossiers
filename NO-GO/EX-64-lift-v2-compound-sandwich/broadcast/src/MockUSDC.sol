// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

// Minimal ERC20 stand-in for Arc's native USDC precompile (0x3600...0000),
// used ONLY in local fork tests. It cannot be used for broadcast.
contract MockUSDC {
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;
    uint8 public constant decimals = 6;
    function name() external pure returns (string memory) { return "Mock USDC"; }
    function symbol() external pure returns (string memory) { return "USDC"; }
    function totalSupply() external pure returns (uint256) { return 0; }
    function setBalance(address a, uint256 v) external { balanceOf[a] = v; }
    function approve(address s, uint256 v) external returns (bool) { allowance[msg.sender][s] = v; return true; }
    function transfer(address to, uint256 v) external returns (bool) {
        require(balanceOf[msg.sender] >= v, "bal");
        balanceOf[msg.sender] -= v;
        balanceOf[to] += v;
        return true;
    }
    function transferFrom(address f, address t, uint256 v) external returns (bool) {
        require(balanceOf[f] >= v, "bal");
        uint256 a = allowance[f][msg.sender];
        require(a >= v, "allow");
        if (a != type(uint256).max) allowance[f][msg.sender] = a - v;
        balanceOf[f] -= v;
        balanceOf[t] += v;
        return true;
    }
}
