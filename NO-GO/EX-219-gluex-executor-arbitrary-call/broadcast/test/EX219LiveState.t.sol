// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;

interface IERC20 { function balanceOf(address) external view returns (uint256); function transfer(address,uint256) external returns (bool); }
struct Interaction { address target; uint256 value; bytes callData; }
interface IGluexExecutor { function executeRoute(Interaction[] calldata interactions, IERC20 outputToken) external payable; }

/// @title EX-219 fresh-pin fork test (Base primary, block 74767176)
/// @notice Run: forge test --match-path test/EX219LiveState.t.sol --fork-url $RPC_URL --fork-block-number 74767176 -vv
contract EX219LiveStateTest {
    address constant EXEC = 0x6A5eFa07ba90C4E218185ad54E099C070B11e386;
    address constant WETH = 0x4200000000000000000000000000000000000006;
    address[12] tokens = [
        0xfde4C96c8593536E31F229EA8f37b2ADa2699bb2,
        0x5875eEE11Cf8398102FdAd704C9E96607675467a,
        0xcbB7C0000aB88B473b1f5aFd9ef808440eed33Bf,
        0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913,
        0x417Ac0e078398C154EdFadD9Ef675d30Be60Af93,
        0x50dA645f148798F68EF2d7dB7C1CB22A6819bb2C,
        0xbCbc8cb4D1e8ED048a6276a5E94A3e952660BcbC,
        0xecAc9C5F704e954931349Da37F60E39f515c11c1,
        0xd9aAEc86B65D86f6A7B5B1b0c42FFA531710b6CA,
        0xd4554BEa546EFa83C1E6B389ecac40EA999B3E78,
        0x0b3e328455c4059EEb9e3f84b5543F74E24e7E1b,
        0x50c5725949A6F0c72E6C4a641F24049A917DB0Cb
    ];

    function test_drainExecutor12_atFreshPin() public {
        Interaction[] memory ix = new Interaction[](12);
        uint256[12] memory bals;
        uint256[12] memory beforeBals;
        for (uint256 i; i < 12; i++) {
            bals[i] = IERC20(tokens[i]).balanceOf(EXEC);
            beforeBals[i] = IERC20(tokens[i]).balanceOf(address(this));
            require(bals[i] > 0, "expected residual dust");
            ix[i] = Interaction({target: tokens[i], value: 0, callData: abi.encodeWithSelector(IERC20.transfer.selector, address(this), bals[i])});
        }
        IGluexExecutor(EXEC).executeRoute(ix, IERC20(WETH));
        for (uint256 i; i < 12; i++) {
            require(IERC20(tokens[i]).balanceOf(address(this)) - beforeBals[i] == bals[i], "recipient delta mismatch");
            require(IERC20(tokens[i]).balanceOf(EXEC) == 0, "executor not emptied");
        }
    }

    function test_negative_outputTokenSameAsDrained_reverts() public {
        uint256 bal = IERC20(tokens[3]).balanceOf(EXEC);
        Interaction[] memory ix = new Interaction[](1);
        ix[0] = Interaction({target: tokens[3], value: 0, callData: abi.encodeWithSelector(IERC20.transfer.selector, address(this), bal)});
        (bool ok,) = EXEC.call(abi.encodeWithSignature("executeRoute((address,uint256,bytes)[],address)", ix, tokens[3]));
        require(!ok, "expected underflow revert when outputToken is drained");
    }
}
