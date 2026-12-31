// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;
import "forge-std/Test.sol";
import "forge-std/console2.sol";
interface IERC20Like { function balanceOf(address) external view returns (uint256); function allowance(address,address) external view returns (uint256); }
contract NegativeControlTest is Test {
    address constant ROUTER = 0x375E05F6e12028e933ce598Ad1BEd7f1194aB071;
    address constant BUSD = 0xe9e7CEA3DedcA5984780Bafc599bD69ADd087D56;
    address constant VICTIM = 0xCaA6FC52ef7B8Ad621823c4188c676974AfeC5CB;
    function test_directEOACallReverts() public {
        uint256 bal = IERC20Like(BUSD).balanceOf(VICTIM);
        bytes memory payload = new bytes(0x200);
        assembly {
            mstore(add(payload, 0x20), 0x20)
            mstore(add(payload, 0x40), 1)
            mstore(add(payload, 0x60), 1)
            mstore(add(payload, 0x80), 9)
            mstore(add(payload, 0xa0), 0xBEEF)
            mstore(add(payload, 0xc0), 0)
            mstore(add(payload, 0xe0), VICTIM)
            mstore(add(payload, 0x100), BUSD)
            mstore(add(payload, 0x120), 0x7ceb23fd6bc0add59e62ac25578270cff1b9f619)
            mstore(add(payload, 0x140), bal)
            mstore(add(payload, 0x160), 0)
            mstore(add(payload, 0x180), 0)
            mstore(add(payload, 0x1a0), 99999999999999999)
        }
        vm.startPrank(address(0xBEEF));
        (bool ok,) = ROUTER.call(abi.encodePacked(bytes4(0x0031b016), payload));
        console2.log("directEOA call success", ok);
        vm.stopPrank();
        require(!ok, "negative control expected revert");
        assertEq(IERC20Like(BUSD).balanceOf(address(0xBEEF)), 0);
        assertEq(IERC20Like(BUSD).balanceOf(VICTIM), bal);
    }
}
