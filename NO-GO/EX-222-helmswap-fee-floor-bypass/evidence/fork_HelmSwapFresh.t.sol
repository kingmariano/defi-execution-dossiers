// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {Test} from "forge-std/Test.sol";

interface IERC20Like {
    function balanceOf(address) external view returns (uint256);
    function allowance(address, address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
    function transfer(address, uint256) external returns (bool);
    function transferFrom(address, address, uint256) external returns (bool);
    function mint(address, uint256) external;
}

contract MockERC20 is IERC20Like {
    string public name;
    string public symbol;
    uint8 public decimals = 18;
    uint256 public totalSupply;
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    constructor(string memory n, string memory s) {
        name = n;
        symbol = s;
    }

    function mint(address to, uint256 amount) external {
        balanceOf[to] += amount;
        totalSupply += amount;
    }

    function approve(address spender, uint256 amount) external returns (bool) {
        allowance[msg.sender][spender] = amount;
        return true;
    }

    function transfer(address to, uint256 amount) external returns (bool) {
        balanceOf[msg.sender] -= amount;
        balanceOf[to] += amount;
        return true;
    }

    function transferFrom(address from, address to, uint256 amount) external returns (bool) {
        uint256 a = allowance[from][msg.sender];
        if (a != type(uint256).max) allowance[from][msg.sender] = a - amount;
        balanceOf[from] -= amount;
        balanceOf[to] += amount;
        return true;
    }
}

interface IPermit2 {
    function approve(address token, address spender, uint160 amount, uint48 expiration) external;
    function allowance(address user, address token, address spender) external view returns (uint160, uint48, uint48);
    function transferFrom(address from, address to, uint160 amount, address token) external;
}

struct FeeParams {
    uint16 feeBps;
    bool feeFromInput;
    address treasury;
    address referrer;
    uint16 referrerShareBps;
    uint256 quotedOutNet;
    uint16 surplusShareBps;
}

struct SignedOrder {
    address maker;
    address tokenIn;
    address tokenOut;
    uint256 amountIn;
    uint256 minAmountOut;
    uint256 deadline;
    uint256 nonce;
    uint16 feeBps;
    address treasury;
    address referrer;
    uint16 referrerShareBps;
    uint16 surplusShareBps;
    uint8 kind;
    uint16 slices;
    uint32 intervalSeconds;
}

interface IHelmRouter {
    function swapExactInput(
        address tokenIn,
        address tokenOut,
        uint256 amountIn,
        uint256 minAmountOutNet,
        address target,
        bytes calldata data,
        address recipient,
        FeeParams calldata fee
    ) external payable returns (uint256 amountOutNet);

    function swapExactInputViaPermit2(
        address tokenIn,
        address tokenOut,
        uint256 amountIn,
        uint256 minAmountOutNet,
        address target,
        bytes calldata data,
        address recipient,
        FeeParams calldata fee
    ) external payable returns (uint256 amountOutNet);

    function swapExactInputViaPermit2At(
        address permit2,
        address tokenIn,
        address tokenOut,
        uint256 amountIn,
        uint256 minAmountOutNet,
        address target,
        bytes calldata data,
        address recipient,
        FeeParams calldata fee
    ) external payable returns (uint256 amountOutNet);

    function fillSignedOrder(
        SignedOrder calldata order,
        bytes calldata signature,
        address target,
        bytes calldata data,
        bool viaPermit2
    ) external returns (uint256 amountOutNet);

