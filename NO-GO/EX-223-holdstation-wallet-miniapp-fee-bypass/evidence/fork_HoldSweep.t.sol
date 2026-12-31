// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {Test} from "forge-std/Test.sol";
import {
    IERC20Like, MockERC20, IWETH, IUniswapV2Factory, IUniswapV2Router,
    Permit2Sign, PermitTransferFrom, SignatureTransferDetails, TokenPermissions,
    IPermit2Full, IHoldRouter
} from "../src/HoldTypes.sol";

interface IUniV2Extra {
    function swapExactETHForTokens(uint amountOutMin, address[] calldata path, address to, uint deadline) external payable returns (uint256[] memory amounts);
}

contract HoldSweepTest is Test {
    address constant ROUTER = 0x43222f934eA5c593a060A6D46772FDbDC2E2cFF0;
    address constant IMPL = 0x7f0D3344645e36B6bE213ABC658e5502C800c0A2;
    address constant OLD_ROUTER = 0x297eea7f0E6216AEed83651804D091B65C3A8e9C;
    address constant FEE_RECEIVER = 0x23e84CFd390c73Db75F56EfdD5a83155dD9b4e23;
    address constant PERMIT2 = 0x000000000022D473030F116dDEE9F6B43aC78BA3;
    address constant WLD = 0x2cFc85d8E48F8EAB294be644d9E25C3030863003;
    address constant X79 = 0x79A02482A880bCE3F13e09Da970dC34db4CD24d1;
    address constant WETH = 0x4200000000000000000000000000000000000006;
    address constant UNI_V2 = 0x541aB7c31A119441eF3575F6973277DE0eF460bd;
    address constant PAIR_WLD_WETH = 0x9AD1A9A0Fd8ce1a1191798D609fc12e8dD29848d;
    address constant PAIR_WLD_USDC = 0xbD4FaE27c0d5225304fb04cDBCD86D61F90000bF;

    uint256 constant OWNER_PK = 0xB0B;
    address owner;
    uint256 pin;

    bytes32 constant EIP712_DOMAIN_TYPEHASH = keccak256("EIP712Domain(string name,uint256 chainId,address verifyingContract)");
    bytes32 constant TOKEN_PERMISSIONS_TYPEHASH = keccak256("TokenPermissions(address token,uint256 amount)");
    bytes32 constant PERMIT_TRANSFER_FROM_TYPEHASH = keccak256(
        "PermitTransferFrom(TokenPermissions permitted,address spender,uint256 nonce,uint256 deadline)TokenPermissions(address token,uint256 amount)"
    );
    receive() external payable {}

    function setUp() public {
        pin = vm.envOr("PIN_BLOCK", uint256(39404207));
        vm.createSelectFork("world", pin);
        owner = vm.addr(OWNER_PK);
        vm.deal(owner, 10 ether);
    }

    function _permitDigest(address token, uint256 amount, address spender, uint256 nonce, uint256 deadline) internal view returns (bytes32) {
        bytes32 tokenPerm = keccak256(abi.encode(TOKEN_PERMISSIONS_TYPEHASH, token, amount));
        bytes32 structHash = keccak256(abi.encode(PERMIT_TRANSFER_FROM_TYPEHASH, tokenPerm, spender, nonce, deadline));
        bytes32 domain = keccak256(abi.encode(EIP712_DOMAIN_TYPEHASH, keccak256("Permit2"), block.chainid, PERMIT2));
        return keccak256(abi.encodePacked("\x19\x01", domain, structHash));
    }
    function _signPermit(uint256 pk, address token, uint256 amount, uint256 nonce, uint256 deadline) internal view returns (bytes memory) {
        bytes32 digest = _permitDigest(token, amount, ROUTER, nonce, deadline);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        return abi.encodePacked(r, s, v);
    }
    function _buyWldWithEth(uint256 ethIn) internal returns (uint256 out) {
        address[] memory path = new address[](2);
        path[0] = WETH; path[1] = WLD;
        uint256 before_ = IERC20Like(WLD).balanceOf(owner);
        vm.prank(owner);
        IUniV2Extra(UNI_V2).swapExactETHForTokens{value: ethIn}(0, path, owner, block.timestamp);
        out = IERC20Like(WLD).balanceOf(owner) - before_;
    }

    // 1: buyToken=WLD via fillQuoteEthToToken against real WLD/WETH pair; must transfer delta only
    function test_fillQuoteEthToToken_buyWLD_deltaOnly() public {
        uint256 routerWldBefore = IERC20Like(WLD).balanceOf(ROUTER);
        uint256 ownerGain = _buyWldWithEth(0.01 ether); // baseline direct output for 0.01 ETH
        emit log_named_uint("pin", pin);
        emit log_named_uint("router WLD before", routerWldBefore);
        emit log_named_uint("direct baseline WLD out", ownerGain);

        // Now same 0.01 ETH through Holdstation router fillQuoteEthToToken
        address[] memory path = new address[](2);
        path[0] = WETH; path[1] = WLD;
        bytes memory data = abi.encodeCall(IUniV2Extra.swapExactETHForTokens, (0, path, ROUTER, block.timestamp));
        uint256 ownerWldBefore = IERC20Like(WLD).balanceOf(owner);
        vm.prank(owner);
        IHoldRouter(ROUTER).fillQuoteEthToToken{value: 0.01 ether}(WLD, UNI_V2, data, 0, address(0));
        uint256 gain = IERC20Like(WLD).balanceOf(owner) - ownerWldBefore;
        emit log_named_uint("router fill WLD gain", gain);
        emit log_named_uint("router WLD after", IERC20Like(WLD).balanceOf(ROUTER));
        assertEq(IERC20Like(WLD).balanceOf(ROUTER), routerWldBefore, "router held WLD swept");
        assertLt(gain, routerWldBefore, "gain includes held");
    }

    // 2: buyToken=USDC.e via fillQuoteTokenToToken real WLD->USDC.e; delta only
    function test_fillQuoteTokenToToken_buyUSDCe_deltaOnly() public {
        _buyWldWithEth(0.01 ether);
        uint256 sellAmount = IERC20Like(WLD).balanceOf(owner);
        vm.prank(owner);
        IERC20Like(WLD).approve(PERMIT2, type(uint256).max);
        bytes memory sig = _signPermit(OWNER_PK, WLD, sellAmount, 11, block.timestamp + 1 hours);
        Permit2Sign memory permit = Permit2Sign(11, block.timestamp + 1 hours, sig);
        address[] memory path = new address[](2);
        path[0] = WLD; path[1] = X79;
        uint256 expectedOut = IUniswapV2Router(UNI_V2).getAmountsOut(sellAmount, path)[1];
        bytes memory data = abi.encodeCall(IUniswapV2Router.swapExactTokensForTokens, (sellAmount, 0, path, ROUTER, block.timestamp));
        uint256 routerXBefore = IERC20Like(X79).balanceOf(ROUTER);
        uint256 ownerBefore = IERC20Like(X79).balanceOf(owner);
        emit log_named_uint("pin", pin);
        emit log_named_uint("router USDCe before", routerXBefore);
        emit log_named_uint("expected USDCe out", expectedOut);
        vm.prank(owner);
        IHoldRouter(ROUTER).fillQuoteTokenToToken(WLD, X79, UNI_V2, data, sellAmount, 0, 0, address(0), permit);
        uint256 gain = IERC20Like(X79).balanceOf(owner) - ownerBefore;
        emit log_named_uint("owner USDCe gain", gain);
        emit log_named_uint("router USDCe after", IERC20Like(X79).balanceOf(ROUTER));
        assertEq(IERC20Like(X79).balanceOf(ROUTER), routerXBefore, "router held USDCe swept");
        assertEq(gain, expectedOut, "not exact delta");
    }

    // 3: sellToken=WLD, overpull attempt on real WLD/USDC.e pair
    function test_fillQuoteTokenToToken_sellWLD_overpull() public {
        _buyWldWithEth(0.01 ether);
        uint256 routerWldBefore = IERC20Like(WLD).balanceOf(ROUTER);
        uint256 sellAmount = 0.001 ether;
        vm.prank(owner);
        IERC20Like(WLD).approve(PERMIT2, type(uint256).max);
        bytes memory sig = _signPermit(OWNER_PK, WLD, sellAmount, 12, block.timestamp + 1 hours);
        Permit2Sign memory permit = Permit2Sign(12, block.timestamp + 1 hours, sig);
        // Ask Uniswap to pull router's entire WLD balance (held + sellAmount), far above sellAmount
        uint256 pullAmount = routerWldBefore + sellAmount;
        address[] memory path = new address[](2);
        path[0] = WLD; path[1] = X79;
        bytes memory data = abi.encodeCall(IUniswapV2Router.swapExactTokensForTokens, (pullAmount, 0, path, owner, block.timestamp));
        uint256 ownerXBefore = IERC20Like(X79).balanceOf(owner);
        uint256 ownerWBefore = IERC20Like(WLD).balanceOf(owner);
        emit log_named_uint("pin", pin);
        emit log_named_uint("router WLD before", routerWldBefore);
        vm.prank(owner);
        (bool ok, bytes memory ret) = ROUTER.call(abi.encodeCall(
            IHoldRouter.fillQuoteTokenToToken,
            (WLD, X79, UNI_V2, data, sellAmount, 0, 0, address(0), permit)
        ));
        emit log_named_string("call ok", ok ? "yes" : "no");
        emit log_named_uint("owner USDCe delta", IERC20Like(X79).balanceOf(owner) - ownerXBefore);
        emit log_named_uint("owner WLD delta", IERC20Like(WLD).balanceOf(owner) - ownerWBefore);
        emit log_named_uint("router WLD after", IERC20Like(WLD).balanceOf(ROUTER));
        assertEq(IERC20Like(WLD).balanceOf(ROUTER), routerWldBefore, "router WLD drained");
    }

    // 4: sellToken=WLD, overpull attempt via tokenToEth real WLD/WETH pair
    function test_fillQuoteTokenToEth_sellWLD_overpull() public {
        _buyWldWithEth(0.01 ether);
        uint256 routerWldBefore = IERC20Like(WLD).balanceOf(ROUTER);
        uint256 sellAmount = 0.001 ether;
        vm.prank(owner);
        IERC20Like(WLD).approve(PERMIT2, type(uint256).max);
        bytes memory sig = _signPermit(OWNER_PK, WLD, sellAmount, 13, block.timestamp + 1 hours);
        Permit2Sign memory permit = Permit2Sign(13, block.timestamp + 1 hours, sig);
        uint256 pullAmount = routerWldBefore + sellAmount;
        address[] memory path = new address[](2);
        path[0] = WLD; path[1] = WETH;
        bytes memory data = abi.encodeCall(IUniswapV2Router.swapExactTokensForETH, (pullAmount, 0, path, ROUTER, block.timestamp));
        uint256 ownerEthBefore = owner.balance;
        emit log_named_uint("pin", pin);
        emit log_named_uint("router WLD before", routerWldBefore);
        vm.prank(owner);
        (bool ok, bytes memory ret) = ROUTER.call(abi.encodeCall(
            IHoldRouter.fillQuoteTokenToEth,
            (WLD, UNI_V2, data, sellAmount, 0, address(0), permit)
        ));
        emit log_named_string("call ok", ok ? "yes" : "no");
        emit log_named_uint("owner ETH delta", owner.balance - ownerEthBefore);
        emit log_named_uint("router WLD after", IERC20Like(WLD).balanceOf(ROUTER));
        assertEq(IERC20Like(WLD).balanceOf(ROUTER), routerWldBefore, "router WLD drained");
    }

    // 5: sellToken=USDC.e, overpull attempt (router holds 24.368866 USDC.e); real WLD/USDCe pair
    function test_fillQuoteTokenToEth_sellUSDCe_overpull() public {
        // buy some WLD and sell for USDCe to get attacker 1 USDC.e
        _buyWldWithEth(0.02 ether);
        uint256 w = IERC20Like(WLD).balanceOf(owner);
        vm.startPrank(owner);
        IERC20Like(WLD).approve(UNI_V2, type(uint256).max);
        address[] memory path0 = new address[](2);
        path0[0] = WLD; path0[1] = X79;
        IUniswapV2Router(UNI_V2).swapExactTokensForTokens(w, 0, path0, owner, block.timestamp);
        IERC20Like(X79).approve(PERMIT2, type(uint256).max);
        vm.stopPrank();
        uint256 routerXBefore = IERC20Like(X79).balanceOf(ROUTER);
        uint256 sellAmount = 1_000; // 0.001 USDC.e
        bytes memory sig = _signPermit(OWNER_PK, X79, sellAmount, 14, block.timestamp + 1 hours);
        Permit2Sign memory permit = Permit2Sign(14, block.timestamp + 1 hours, sig);
        uint256 pullAmount = routerXBefore + sellAmount;
        // tokenToEth uses WETH intermediate: X79 -> WETH
        address[] memory path = new address[](2);
        path[0] = X79; path[1] = WETH;
        bytes memory data = abi.encodeCall(IUniswapV2Router.swapExactTokensForETH, (pullAmount, 0, path, ROUTER, block.timestamp));
        uint256 ownerEthBefore = owner.balance;
        emit log_named_uint("pin", pin);
        emit log_named_uint("router USDCe before", routerXBefore);
        vm.prank(owner);
        (bool ok, bytes memory ret) = ROUTER.call(abi.encodeCall(
            IHoldRouter.fillQuoteTokenToEth,
            (X79, UNI_V2, data, sellAmount, 0, address(0), permit)
        ));
        emit log_named_string("call ok", ok ? "yes" : "no");
        emit log_named_uint("owner ETH delta", owner.balance - ownerEthBefore);
        emit log_named_uint("router USDCe after", IERC20Like(X79).balanceOf(ROUTER));
        assertEq(IERC20Like(X79).balanceOf(ROUTER), routerXBefore, "router USDCe drained");
    }

    // 6: direct raw calls / selector fuzz sanity on held balances
    function test_rawCallOwnerOnly_noDrain() public {
        uint256 wldBefore = IERC20Like(WLD).balanceOf(ROUTER);
        uint256 xBefore = IERC20Like(X79).balanceOf(ROUTER);
        vm.prank(owner);
        (bool ok,) = ROUTER.call(abi.encodeWithSignature("withdrawToken(address,address,uint256)", WLD, owner, wldBefore));
        emit log_named_string("owner withdrawToken as non-owner ok", ok ? "yes" : "no");
        assertFalse(ok, "non-owner withdrew");
        (bool ok2,) = ROUTER.call(abi.encodeWithSignature("withdrawToken(address,address,uint256)", WLD, owner, wldBefore));
        assertFalse(ok2, "raw withdraw succeeded");
        assertEq(IERC20Like(WLD).balanceOf(ROUTER), wldBefore);
        assertEq(IERC20Like(X79).balanceOf(ROUTER), xBefore);
    }
}
