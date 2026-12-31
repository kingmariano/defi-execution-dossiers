// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {Test} from "forge-std/Test.sol";
import {
    IERC20Like, MockERC20, IUniswapV2Factory, IUniswapV2Router,
    Permit2Sign, PermitTransferFrom, SignatureTransferDetails, TokenPermissions,
    IPermit2Full, IHoldRouter
} from "../src/HoldTypes.sol";

contract HoldRoundTripTest is Test {
    address constant ROUTER = 0x43222f934eA5c593a060A6D46772FDbDC2E2cFF0;
    address constant PERMIT2 = 0x000000000022D473030F116dDEE9F6B43aC78BA3;
    address constant UNI_V2 = 0x541aB7c31A119441eF3575F6973277DE0eF460bd;
    address owner;
    uint256 constant OWNER_PK = 0xB0B;
    bytes32 constant EIP712_DOMAIN_TYPEHASH = keccak256("EIP712Domain(string name,uint256 chainId,address verifyingContract)");
    bytes32 constant TOKEN_PERMISSIONS_TYPEHASH = keccak256("TokenPermissions(address token,uint256 amount)");
    bytes32 constant PERMIT_TRANSFER_FROM_TYPEHASH = keccak256(
        "PermitTransferFrom(TokenPermissions permitted,address spender,uint256 nonce,uint256 deadline)TokenPermissions(address token,uint256 amount)"
    );
    MockERC20 tokA; MockERC20 tokB; uint256 pin; uint256 nonceCtr;
    receive() external payable {}

    function setUp() public {
        pin = vm.envOr("PIN_BLOCK", uint256(39404207));
        vm.createSelectFork("world", pin);
        owner = vm.addr(OWNER_PK);
        tokA = new MockERC20("MockA", "MA");
        tokB = new MockERC20("MockB", "MB");
        address lp = address(0x1234);
        tokA.mint(lp, 100_000_000 ether);
        tokB.mint(lp, 100_000_000 ether);
        vm.startPrank(lp);
        tokA.approve(UNI_V2, type(uint256).max);
        tokB.approve(UNI_V2, type(uint256).max);
        IUniswapV2Router(UNI_V2).addLiquidity(address(tokA), address(tokB), 100_000_000 ether, 100_000_000 ether, 0, 0, lp, block.timestamp);
        vm.stopPrank();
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
    function _swapTokenToToken(uint256 sellAmount, uint256 feeAmount, uint256 nonce) internal returns (uint256 out) {
        bytes memory sig = _signPermit(OWNER_PK, address(tokA), sellAmount, nonce, block.timestamp + 1 hours);
        Permit2Sign memory permit = Permit2Sign(nonce, block.timestamp + 1 hours, sig);
        uint256 swapIn = sellAmount - feeAmount;
        address[] memory path = new address[](2);
        path[0] = address(tokA); path[1] = address(tokB);
        bytes memory data = abi.encodeCall(IUniswapV2Router.swapExactTokensForTokens, (swapIn, 0, path, ROUTER, block.timestamp));
        uint256 beforeB = tokB.balanceOf(owner);
        vm.prank(owner);
        IHoldRouter(ROUTER).fillQuoteTokenToToken(address(tokA), address(tokB), UNI_V2, data, sellAmount, 0, feeAmount, address(0), permit);
        out = tokB.balanceOf(owner) - beforeB;
    }
    function _roundTrip(uint256 startA, uint256 feeOnLeg1, uint256 feeOnLeg2) internal returns (uint256 endA) {
        nonceCtr++;
        tokA.mint(owner, startA);
        vm.prank(owner);
        tokA.approve(PERMIT2, type(uint256).max);
        vm.prank(owner);
        tokB.approve(PERMIT2, type(uint256).max);
        uint256 midB = _swapTokenToToken(startA, feeOnLeg1, nonceCtr);
        // Leg 2: B -> A, sign with owner key using tokB
        nonceCtr++;
        bytes memory sig = _signPermit(OWNER_PK, address(tokB), midB, nonceCtr, block.timestamp + 1 hours);
        Permit2Sign memory permit = Permit2Sign(nonceCtr, block.timestamp + 1 hours, sig);
        uint256 swapIn = midB - feeOnLeg2;
        address[] memory path = new address[](2);
        path[0] = address(tokB); path[1] = address(tokA);
        bytes memory data = abi.encodeCall(IUniswapV2Router.swapExactTokensForTokens, (swapIn, 0, path, ROUTER, block.timestamp));
        uint256 beforeA = tokA.balanceOf(owner);
        vm.prank(owner);
        IHoldRouter(ROUTER).fillQuoteTokenToToken(address(tokB), address(tokA), UNI_V2, data, midB, 0, feeOnLeg2, address(0), permit);
        endA = tokA.balanceOf(owner) - beforeA;
    }
    function test_roundTrip_zeroFee_bothLegs_negativeAbsolute() public {
        uint256 start = 1000 ether; // 1,000 token units at deep pool ~1:1
        uint256 snap = vm.snapshotState();
        uint256 endZero = _roundTrip(start, 0, 0);
        endZero = tokA.balanceOf(owner);
        emit log_named_uint("pin", pin);
        emit log_named_uint("start A", start);
        emit log_named_uint("end A zero Holdstation fee both legs", endZero);
        emit log_named_int("zero-fee roundtrip PnL (raw 18dp units)", int256(endZero) - int256(start));
        assertLt(endZero, start, "zero fee roundtrip must lose LP fee");
        vm.revertToState(snap);
        // Honest disclosed 0.6% fee on each leg's input
        uint256 fee = (start * 6) / 1000;
        uint256 endHonest = _roundTrip(start, fee, fee);
        endHonest = tokA.balanceOf(owner);
        emit log_named_uint("end A honest 0.6% fee both legs", endHonest);
        emit log_named_int("honest roundtrip PnL", int256(endHonest) - int256(start));
        assertLt(endHonest, endZero, "honest fee worse");
        emit log_named_int("relative saving from zero-fee bypass vs honest", int256(endZero) - int256(endHonest));
    }
}
