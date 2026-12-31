// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "forge-std/Test.sol";
interface IV1F {
 function createToken(string calldata,string calldata,uint256,address) external payable returns(address);
 function curves(address) external view returns(uint256,uint256,uint256,uint256,uint256,uint256,uint256,bool,bool,address,address);
 function ethUsdPrice() external view returns(uint256);
}
contract InitialVariants is Test {
 address constant F1=0x653a69C1Fc844bf6596A322a05E07151E36F46f4;
 function setUp() public { vm.createSelectFork("https://robinhood.drpc.org",145_900_999); }
 function test_initial_zero() public {
  address tok=IV1F(F1).createToken{value:0}("Z","Z",0,address(this));
  emit log_named_address("tok",tok);
  (,,,uint256 raiseT,,,,,,,)=IV1F(F1).curves(tok);
  emit log_named_uint("raiseT",raiseT);
 }
 function test_initial_tiny() public {
  address tok=IV1F(F1).createToken{value:0.001 ether}("T","T",0.001 ether,address(this));
  emit log_named_address("tok",tok);
  (,,,uint256 raiseT,,,,,,,)=IV1F(F1).curves(tok);
  emit log_named_uint("raiseT",raiseT);
  emit log_named_uint("usd_0.001",IV1F(F1).ethUsdPrice());
 }
}
