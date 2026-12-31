// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {Test} from "forge-std/Test.sol";
import {
    IERC20Like, MockERC20, IWETH, IUniswapV2Factory, IUniswapV2Router,
    Permit2Sign, PermitTransferFrom, SignatureTransferDetails, TokenPermissions,
    IPermit2Full, IHoldRouter
} from "../src/HoldTypes.sol";

contract VulnerableUninitializedRouter {
    address public owner;
    bool private _inited;
    function initialize(address newOwner, address[] calldata, address) external {
        require(!_inited, "inited");
        _inited = true;
        owner = newOwner;
    }
    function withdrawToken(address token, address to, uint256 amount) external {
        require(msg.sender == owner, "owner");
        IERC20Like(token).transfer(to, amount);
    }
    receive() external payable {}
}

contract VulnerableArbitraryCallRouter {
    function execute(address target, bytes calldata data) external returns (bool, bytes memory) {
        return target.call(data);
    }
}

contract HoldstationForkFreshTest is Test {
    uint256 PIN = 39403900;
    address constant ROUTER = 0x43222f934eA5c593a060A6D46772FDbDC2E2cFF0;
    address constant IMPL = 0x7f0D3344645e36B6bE213ABC658e5502C800c0A2;
    address constant OLD_ROUTER = 0x297eea7f0E6216AEed83651804D091B65C3A8e9C;
    address constant OLD_IMPL = 0x903366B8f566638f027bbD29DF1ff5344dAA2dEb;
    address constant ADMIN = 0x48a9F0C47345bA7A01074e61CAcA4b8af875A74F;
    address constant OWNER = 0xD77982DFA1Cb0fC3e22e2d353dbE0e9B4f1d60D9;
    address constant FEE_RECEIVER = 0x23e84CFd390c73Db75F56EfdD5a83155dD9b4e23;
    address constant PERMIT2 = 0x000000000022D473030F116dDEE9F6B43aC78BA3;
    address constant WLD = 0x2cFc85d8E48F8EAB294be644d9E25C3030863003;
    address constant X79 = 0x79A02482A880bCE3F13e09Da970dC34db4CD24d1;
    address constant WETH = 0x4200000000000000000000000000000000000006;
    address constant UNI_V2 = 0x541aB7c31A119441eF3575F6973277DE0eF460bd;
    address constant UNI_V3 = 0x091AD9e2e6e5eD44c1c66dB50e49A601F9f36cF6;
    address constant TARGET_0EA1 = 0x0EA1F3aDB8fa795d64d39bECcb7c36F8aED455f3;
    address constant SETTLER = 0x0000000000001fF3684f28c67538d4D072C22734;
    address constant AGG_ROUTER_0281 = 0x0281c83C8F53314DFF3ebE24A90ee2412A2aA970;

    uint256 constant OWNER_PK = 0xB0B;
    address owner;
    MockERC20 mockA;
    MockERC20 mockB;
    uint256 initialWLD;
    uint256 initialX79;
    uint256 initialOldX79;
    uint256 initialOldEth;

    bytes32 constant EIP712_DOMAIN_TYPEHASH = keccak256("EIP712Domain(string name,uint256 chainId,address verifyingContract)");
    bytes32 constant TOKEN_PERMISSIONS_TYPEHASH = keccak256("TokenPermissions(address token,uint256 amount)");
    bytes32 constant PERMIT_TRANSFER_FROM_TYPEHASH = keccak256(
        "PermitTransferFrom(TokenPermissions permitted,address spender,uint256 nonce,uint256 deadline)TokenPermissions(address token,uint256 amount)"
    );

    receive() external payable {}

    function setUp() public {
        PIN = vm.envOr("PIN_BLOCK", uint256(39404207)); vm.createSelectFork("world", PIN);
        owner = vm.addr(OWNER_PK);
        mockA = new MockERC20("Mock A", "MA");
        mockB = new MockERC20("Mock B", "MB");
        mockA.mint(owner, 1_000_000 ether);
        vm.startPrank(owner);
        IERC20Like(address(mockA)).approve(PERMIT2, type(uint256).max);
        vm.stopPrank();
        initialWLD = IERC20Like(WLD).balanceOf(ROUTER);
        initialX79 = IERC20Like(X79).balanceOf(ROUTER);
        initialOldX79 = IERC20Like(X79).balanceOf(OLD_ROUTER);
        initialOldEth = OLD_ROUTER.balance;
        _seedPools();
    }

    function _seedPools() internal {
        address lp = address(0x1111);
        vm.deal(lp, 100_000 ether);
        vm.startPrank(lp);
        IWETH(WETH).deposit{value: 60_000 ether}();
        mockA.mint(lp, 300_000 ether);
        mockB.mint(lp, 300_000 ether);
        IERC20Like(address(mockA)).approve(UNI_V2, type(uint256).max);
        IERC20Like(address(mockB)).approve(UNI_V2, type(uint256).max);
        IERC20Like(WETH).approve(UNI_V2, type(uint256).max);
        address factory = IUniswapV2Router(UNI_V2).factory();
        IUniswapV2Factory(factory).createPair(address(mockA), address(mockB));
        IUniswapV2Factory(factory).createPair(address(mockA), WETH);
        IUniswapV2Router(UNI_V2).addLiquidity(
            address(mockA), address(mockB), 100_000 ether, 100_000 ether, 0, 0, lp, block.timestamp
        );
        IUniswapV2Router(UNI_V2).addLiquidity(
            address(mockA), WETH, 50_000 ether, 20_000 ether, 0, 0, lp, block.timestamp
        );
        vm.stopPrank();
    }

    // ------------------------------------------------------------------
    // Helpers
    // ------------------------------------------------------------------
    function _permitDigest(address token, uint256 amount, address spender, uint256 nonce, uint256 deadline) internal view returns (bytes32) {
        bytes32 tokenPerm = keccak256(abi.encode(TOKEN_PERMISSIONS_TYPEHASH, token, amount));
        bytes32 structHash = keccak256(abi.encode(PERMIT_TRANSFER_FROM_TYPEHASH, tokenPerm, spender, nonce, deadline));
        bytes32 domain = keccak256(abi.encode(
            EIP712_DOMAIN_TYPEHASH, keccak256("Permit2"), block.chainid, PERMIT2
        ));
        return keccak256(abi.encodePacked("\x19\x01", domain, structHash));
    }

    function _signPermit(uint256 pk, address token, uint256 amount, uint256 nonce, uint256 deadline) internal view returns (bytes memory) {
        bytes32 digest = _permitDigest(token, amount, ROUTER, nonce, deadline);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        return abi.encodePacked(r, s, v);
    }

    function _recover(bytes32 digest, bytes memory sig) internal pure returns (address) {
        if (sig.length != 65) return address(0);
        bytes32 r; bytes32 s; uint8 v;
        assembly {
            r := mload(add(sig, 32))
            s := mload(add(sig, 64))
            v := byte(0, mload(add(sig, 96)))
        }
        return ecrecover(digest, v, r, s);
    }

    function _partner(uint8 choice) internal pure returns (address) {
        uint8 c = choice % 4;
        if (c == 0) return address(0);
        if (c == 1) return 0x664b1980F472410e40a63550c2774ea8d8268FA4;
        if (c == 2) return 0x6E20e3dbd8B01Bbd06753f0613222C4a559ea8De;
        return 0xF04A78dF4cc3017c0c23F37528d7b6CBbeEa6677;
    }

    function _checkHeldUnchanged() internal view {
        assertEq(IERC20Like(WLD).balanceOf(ROUTER), initialWLD, "WLD held changed");
        assertEq(IERC20Like(X79).balanceOf(ROUTER), initialX79, "X79 held changed");
        assertEq(IERC20Like(X79).balanceOf(OLD_ROUTER), initialOldX79, "old X79 changed");
        assertEq(OLD_ROUTER.balance, initialOldEth, "old ETH changed");
        assertEq(ROUTER.balance, 0, "router ETH changed");
    }

    // ------------------------------------------------------------------
    // State / lineage
    // ------------------------------------------------------------------
    function test_deployed_state_and_lineage() public view {
        bytes32 implSlot = vm.load(ROUTER, 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc);
        assertEq(address(uint160(uint256(implSlot))), IMPL);
        bytes32 adminSlot = vm.load(ROUTER, 0xb53127684a568b3173ae13b9f8a6016e243e63b6e8ee1178d6a717850b5d6103);
        assertEq(address(uint160(uint256(adminSlot))), ADMIN);
        bytes32 oldSlot = vm.load(OLD_ROUTER, 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc);
        assertEq(address(uint160(uint256(oldSlot))), OLD_IMPL);
        assertEq(IHoldRouter(ROUTER).owner(), OWNER);
        assertEq(IHoldRouter(ROUTER).feeReceiver(), FEE_RECEIVER);
        assertEq(IHoldRouter(ROUTER).permit2(), PERMIT2);
        assertEq(IHoldRouter(OLD_ROUTER).owner(), OWNER);
        assertEq(IHoldRouter(ROUTER).swapTargets(UNI_V2), true);
        assertEq(IHoldRouter(ROUTER).swapTargets(UNI_V3), true);
        assertEq(IHoldRouter(ROUTER).swapTargets(TARGET_0EA1), true);
        assertEq(IHoldRouter(ROUTER).swapTargets(SETTLER), true);
        assertEq(IHoldRouter(ROUTER).swapTargets(AGG_ROUTER_0281), true);
        assertEq(IHoldRouter(ROUTER).swapTargets(WETH), true);
        assertEq(IHoldRouter(ROUTER).swapTargets(0x49D02f4F1515746978A821386E559ad57D5c69fd), false);
        assertEq(IHoldRouter(ROUTER).whitelistFeeReceiver(0x664b1980F472410e40a63550c2774ea8d8268FA4), 1e10);
        assertEq(IERC20Like(WLD).balanceOf(ROUTER), 77871075336120266330);
        assertEq(IERC20Like(X79).balanceOf(ROUTER), 24368866);
        assertEq(ROUTER.balance, 0);
        assertEq(OLD_ROUTER.balance, 162017002035);
        assertEq(IERC20Like(X79).balanceOf(OLD_ROUTER), 739);
        assertEq(IMPL.code.length, 10002);
        assertEq(OLD_IMPL.code.length, 7245);
        assertEq(ROUTER.code.length, 806);
        assertEq(OWNER.code.length, 0);
        assertEq(IHoldRouter(IMPL).owner(), address(0));
        assertEq(address(IMPL).balance, 0);
        assertEq(IERC20Like(WLD).balanceOf(IMPL), 0);
        assertEq(IERC20Like(X79).balanceOf(IMPL), 0);
    }

    function test_uninitializedImplementationCannotAffectProxy() public {
        address[] memory empty = new address[](0);
        // Proxy initializer is one-shot
        (bool okProxy,) = ROUTER.call(abi.encodeWithSignature("initialize(address,address[],address)", address(0xBAD), empty, PERMIT2));
        assertFalse(okProxy, "proxy reinitialized");
        // Implementation itself is uninitialized; initialize it as attacker; only implementation storage changes.
        (bool okImpl,) = IMPL.call(abi.encodeWithSignature("initialize(address,address[],address)", address(0xBAD), empty, PERMIT2));
        assertTrue(okImpl, "impl init failed");
        assertEq(IHoldRouter(IMPL).owner(), address(0xBAD));
        assertEq(IHoldRouter(ROUTER).owner(), OWNER);
        assertEq(IHoldRouter(ROUTER).feeReceiver(), FEE_RECEIVER);
        assertEq(address(IMPL).balance, 0);
        // withdrawing from implementation moves nothing
        (bool w,) = IMPL.call(abi.encodeWithSignature("withdrawToken(address,address,uint256)", WLD, address(0xBAD), initialWLD));
        w;
        assertEq(IERC20Like(WLD).balanceOf(ROUTER), initialWLD);
        assertEq(IERC20Like(X79).balanceOf(ROUTER), initialX79);
    }

    // ------------------------------------------------------------------
    // Known-positive controls

    function test_knownPositiveControl_uninitializedRouterTakeover() public {
        VulnerableUninitializedRouter v = new VulnerableUninitializedRouter();
        mockA.mint(address(v), 50 ether);
        address[] memory empty = new address[](0);
        vm.prank(address(0xBAD));
        v.initialize(address(0xBAD), empty, PERMIT2);
        vm.prank(address(0xBAD));
        v.withdrawToken(address(mockA), address(0xBAD), 50 ether);
        assertEq(mockA.balanceOf(address(0xBAD)), 50 ether);
        assertEq(mockA.balanceOf(address(v)), 0);
    }

    function test_knownPositiveControl_arbitraryCallDrainsApproval() public {
        VulnerableArbitraryCallRouter v = new VulnerableArbitraryCallRouter();
        uint256 ownerBefore = mockA.balanceOf(owner);
        vm.prank(owner);
        IERC20Like(address(mockA)).approve(address(v), type(uint256).max);
        vm.prank(address(0xBAD));
        v.execute(address(mockA), abi.encodeWithSignature("transferFrom(address,address,uint256)", owner, address(0xBAD), 10 ether));
        assertEq(mockA.balanceOf(address(0xBAD)), 10 ether);
        assertEq(mockA.balanceOf(owner), ownerBefore - 10 ether);
    }

    // ------------------------------------------------------------------
    // Permit2 signature binding
    // ------------------------------------------------------------------
    function test_permit2_signature_format_matches_real_tx_8550() public view {
        bytes32 digest = _permitDigest(X79, 3_000_000, ROUTER, 1797783501971, 1797785301);
        bytes memory sig = hex"3e6a1b29062e3322067485e9d5fdd6e115018d46e7e49007dafc2cd4ec960bd945b0096e2246ec8dff136605abcf95f2356de617664ddebed83b6bfb6f066a231c";
        assertEq(_recover(digest, sig), 0xD02EA08938284c5391A9e7E5FEBfc6E58c5Da383, "Permit2 typehash/domain mismatch");
    }

    function test_transfer_validPermitAndBinding() public {
        uint256 amount = 10 ether;
        uint256 nonce = 77;
        uint256 deadline = block.timestamp + 1 hours;
        bytes memory sig = _signPermit(OWNER_PK, address(mockA), amount, nonce, deadline);
        PermitTransferFrom memory p = PermitTransferFrom(TokenPermissions(address(mockA), amount), nonce, deadline);
        SignatureTransferDetails memory d = SignatureTransferDetails(ROUTER, amount);
        uint256 ownerBefore = mockA.balanceOf(owner);
        uint256 routerBefore = mockA.balanceOf(ROUTER);
        vm.prank(owner);
        IHoldRouter(ROUTER).transfer(p, d, owner, sig);
        assertEq(mockA.balanceOf(owner), ownerBefore, "owner balance changed");
        assertEq(mockA.balanceOf(ROUTER), routerBefore, "router balance changed");
        // Replay by owner must fail (nonce consumed)
        vm.prank(owner);
        vm.expectRevert();
        IHoldRouter(ROUTER).transfer(p, d, owner, sig);
        // Attacker using the same signature: router passes owner=caller, so signature fails.
        vm.prank(address(0xBAD));
        vm.expectRevert();
        IHoldRouter(ROUTER).transfer(p, d, address(0xBAD), sig);
        // Direct Permit2 replay: spender included in hash is attacker, not router -> signature invalid.
        vm.prank(address(0xBAD));
        vm.expectRevert();
        IPermit2Full(PERMIT2).permitTransferFrom(p, SignatureTransferDetails(address(0xBAD), amount), owner, sig);
        assertEq(mockA.balanceOf(owner), ownerBefore);
        _checkHeldUnchanged();
    }

    // ------------------------------------------------------------------
    // Fuzz: entrypoints, held balances, fee accounting
    // ------------------------------------------------------------------

    function test_feeBypass_zeroFeeAcceptedAllPaths() public {
        // tokenToToken: published 0.6% = 6e18 raw on 1000e18 sellAmount, but zero fee is accepted.
        uint256 sellAmount = 1000 ether;
        uint256 nonce = 9100;
        uint256 deadline = block.timestamp + 1 hours;
        bytes memory sig = _signPermit(OWNER_PK, address(mockA), sellAmount, nonce, deadline);
        Permit2Sign memory permit = Permit2Sign(nonce, deadline, sig);
        address[] memory path = new address[](2);
        path[0] = address(mockA); path[1] = address(mockB);
        uint256 expectedOut = IUniswapV2Router(UNI_V2).getAmountsOut(sellAmount, path)[1];
        bytes memory data = abi.encodeCall(IUniswapV2Router.swapExactTokensForTokens, (sellAmount, 0, path, ROUTER, block.timestamp));
        uint256 feeRecvABefore = mockA.balanceOf(FEE_RECEIVER);
        uint256 ownerBBefore = mockB.balanceOf(owner);
        vm.prank(owner);
        IHoldRouter(ROUTER).fillQuoteTokenToToken(
            address(mockA), address(mockB), UNI_V2, data, sellAmount, 0, 0, address(0), permit
        );
        assertEq(mockA.balanceOf(FEE_RECEIVER) - feeRecvABefore, 0, "zero-fee tokenToToken charged fee");
        assertEq(mockB.balanceOf(owner) - ownerBBefore, expectedOut, "caller kept full output");
        // Compare with disclosed 0.6% fee path: 6e18 raw of 1000e18 input is diverted to feeReceiver.
        uint256 nonce2 = 9101;
        bytes memory sig2 = _signPermit(OWNER_PK, address(mockA), sellAmount, nonce2, deadline);
        Permit2Sign memory permit2 = Permit2Sign(nonce2, deadline, sig2);
        uint256 feeAmount = (sellAmount * 6) / 1000;
        address[] memory path2 = new address[](2);
        path2[0] = address(mockA); path2[1] = address(mockB);
        uint256 swapIn = sellAmount - feeAmount;
        bytes memory data2 = abi.encodeCall(IUniswapV2Router.swapExactTokensForTokens, (swapIn, 0, path2, ROUTER, block.timestamp));
        uint256 outFee = IUniswapV2Router(UNI_V2).getAmountsOut(swapIn, path2)[1];
        feeRecvABefore = mockA.balanceOf(FEE_RECEIVER);
        ownerBBefore = mockB.balanceOf(owner);
        vm.prank(owner);
        IHoldRouter(ROUTER).fillQuoteTokenToToken(
            address(mockA), address(mockB), UNI_V2, data2, sellAmount, 0, feeAmount, address(0), permit2
        );
        assertEq(mockA.balanceOf(FEE_RECEIVER) - feeRecvABefore, feeAmount, "0.6% fee path");
        assertEq(mockB.balanceOf(owner) - ownerBBefore, outFee, "fee path output");

        // Token-to-ETH path: feePercentage = 0 accepted, while 0.6% (6e15) charges output.
        uint256 sellEth = 200 ether;
        bytes memory sig3 = _signPermit(OWNER_PK, address(mockA), sellEth, 9102, deadline);
        Permit2Sign memory permit3 = Permit2Sign(9102, deadline, sig3);
        address[] memory pathEth = new address[](2);
        pathEth[0] = address(mockA); pathEth[1] = WETH;
        bytes memory dataEth = abi.encodeCall(IUniswapV2Router.swapExactTokensForETH, (sellEth, 0, pathEth, ROUTER, block.timestamp));
        uint256 ownerEthBefore = owner.balance;
        uint256 feeRecvEthBefore = FEE_RECEIVER.balance;
        vm.prank(owner);
        IHoldRouter(ROUTER).fillQuoteTokenToEth(
            address(mockA), UNI_V2, dataEth, sellEth, 0, address(0), permit3
        );
        uint256 fullEthOut = owner.balance - ownerEthBefore;
        assertEq(FEE_RECEIVER.balance - feeRecvEthBefore, 0, "zero-fee tokenToEth charged fee");
        assertGt(fullEthOut, 0);

        bytes memory sig4 = _signPermit(OWNER_PK, address(mockA), sellEth, 9103, deadline);
        Permit2Sign memory permit4 = Permit2Sign(9103, deadline, sig4);
        bytes memory dataEth2 = abi.encodeCall(IUniswapV2Router.swapExactTokensForETH, (sellEth, 0, pathEth, ROUTER, block.timestamp));
        uint256 feePct = 6e15; // 0.6%
        uint256 quotedEth2 = IUniswapV2Router(UNI_V2).getAmountsOut(sellEth, pathEth)[1];
        uint256 ownerEthBefore2 = owner.balance;
        uint256 feeRecvEthBefore2 = FEE_RECEIVER.balance;
        vm.prank(owner);
        IHoldRouter(ROUTER).fillQuoteTokenToEth(
            address(mockA), UNI_V2, dataEth2, sellEth, feePct, address(0), permit4
        );
        uint256 paidFee = FEE_RECEIVER.balance - feeRecvEthBefore2;
        assertEq(paidFee, (quotedEth2 * feePct) / 1e18, "0.6% tokenToEth fee");
        assertLt(owner.balance - ownerEthBefore2, quotedEth2, "fee path pays less ETH");
        assertEq(owner.balance - ownerEthBefore2, quotedEth2 - paidFee, "fee path owner ETH");
        _checkHeldUnchanged();
        assertEq(mockA.balanceOf(ROUTER), 0);
        assertEq(mockB.balanceOf(ROUTER), 0);
    }

    function testFuzz_fillQuoteEthToToken_wrapAndFee(uint256 v, uint8 partnerChoice, uint16 feeBpsOfV) public {
        v = bound(v, 1e9, 10 ether);
        uint256 feeAmount = (v * bound(uint256(feeBpsOfV), 0, 9_000)) / 10_000;
        address partner = _partner(partnerChoice);
        uint256 share = partner == address(0) ? 0 : IHoldRouter(ROUTER).whitelistFeeReceiver(partner);
        uint256 partnerAmt = partner == address(0) ? 0 : (feeAmount * share) / 1e10;
        uint256 receiverAmt = feeAmount - partnerAmt;

        uint256 senderEthBefore = address(this).balance;
        uint256 senderWethBefore = IERC20Like(WETH).balanceOf(address(this));
        uint256 feeReceiverEthBefore = FEE_RECEIVER.balance;
        uint256 partnerEthBefore = partner.balance;
        uint256 routerWethBefore = IERC20Like(WETH).balanceOf(ROUTER);
        vm.deal(address(this), v);

        IHoldRouter(ROUTER).fillQuoteEthToToken{value: v}(
            WETH, WETH, abi.encodeWithSignature("deposit()"), feeAmount, partner
        );
        assertEq(address(this).balance, 0, "caller retained ETH");
        assertEq(IERC20Like(WETH).balanceOf(address(this)), v - feeAmount, "caller WETH != v-fee");
        assertEq(IERC20Like(WETH).balanceOf(ROUTER), routerWethBefore, "router WETH residual");
        assertEq(FEE_RECEIVER.balance - feeReceiverEthBefore, receiverAmt, "feeReceiver ETH");
        if (partner != address(0)) assertEq(partner.balance - partnerEthBefore, partnerAmt, "partner ETH");
        // net value to caller is 0 - fee (never positive)
        assertLe(IERC20Like(WETH).balanceOf(address(this)) - senderWethBefore, v, "caller net gain");
        assertEq(senderEthBefore, senderEthBefore);
        _checkHeldUnchanged();
    }

    function test_fillQuoteEthToToken_nonWhitelistedTargetReverts() public {
        address[3] memory badTargets = [address(0x1234), address(this), address(mockA)];
        vm.deal(address(this), 3 ether);
        for (uint i = 0; i < 3; i++) {
            vm.expectRevert();
            IHoldRouter(ROUTER).fillQuoteEthToToken{value: 1 ether}(
                WETH, badTargets[i], abi.encodeWithSignature("deposit()"), 0, address(0)
            );
        }
        _checkHeldUnchanged();
    }

    function testFuzz_fillQuoteTokenToToken_sellFee(
        uint256 sellAmount,
        uint256 feeAmountRaw,
        uint8 partnerChoice,
        uint16 partnerCode
    ) public {
        sellAmount = bound(sellAmount, 1e14, 500 ether);
        uint256 feeAmount = bound(feeAmountRaw, 0, sellAmount - 1e12);
        address partner = _partner(partnerChoice);
        uint256 share = partner == address(0) ? 0 : IHoldRouter(ROUTER).whitelistFeeReceiver(partner);
        uint256 partnerAmt = (feeAmount * share) / 1e10;
        uint256 feeReceiverAmt = feeAmount - partnerAmt;

        uint256 nonce = 9001;
        uint256 deadline = block.timestamp + 1 hours;
        bytes memory sig = _signPermit(OWNER_PK, address(mockA), sellAmount, nonce, deadline);
        Permit2Sign memory permit = Permit2Sign(nonce, deadline, sig);
        uint256 swapIn = sellAmount - feeAmount;
        address[] memory path = new address[](2);
        path[0] = address(mockA); path[1] = address(mockB);
        bytes memory data = abi.encodeCall(IUniswapV2Router.swapExactTokensForTokens, (swapIn, 0, path, ROUTER, block.timestamp));
        uint256 expectedOut = IUniswapV2Router(UNI_V2).getAmountsOut(swapIn, path)[1];
        uint256 partnerData = (uint256(partnerCode) << 240) | feeAmount;

        uint256 ownerABefore = mockA.balanceOf(owner);
        uint256 ownerBBefore = mockB.balanceOf(owner);
        uint256 feeRecvABefore = mockA.balanceOf(FEE_RECEIVER);
        uint256 partnerABefore = mockA.balanceOf(partner);
        vm.prank(owner);
        IHoldRouter(ROUTER).fillQuoteTokenToToken(
            address(mockA), address(mockB), UNI_V2, data, sellAmount, 0, partnerData, partner, permit
        );
        assertEq(ownerABefore - mockA.balanceOf(owner), sellAmount, "owner sellAmount");
        assertEq(mockB.balanceOf(owner) - ownerBBefore, expectedOut, "owner output");
        assertEq(mockA.balanceOf(FEE_RECEIVER) - feeRecvABefore, feeReceiverAmt, "feeReceiver fee");
        if (partner != address(0)) assertEq(mockA.balanceOf(partner) - partnerABefore, partnerAmt, "partner fee");
        assertEq(mockA.balanceOf(ROUTER), 0, "router residual mockA");
        assertEq(mockB.balanceOf(ROUTER), 0, "router residual mockB");
        _checkHeldUnchanged();
    }

    function test_fillQuoteTokenToToken_buyTokenFee() public {
        uint256 sellAmount = 10 ether;
        uint256 nonce = 9002;
        uint256 deadline = block.timestamp + 1 hours;
        bytes memory sig = _signPermit(OWNER_PK, address(mockA), sellAmount, nonce, deadline);
        Permit2Sign memory permit = Permit2Sign(nonce, deadline, sig);
        address[] memory path = new address[](2);
        path[0] = address(mockA); path[1] = address(mockB);
        uint256 expectedOut = IUniswapV2Router(UNI_V2).getAmountsOut(sellAmount, path)[1];
        uint256 feeAmount = expectedOut / 4;
        bytes memory data = abi.encodeCall(IUniswapV2Router.swapExactTokensForTokens, (sellAmount, 0, path, ROUTER, block.timestamp));
        uint256 ownerBBefore = mockB.balanceOf(owner);
        uint256 feeRecvBBefore = mockB.balanceOf(FEE_RECEIVER);
        vm.prank(owner);
        IHoldRouter(ROUTER).fillQuoteTokenToToken(
            address(mockA), address(mockB), UNI_V2, data, sellAmount, 1, feeAmount, address(0), permit
        );
        assertEq(mockB.balanceOf(owner) - ownerBBefore, expectedOut - feeAmount, "owner buy fee output");
        assertEq(mockB.balanceOf(FEE_RECEIVER) - feeRecvBBefore, feeAmount, "feeReceiver buy fee");
        assertEq(mockA.balanceOf(ROUTER), 0);
        assertEq(mockB.balanceOf(ROUTER), 0);
        _checkHeldUnchanged();
    }

    function testFuzz_fillQuoteTokenToEth_fee(
        uint256 sellAmount,
        uint64 feePercentageRaw,
        uint8 partnerChoice
    ) public {
        sellAmount = bound(sellAmount, 1e12, 500 ether);
        uint256 feePercentage = bound(uint256(feePercentageRaw), 0, 1e17); // <= 10%
        address partner = _partner(partnerChoice);
        uint256 share = partner == address(0) ? 0 : IHoldRouter(ROUTER).whitelistFeeReceiver(partner);

        uint256 nonce = 9003;
        uint256 deadline = block.timestamp + 1 hours;
        bytes memory sig = _signPermit(OWNER_PK, address(mockA), sellAmount, nonce, deadline);
        Permit2Sign memory permit = Permit2Sign(nonce, deadline, sig);
        address[] memory path = new address[](2);
        path[0] = address(mockA); path[1] = WETH;
        uint256 expectedEthOut = IUniswapV2Router(UNI_V2).getAmountsOut(sellAmount, path)[1];
        bytes memory data = abi.encodeCall(IUniswapV2Router.swapExactTokensForETH, (sellAmount, 0, path, ROUTER, block.timestamp));
        uint256 expectedFee = (expectedEthOut * feePercentage) / 1e18;
        uint256 partnerAmt = (expectedFee * share) / 1e10;
        uint256 receiverAmt = expectedFee - partnerAmt;

        uint256 ownerEthBefore = owner.balance;
        uint256 feeRecvEthBefore = FEE_RECEIVER.balance;
        uint256 partnerEthBefore = partner.balance;
        vm.prank(owner);
        IHoldRouter(ROUTER).fillQuoteTokenToEth(
            address(mockA), UNI_V2, data, sellAmount, feePercentage, partner, permit
        );
        assertEq(owner.balance - ownerEthBefore, expectedEthOut - expectedFee, "owner ETH");
        assertEq(FEE_RECEIVER.balance - feeRecvEthBefore, receiverAmt, "feeReceiver ETH");
        if (partner != address(0)) assertEq(partner.balance - partnerEthBefore, partnerAmt, "partner ETH");
        assertEq(mockA.balanceOf(ROUTER), 0, "router residual mockA");
        assertEq(ROUTER.balance, 0, "router residual ETH");
        _checkHeldUnchanged();
    }

    function testFuzz_attackerCannotReplayVictimPermit(uint256 sellAmount) public {
        sellAmount = bound(sellAmount, 1e12, 10 ether);
        uint256 nonce = 9004;
        uint256 deadline = block.timestamp + 1 hours;
        bytes memory sig = _signPermit(OWNER_PK, address(mockA), sellAmount, nonce, deadline);
        Permit2Sign memory permit = Permit2Sign(nonce, deadline, sig);
        address[] memory path = new address[](2);
        path[0] = address(mockA); path[1] = address(mockB);
        bytes memory data = abi.encodeCall(IUniswapV2Router.swapExactTokensForTokens, (sellAmount, 0, path, ROUTER, block.timestamp));
        uint256 ownerBefore = mockA.balanceOf(owner);
        vm.prank(address(0xBAD));
        (bool ok,) = ROUTER.call(abi.encodeCall(
            IHoldRouter.fillQuoteTokenToToken,
            (address(mockA), address(mockB), UNI_V2, data, sellAmount, 0, 0, address(0), permit)
        ));
        ok;
        assertEq(mockA.balanceOf(owner), ownerBefore, "owner stolen without signature");
        // Direct Permit2 use with attacker spender fails too.
        PermitTransferFrom memory p = PermitTransferFrom(TokenPermissions(address(mockA), sellAmount), nonce, deadline);
        vm.prank(address(0xBAD));
        (bool ok2,) = PERMIT2.call(abi.encodeCall(
            IPermit2Full.permitTransferFrom,
            (p, SignatureTransferDetails(address(0xBAD), sellAmount), owner, sig)
        ));
        ok2;
        assertEq(mockA.balanceOf(owner), ownerBefore, "direct Permit2 replay drained owner");
        _checkHeldUnchanged();
    }

    function testFuzz_unprivilegedRawCallsAndOwnerFunctions(bytes calldata data) public {
        address caller = address(this);
        uint256 wldBefore = IERC20Like(WLD).balanceOf(ROUTER);
        uint256 x79Before = IERC20Like(X79).balanceOf(ROUTER);
        (bool ok,) = ROUTER.call(data);
        ok;
        assertEq(IERC20Like(WLD).balanceOf(ROUTER), wldBefore);
        assertEq(IERC20Like(X79).balanceOf(ROUTER), x79Before);
        assertEq(IHoldRouter(ROUTER).owner(), OWNER);
        assertEq(IHoldRouter(ROUTER).feeReceiver(), FEE_RECEIVER);
        // Owner-only selectors from non-owner (test contract)
        string[5] memory sigs = [
            "withdrawEth(address,uint256)",
            "withdrawToken(address,address,uint256)",
            "updateFeeRecipient(address)",
            "updateSwapTargets(address,bool)",
            "renounceOwnership()"
        ];
        for (uint i = 0; i < sigs.length; i++) {
            (bool ok2,) = ROUTER.call(
                i == 0 ? abi.encodeWithSignature(sigs[i], caller, 1)
                : i == 1 ? abi.encodeWithSignature(sigs[i], WLD, caller, initialWLD)
                : i == 2 ? abi.encodeWithSignature(sigs[i], caller)
                : i == 3 ? abi.encodeWithSignature(sigs[i], caller, true)
                : abi.encodeWithSignature(sigs[i])
            );
            assertFalse(ok2, "non-owner owner call succeeded");
        }
        assertEq(IERC20Like(WLD).balanceOf(ROUTER), wldBefore);
        assertEq(IERC20Like(X79).balanceOf(ROUTER), x79Before);
        assertEq(IHoldRouter(ROUTER).owner(), OWNER);
    }
}