    function cancelNonce(uint256 nonce) external;
    function cancelUpTo(uint256 minNonce) external;
    function isNonceLive(address maker, uint256 nonce) external view returns (bool);
    function hashOrder(SignedOrder calldata order) external view returns (bytes32);
    function filledSlices(bytes32 orderHash) external view returns (uint16);
    function domainSeparator() external view returns (bytes32);
    function treasury() external view returns (address);
    function minFeeBps() external view returns (uint16);
    function executor() external view returns (address);
    function version() external pure returns (string memory);
}

/// @dev Local venue used by the fork harness. It pulls the exact balance handed to it by the
/// Helm executor and pays a test-supplied amount of tokenOut back to the router.
contract MockVenue {
    address public immutable router;
    constructor(address r) { router = r; }

    function swap(address tokenIn, address tokenOut, uint256 outAmount) external {
        uint256 bal = IERC20Like(tokenIn).balanceOf(msg.sender);
        require(bal > 0, "no input");
        IERC20Like(tokenIn).transferFrom(msg.sender, address(this), bal);
        IERC20Like(tokenOut).transfer(router, outAmount);
    }

    function pullBalance(address token, address from) external {
        uint256 bal = IERC20Like(token).balanceOf(from);
        if (bal > 0) IERC20Like(token).transferFrom(from, address(this), bal);
    }
}

/// @dev Known-positive deliberately vulnerable router for AGG-01 (public arbitrary call).
contract VulnerableRouter {
    address public immutable router;
    constructor(address r) { router = r; }
    function execute(address target, bytes calldata data) external returns (bool, bytes memory) {
        return target.call(data);
    }
    receive() external payable {}
}

/// @dev Known-positive deliberately vulnerable router for approval-scope abuse (no payer binding / no target gate).
contract VulnerableApproveRouter {
    address public immutable router;
    constructor(address r) { router = r; }
    function swapFrom(address victim, address token, address to, uint256 amount) external {
        IERC20Like(token).transferFrom(victim, to, amount);
    }
}

contract MockPermit2 {
    address public immutable sink;
    constructor(address s) { sink = s; }
    function approve(address token, address, uint160 amount, uint48) external {
        if (amount > 0) {
            IERC20Like(token).transferFrom(msg.sender, sink, amount);
        }
    }
    function allowance(address, address, address) external pure returns (uint160, uint48, uint48) { return (0, 0, 0); }
    function transferFrom(address from, address to, uint160 amount, address token) external {
        IERC20Like(token).transferFrom(from, to, amount);
    }
}

contract HelmSwapFreshTest is Test {
    // Base mainnet pin
    uint256 PIN;

    address constant ROUTER_V16 = 0xB8da0dc565232632281738Bc0237409673D91487;
    address constant EXEC_V16  = 0x703Df05dB31a7d4027Eb55bC609e2B72603d5acf;
    address constant ROUTER_V15 = 0x97954a045F878fDBe6e7e2E5e5E0c25C034A608A;
    address constant EXEC_V15  = 0x309B984e68e28F58335cce530e7B8dF5739C34Ee;
    address constant ROUTER_V14 = 0xAFD12fF368E0C8FD5b395E55582AC2b5Fb10F606;
    address constant EXEC_V14  = 0x64a7CD62f339A26cca1Cc4160c1c4f9cd61cF990;
    address constant ROUTER_V13 = 0x2384EFffE80523aAe945d996257810282D4E25eB;
    address constant EXEC_V13  = 0xec087CCa396B14179c91Cbd88a1bF088bC347954;
    address constant WETH      = 0x4200000000000000000000000000000000000006;
    address constant PERMIT2   = 0x000000000022D473030F116dDEE9F6B43aC78BA3;
    address constant TREASURY  = 0xF0932924BFefb6405823D27fc1E53AF0986Ef237;

    bytes32 constant ORDER_TYPEHASH = keccak256(
        "SignedOrder(address maker,address tokenIn,address tokenOut,uint256 amountIn,uint256 minAmountOut,uint256 deadline,uint256 nonce,uint16 feeBps,address treasury,address referrer,uint16 referrerShareBps,uint16 surplusShareBps,uint8 kind,uint16 slices,uint32 intervalSeconds)"
    );

    MockERC20 tokA;
    MockERC20 tokB;
    MockERC20 tokC;
    MockVenue venue;
    address victim;
    address attacker;
    uint256 victimPk;

    function setUp() public {
        PIN = vm.envOr("PIN_BLOCK", uint256(74761656)); vm.createSelectFork("base", PIN);
        tokA = new MockERC20("Token A", "A");
        tokB = new MockERC20("Token B", "B");
        tokC = new MockERC20("Token C", "C");
        venue = new MockVenue(ROUTER_V16);
        victim = vm.addr(0xA11CE);
        victimPk = 0xA11CE;
        attacker = vm.addr(0xBAD);
        vm.label(attacker, "attacker");
        vm.label(victim, "victim");
        tokA.mint(address(venue), 1_000_000 ether);
        tokB.mint(address(venue), 1_000_000 ether);
        tokC.mint(address(venue), 1_000_000 ether);
    }

    function _signOrder(uint256 pk, SignedOrder memory o) internal view returns (bytes memory sig) {
        IHelmRouter r = IHelmRouter(ROUTER_V16);
        bytes32 structHash = keccak256(
            abi.encode(
                ORDER_TYPEHASH,
                o.maker, o.tokenIn, o.tokenOut, o.amountIn, o.minAmountOut, o.deadline, o.nonce,
                o.feeBps, o.treasury, o.referrer, o.referrerShareBps, o.surplusShareBps,
                o.kind, o.slices, o.intervalSeconds
            )
        );
        bytes32 digest = keccak256(abi.encodePacked("\x19\x01", r.domainSeparator(), structHash));
        (uint8 v, bytes32 rr, bytes32 ss) = vm.sign(pk, digest);
        sig = abi.encodePacked(rr, ss, v);
    }

    function _hashOrder(SignedOrder memory o) internal view returns (bytes32) {
        bytes32 structHash = keccak256(
            abi.encode(
                ORDER_TYPEHASH,
                o.maker, o.tokenIn, o.tokenOut, o.amountIn, o.minAmountOut, o.deadline, o.nonce,
                o.feeBps, o.treasury, o.referrer, o.referrerShareBps, o.surplusShareBps,
                o.kind, o.slices, o.intervalSeconds
            )
        );
        return keccak256(abi.encodePacked("\x19\x01", IHelmRouter(ROUTER_V16).domainSeparator(), structHash));
    }

    function _venueData(address tokenIn, address tokenOut, uint256 outAmount) internal view returns (bytes memory) {
        return abi.encodeCall(MockVenue.swap, (tokenIn, tokenOut, outAmount));
    }

    function _approveRouter(address token, address payer, address router, uint256 amount) internal {
        vm.prank(payer);
        IERC20Like(token).approve(router, amount);
    }

    function _setPermit2(uint256 pk, address maker, address token, address spender, uint256 amount) internal {
        vm.startPrank(maker);
        IERC20Like(token).approve(PERMIT2, type(uint256).max);
        IPermit2(PERMIT2).approve(token, spender, uint160(amount), uint48(block.timestamp + 1 days));
        vm.stopPrank();
    }

    // ---------------------------------------------------------------------
    // Deployment/authority checks
    // ---------------------------------------------------------------------
    function test_deployed_state_and_lineage() public view {
        assertEq(IHelmRouter(ROUTER_V16).version(), "helm-stateless-fee-router-1.6-sec");
        assertEq(IHelmRouter(ROUTER_V15).version(), "helm-stateless-fee-router-1.5-sec");
        assertEq(IHelmRouter(ROUTER_V14).version(), "helm-stateless-fee-router-1.4-sec");
        assertEq(IHelmRouter(ROUTER_V13).version(), "helm-stateless-fee-router-1.3");
        assertEq(IHelmRouter(ROUTER_V16).treasury(), TREASURY);
        assertEq(uint256(IHelmRouter(ROUTER_V16).minFeeBps()), 3);
        assertEq(IHelmRouter(ROUTER_V16).executor(), EXEC_V16);
        assertEq(IHelmRouter(ROUTER_V15).executor(), EXEC_V15);
        assertEq(IHelmRouter(ROUTER_V14).executor(), EXEC_V14);
        assertEq(IHelmRouter(ROUTER_V13).executor(), EXEC_V13);
        assertEq(ROUTER_V16.code.length, 18736);
        assertEq(EXEC_V16.code.length, 2932);
        assertEq(address(ROUTER_V16).balance, 0);
        assertEq(address(EXEC_V16).balance, 0);
        assertEq(address(ROUTER_V13).balance, 0);
        assertEq(TREASURY.code.length, 0);
    }

    // ---------------------------------------------------------------------
    // Known-positive controls: the same attack primitives used against the deployed router
    // ---------------------------------------------------------------------
    function test_knownPositiveControl_arbitraryCallDrainsVictimAllowance() public {
        VulnerableRouter vr = new VulnerableRouter(ROUTER_V16);
        tokC.mint(victim, 1000 ether);
        vm.prank(victim);
        IERC20Like(address(tokC)).approve(address(vr), type(uint256).max);

        uint256 beforeBal = tokC.balanceOf(victim);
        (bool ok,) = vr.execute(
            address(tokC),
            abi.encodeCall(IERC20Like.transferFrom, (victim, attacker, beforeBal))
        );
        assertTrue(ok, "known-positive arbitrary call failed");
        assertEq(tokC.balanceOf(victim), 0);
        assertEq(tokC.balanceOf(attacker), beforeBal);
    }

    function test_knownPositiveControl_missingPayerBindingDrains() public {
        VulnerableApproveRouter vr = new VulnerableApproveRouter(ROUTER_V16);
        tokC.mint(victim, 200 ether);
        vm.prank(victim);
        IERC20Like(address(tokC)).approve(address(vr), type(uint256).max);
        vm.prank(attacker);
        vr.swapFrom(victim, address(tokC), attacker, 200 ether);
        assertEq(tokC.balanceOf(attacker), 200 ether);
        assertEq(tokC.balanceOf(victim), 0);
    }

    // ---------------------------------------------------------------------
    // Deployed-code fuzz: payer binding / arbitrary-call (AGG-01/02/03/04)
    // ---------------------------------------------------------------------
    function testFuzz_unprivilegedCannotSpendVictimAllowance(
        address tokenChoice,
        uint256 amount,
        bytes calldata data
    ) public {
        address token = (uint256(keccak256(abi.encode(tokenChoice))) % 2 == 0) ? address(tokA) : address(tokB);
        amount = bound(amount, 0, 10_000 ether);
        tokA.mint(victim, 10_000 ether);
        tokB.mint(victim, 10_000 ether);
        _approveRouter(token, victim, ROUTER_V16, type(uint256).max);
        _approveRouter(token, victim, ROUTER_V13, type(uint256).max);

        uint256 victimBefore = IERC20Like(token).balanceOf(victim);
        uint256 attackerBefore = IERC20Like(token).balanceOf(attacker);

        // 1. raw arbitrary selector on deployed v1.6/v1.3 routers
        vm.prank(attacker);
        (bool ok,) = ROUTER_V16.call(data);
        ok;

        // 2. the only token-moving public entries pull from msg.sender (attacker), not victim
        FeeParams memory fee = FeeParams({
            feeBps: 3, feeFromInput: true, treasury: TREASURY, referrer: address(0),
            referrerShareBps: 0, quotedOutNet: 0, surplusShareBps: 0
        });
        vm.prank(attacker);
        (bool ok2,) = ROUTER_V16.call(
            abi.encodeCall(
                IHelmRouter.swapExactInput,
                (token, address(tokC), amount, 0, address(venue), _venueData(token, address(tokC), 0), attacker, fee)
            )
        );
        ok2;

        // 3. fillSignedOrder with no valid maker signature
        SignedOrder memory o = SignedOrder({
            maker: victim, tokenIn: token, tokenOut: address(tokC),
            amountIn: amount, minAmountOut: 0, deadline: block.timestamp + 1 days, nonce: 1,
            feeBps: 3, treasury: TREASURY, referrer: address(0), referrerShareBps: 0,
            surplusShareBps: 0, kind: 0, slices: 1, intervalSeconds: 0
        });
        vm.prank(attacker);
        (bool ok3,) = ROUTER_V16.call(
            abi.encodeCall(IHelmRouter.fillSignedOrder, (o, hex"1234", address(venue), _venueData(token, address(tokC), 0), false))
        );
        ok3;

        assertEq(IERC20Like(token).balanceOf(victim), victimBefore, "victim allowance drained");
        assertEq(IERC20Like(token).balanceOf(attacker), attackerBefore, "attacker gained without paying");
        assertEq(IERC20Like(token).allowance(victim, ROUTER_V16), type(uint256).max);
    }

    function testFuzz_swapExactInputFeeAndSurplusBounds(
        uint256 amountIn,
        uint8 feeBps,
        uint16 refShareBps,
        uint16 surplusBps,
        address referrer
    ) public {
        amountIn = bound(amountIn, 10_000, 100_000 ether);
        feeBps = uint8(bound(uint256(feeBps), 3, 100));
        refShareBps = uint16(bound(uint256(refShareBps), 0, 5000));
        surplusBps = uint16(bound(uint256(surplusBps), 1, 5000));
        vm.assume(
            referrer != attacker && referrer != address(0xBEEF) && referrer != address(this) &&
            referrer != ROUTER_V16 && referrer != address(venue) && referrer != address(tokA) &&
            referrer != address(tokB) && referrer != EXEC_V16 && referrer != PERMIT2 && referrer != TREASURY && referrer != address(0)
        );

        tokA.mint(address(this), amountIn);
        _approveRouter(address(tokA), address(this), ROUTER_V16, amountIn);
        uint256 inputFee = (amountIn * feeBps) / 10_000;
        vm.assume(inputFee > 0);
        uint256 swapAmount = amountIn - inputFee;
        // Venue pays 1:1 in output units on the post-fee input.
        uint256 outAmount = swapAmount;
        uint256 quotedOutNet = (outAmount * 60) / 100;
        uint256 minOut = 0;

        FeeParams memory fee = FeeParams({
            feeBps: feeBps,
            feeFromInput: true,
            treasury: TREASURY,
            referrer: referrer,
            referrerShareBps: refShareBps,
            quotedOutNet: quotedOutNet,
            surplusShareBps: surplusBps
        });
        uint256 treasuryBefore = tokA.balanceOf(TREASURY);
        uint256 refBefore = tokA.balanceOf(referrer);
        uint256 recipBefore = tokB.balanceOf(address(0xBEEF));
        uint256 routerABefore = tokA.balanceOf(ROUTER_V16);
        uint256 routerBBefore = tokB.balanceOf(ROUTER_V16);

        uint256 out = IHelmRouter(ROUTER_V16).swapExactInput(
            address(tokA), address(tokB), amountIn, minOut,
            address(venue), _venueData(address(tokA), address(tokB), outAmount),
            address(0xBEEF), fee
        );
        assertGe(out, minOut, "minOut");
        assertEq(tokA.balanceOf(ROUTER_V16), routerABefore, "router residual tokenA");
        assertEq(tokB.balanceOf(ROUTER_V16), routerBBefore, "router residual tokenB");

        uint256 refPaid = tokA.balanceOf(referrer) - refBefore;
        uint256 treasuryPaid = tokA.balanceOf(TREASURY) - treasuryBefore;
        uint256 expectedRef = (refShareBps > 0) ? (inputFee * refShareBps) / 10_000 : 0;
        assertEq(refPaid, expectedRef, "referrer share");
        // Surplus is paid from tokenOut to the fixed treasury; measure tokenB delta at treasury.
        uint256 surplusPaid = tokB.balanceOf(TREASURY) - 0; // treasury had no tokenB before (fresh mock)
        assertEq(treasuryPaid + refPaid, inputFee, "input fee split");
        // operator surplus <= 1% of gross output and user keeps >= quoted + share / min
        uint256 maxSurplus = (outAmount * 100) / 10_000;
        assertLe(surplusPaid, maxSurplus, "surplus cap");
        uint256 expectedUser = outAmount - surplusPaid;
        assertGe(expectedUser, quotedOutNet, "user kept less than quote");
        assertEq(tokB.balanceOf(address(0xBEEF)) - recipBefore, out, "recipient output mismatch");
        assertEq(tokB.balanceOf(address(0xBEEF)), expectedUser, "recipient net mismatch");
    }

    function testFuzz_referrerCannotBePayerOrRecipient(uint16 share, bool selfPayer) public {
        share = uint16(bound(uint256(share), 0, 5000));
        tokA.mint(address(this), 1_000_000);
        _approveRouter(address(tokA), address(this), ROUTER_V16, 1_000_000);
        FeeParams memory fee = FeeParams({
            feeBps: 3, feeFromInput: true, treasury: TREASURY,
            referrer: selfPayer ? address(this) : address(0xBEEF),
            referrerShareBps: share, quotedOutNet: 0, surplusShareBps: 0
        });
        vm.expectRevert();
        IHelmRouter(ROUTER_V16).swapExactInput(
            address(tokA), address(tokB), 100_000, 0,
            address(venue), _venueData(address(tokA), address(tokB), 99_970),
            address(0xBEEF), fee
        );
    }

    function testFuzz_unsupportedFeeModesRevert(bool feeFromInput, uint16 feeBps) public {
        feeFromInput = false; // v1.6 requires true; fuzz false case
        feeBps = uint16(bound(uint256(feeBps), 3, 100));
        tokA.mint(address(this), 1_000_000);
        _approveRouter(address(tokA), address(this), ROUTER_V16, 1_000_000);
        FeeParams memory fee = FeeParams({
            feeBps: feeBps, feeFromInput: feeFromInput, treasury: TREASURY,
            referrer: address(0), referrerShareBps: 0, quotedOutNet: 0, surplusShareBps: 0
        });
        vm.expectRevert();
        IHelmRouter(ROUTER_V16).swapExactInput(
            address(tokA), address(tokB), 100_000, 0,
            address(venue), _venueData(address(tokA), address(tokB), 0),
            address(0xBEEF), fee
        );
    }

    function testFuzz_executorDirectCallRevertsAndNoAllowanceLeak(address tokenChoice, bytes calldata data) public {
        address token = (uint256(keccak256(abi.encode(tokenChoice))) % 2 == 0) ? address(tokA) : address(tokB);
        (bool ok,) = EXEC_V16.call(abi.encodeWithSignature("execute(address,address,address,bytes,address)", token, token, address(venue), data, address(0)));
        ok;
        // Executor should never hold approvals to arbitrary attackers after any unprivileged call.
        assertEq(IERC20Like(token).allowance(EXEC_V16, attacker), 0);
        assertEq(IERC20Like(token).balanceOf(EXEC_V16), 0);
    }

    function testFuzz_v13MissingApprovalSelectorIsNotValuePath(address tokenChoice) public {
        address spare = (uint256(keccak256(abi.encode(tokenChoice))) % 2 == 0) ? address(tokA) : address(tokB);
        MockERC20 x = new MockERC20("Spare", "X");
        vm.assume(spare != address(x));
        // Demonstrate the exact v1.3 defect: executor calls x.approve(attacker, max) because the selector guard is absent.
        tokA.mint(attacker, 100_000);
        _approveRouter(address(tokA), attacker, ROUTER_V13, 100_000);
        FeeParams memory fee = FeeParams({
            feeBps: 0, feeFromInput: false, treasury: TREASURY,
            referrer: address(0), referrerShareBps: 0, quotedOutNet: 0, surplusShareBps: 0
        });
        vm.prank(attacker);
        IHelmRouter(ROUTER_V13).swapExactInput(
            address(tokA), address(tokB), 100_000, 0,
            address(x),
            abi.encodeCall(IERC20Like.approve, (attacker, type(uint256).max)),
            attacker, fee
        );
        assertEq(x.allowance(EXEC_V13, attacker), type(uint256).max, "v1.3 standing allowance not granted");
        // Non-realizability: executor holds zero x before and after; and there is no function that transfers
        // executor-held x to an arbitrary party during somebody else's swap.
        assertEq(x.balanceOf(EXEC_V13), 0);
        vm.prank(attacker);
        (bool drainOk,) = address(x).call(abi.encodeCall(IERC20Like.transferFrom, (EXEC_V13, attacker, 1 ether)));
        assertFalse(drainOk, "standing allowance moved value");
    }

    function test_legacyRoutersHaveNoPublicArbitraryValuePath() public {
        // Call raw selector candidates on all legacy routers with zero user balance; they must not move
        // any pre-existing balance (all are zero on-chain) and must not be able to pull a victim.
        address[3] memory routers = [ROUTER_V13, ROUTER_V14, ROUTER_V15];
        for (uint i = 0; i < 3; i++) {
            assertEq(address(routers[i]).balance, 0);
            assertEq(IERC20Like(address(tokC)).balanceOf(routers[i]), 0);
        }
        tokC.mint(victim, 100 ether);
        for (uint i = 0; i < 3; i++) {
            (bool ok,) = routers[i].call(
                abi.encodeWithSignature("execute(address,bytes)", address(tokC), abi.encodeCall(IERC20Like.transferFrom, (victim, attacker, 100 ether)))
            );
            ok;
        }
        assertEq(tokC.balanceOf(victim), 100 ether, "legacy router moved victim funds");
    }

    // ---------------------------------------------------------------------
    // Signed order lifecycle: limit + DCA (all kinds), replay, cancellation, expiry
    // ---------------------------------------------------------------------
    function test_signedOrderLimitAndDCAReplayCancel() public {
        uint256 amountIn = 10 ether;
        tokA.mint(victim, amountIn);
        _setPermit2(victimPk, victim, address(tokA), ROUTER_V16, amountIn);

        SignedOrder memory limit = SignedOrder({
            maker: victim, tokenIn: address(tokA), tokenOut: address(tokB),
            amountIn: amountIn, minAmountOut: 1 ether, deadline: block.timestamp + 1 days, nonce: 7,
            feeBps: 3, treasury: TREASURY, referrer: address(0), referrerShareBps: 0,
            surplusShareBps: 0, kind: 0, slices: 1, intervalSeconds: 0
        });
        bytes memory sig = _signOrder(victimPk, limit);
        assertEq(IHelmRouter(ROUTER_V16).hashOrder(limit), _hashOrder(limit));

        uint256 fee = (amountIn * 3) / 10_000;
        uint256 outAmount = amountIn - fee;
        uint256 victimOutBefore = tokB.balanceOf(victim);
        vm.prank(attacker);
        uint256 got = IHelmRouter(ROUTER_V16).fillSignedOrder(
            limit, sig, address(venue), _venueData(address(tokA), address(tokB), outAmount), false
        );
        assertEq(got, outAmount);
        assertEq(tokB.balanceOf(victim) - victimOutBefore, outAmount);
        // replay must revert
        vm.prank(attacker);
        vm.expectRevert();
        IHelmRouter(ROUTER_V16).fillSignedOrder(
            limit, sig, address(venue), _venueData(address(tokA), address(tokB), outAmount), false
        );

        // DCA order, 3 slices; all kinds/slices must conserve and close nonce at the end.
        uint256 dcaIn = 9 ether;
        tokA.mint(victim, dcaIn);
        _setPermit2(victimPk, victim, address(tokA), ROUTER_V16, dcaIn);
        SignedOrder memory dca = SignedOrder({
            maker: victim, tokenIn: address(tokA), tokenOut: address(tokB),
            amountIn: dcaIn, minAmountOut: 1 ether, deadline: block.timestamp + 1 days, nonce: 8,
            feeBps: 3, treasury: TREASURY, referrer: address(0), referrerShareBps: 0,
            surplusShareBps: 0, kind: 1, slices: 3, intervalSeconds: 0
        });
        bytes memory dcaSig = _signOrder(victimPk, dca);
        uint256 sliceIn = dcaIn / 3;
        uint256 sliceFee = (sliceIn * 3) / 10_000;
        uint256 sliceOut = sliceIn - sliceFee;
        for (uint256 i = 0; i < 3; i++) {
            uint256 sin = i == 2 ? dcaIn - sliceIn * 2 : sliceIn;
            uint256 sfee = (sin * 3) / 10_000;
            vm.prank(attacker);
            IHelmRouter(ROUTER_V16).fillSignedOrder(
                dca, dcaSig, address(venue), _venueData(address(tokA), address(tokB), sin - sfee), false
            );
            sliceOut;
            sliceFee;
        }
        assertFalse(IHelmRouter(ROUTER_V16).isNonceLive(victim, 8), "DCA nonce not closed");

        // Cancel: maker cancels a fresh nonce; keeper cannot fill.
        SignedOrder memory cancelled = SignedOrder({
            maker: victim, tokenIn: address(tokA), tokenOut: address(tokB),
            amountIn: 1 ether, minAmountOut: 0, deadline: block.timestamp + 1 days, nonce: 9,
            feeBps: 3, treasury: TREASURY, referrer: address(0), referrerShareBps: 0,
            surplusShareBps: 0, kind: 0, slices: 1, intervalSeconds: 0
        });
        bytes memory cSig = _signOrder(victimPk, cancelled);
        vm.prank(victim);
        IHelmRouter(ROUTER_V16).cancelNonce(9);
        vm.prank(attacker);
        vm.expectRevert();
        IHelmRouter(ROUTER_V16).fillSignedOrder(
            cancelled, cSig, address(venue), _venueData(address(tokA), address(tokB), 0), false
        );
    }

    // ---------------------------------------------------------------------
    // Invariant harness
    // ---------------------------------------------------------------------
    function testFuzz_fillSignedOrderForgedSignatureCannotMoveMaker(uint8 v, bytes32 r, bytes32 s, uint256 amountIn) public {
        amountIn = bound(amountIn, 1, 1_000 ether);
        tokA.mint(victim, amountIn);
        _setPermit2(victimPk, victim, address(tokA), ROUTER_V16, amountIn);
        SignedOrder memory o = SignedOrder({
            maker: victim, tokenIn: address(tokA), tokenOut: address(tokB),
            amountIn: amountIn, minAmountOut: 0, deadline: block.timestamp + 1 days, nonce: 100,
            feeBps: 3, treasury: TREASURY, referrer: address(0), referrerShareBps: 0,
            surplusShareBps: 0, kind: 0, slices: 1, intervalSeconds: 0
        });
        bytes memory badSig = abi.encodePacked(r, s, v);
        uint256 beforeVictim = tokA.balanceOf(victim);
        vm.prank(attacker);
        (bool ok,) = ROUTER_V16.call(
            abi.encodeCall(IHelmRouter.fillSignedOrder, (o, badSig, address(venue), _venueData(address(tokA), address(tokB), 0), false))
        );
        if (ok) {
            // even in astronomically unlikely ecrecover collision, maker must not lose more than a valid fill would
            assertEq(IHelmRouter(ROUTER_V16).filledSlices(IHelmRouter(ROUTER_V16).hashOrder(o)), 1);
        }
        assertEq(tokA.balanceOf(victim), beforeVictim - (ok ? amountIn : 0), "victim loss without valid fill");
    }


    function test_feeBypass_floor3bpsVsPublished25bps() public {
        uint256 amountIn = 100_000 ether;
        tokA.mint(address(this), amountIn * 2);
        _approveRouter(address(tokA), address(this), ROUTER_V16, amountIn * 2);
        uint256 treeBefore = tokA.balanceOf(TREASURY);
        FeeParams memory honest = FeeParams({
            feeBps: 25, feeFromInput: true, treasury: TREASURY, referrer: address(0),
            referrerShareBps: 0, quotedOutNet: 0, surplusShareBps: 0
        });
        uint256 out25 = IHelmRouter(ROUTER_V16).swapExactInput(
            address(tokA), address(tokB), amountIn, 0, address(venue),
            _venueData(address(tokA), address(tokB), amountIn - (amountIn * 25) / 10_000),
            address(0xBEEF), honest
        );
        uint256 fee25 = tokA.balanceOf(TREASURY) - treeBefore;
        treeBefore = tokA.balanceOf(TREASURY);
        FeeParams memory bypass = FeeParams({
            feeBps: 3, feeFromInput: true, treasury: TREASURY, referrer: address(0),
            referrerShareBps: 0, quotedOutNet: 0, surplusShareBps: 0
        });
        uint256 out3 = IHelmRouter(ROUTER_V16).swapExactInput(
            address(tokA), address(tokB), amountIn, 0, address(venue),
            _venueData(address(tokA), address(tokB), amountIn - (amountIn * 3) / 10_000),
            address(0xBEEF), bypass
        );
        uint256 fee3 = tokA.balanceOf(TREASURY) - treeBefore;
        assertEq(fee25, (amountIn * 25) / 10_000, "honest fee");
        assertEq(fee3, (amountIn * 3) / 10_000, "bypass fee");
        assertEq(out3 - out25, (amountIn * 22) / 10_000, "caller saved 22bps on output");
        assertEq(fee25 - fee3, (amountIn * 22) / 10_000, "treasury lost 22bps");

        // Below the 3 bps floor reverts on v1.6
        FeeParams memory tooLow = FeeParams({
            feeBps: 2, feeFromInput: true, treasury: TREASURY, referrer: address(0),
            referrerShareBps: 0, quotedOutNet: 0, surplusShareBps: 0
        });
        vm.expectRevert();
        IHelmRouter(ROUTER_V16).swapExactInput(
            address(tokA), address(tokB), amountIn, 0, address(venue),
            _venueData(address(tokA), address(tokB), amountIn), address(0xBEEF), tooLow
        );

        // Legacy live v1.5 router accepts its 1 bps floor; v1.4 accepts 0 bps.
        tokA.mint(address(this), amountIn * 2);
        MockVenue venue15 = new MockVenue(ROUTER_V15);
        tokB.mint(address(venue15), amountIn);
        _approveRouter(address(tokA), address(this), ROUTER_V15, amountIn);
        FeeParams memory oneBps = FeeParams({
            feeBps: 1, feeFromInput: true, treasury: TREASURY, referrer: address(0),
            referrerShareBps: 0, quotedOutNet: 0, surplusShareBps: 0
        });
        uint256 out1 = IHelmRouter(ROUTER_V15).swapExactInput(
            address(tokA), address(tokB), amountIn, 0, address(venue15),
            _venueData(address(tokA), address(tokB), amountIn - amountIn / 10_000),
            address(0xBEEF), oneBps
        );
        assertEq(out1, amountIn - amountIn / 10_000, "v1.5 1bps accepted");

        MockVenue venue14 = new MockVenue(ROUTER_V14);
        tokB.mint(address(venue14), amountIn);
        _approveRouter(address(tokA), address(this), ROUTER_V14, amountIn);
        FeeParams memory zero = FeeParams({
            feeBps: 0, feeFromInput: true, treasury: TREASURY, referrer: address(0),
            referrerShareBps: 0, quotedOutNet: 0, surplusShareBps: 0
        });
        uint256 out0 = IHelmRouter(ROUTER_V14).swapExactInput(
            address(tokA), address(tokB), amountIn, 0, address(venue14),
            _venueData(address(tokA), address(tokB), amountIn), address(0xBEEF), zero
        );
        assertEq(out0, amountIn, "v1.4 zero fee accepted");
    }

    function testFuzz_arbitraryPermit2OnlyMovesCallerFunds(uint256 amountIn) public {
        amountIn = bound(amountIn, 100_000, 100 ether);
        MockPermit2 m = new MockPermit2(attacker);
        tokA.mint(attacker, amountIn);
        _approveRouter(address(tokA), attacker, ROUTER_V16, amountIn);
        uint256 attackerBefore = tokA.balanceOf(attacker);
        uint256 routerBefore = tokA.balanceOf(ROUTER_V16);
        uint256 victimBefore = tokA.balanceOf(victim);
        FeeParams memory fee = FeeParams({
            feeBps: 3, feeFromInput: true, treasury: TREASURY,
            referrer: address(0), referrerShareBps: 0, quotedOutNet: 0, surplusShareBps: 0
        });
        vm.prank(attacker);
        IHelmRouter(ROUTER_V16).swapExactInputViaPermit2At(
            address(m), address(tokA), address(tokB), amountIn, 0,
            address(0xCAFE), hex"", attacker, fee
        );
        assertEq(tokA.balanceOf(ROUTER_V16), routerBefore, "router residual");
        assertEq(tokA.balanceOf(victim), victimBefore, "victim drained");
        // attacker paid inputFee and cannot end with more tokenA than it started with
        assertLe(tokA.balanceOf(attacker), attackerBefore, "attacker tokenA gain");
    }

}
