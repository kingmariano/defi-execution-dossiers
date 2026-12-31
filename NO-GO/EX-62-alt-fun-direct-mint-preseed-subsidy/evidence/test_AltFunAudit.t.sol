// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {Bonding} from "./altfun/Bonding.sol";
import {Token} from "./altfun/Token.sol";
import {Zap} from "./altfun/Zap.sol";
import {FeeVault} from "./altfun/FeeVault.sol";
import {LPLock} from "./altfun/LPLock.sol";
import {Factory} from "./altfun/Factory.sol";
import {Router} from "./altfun/Router.sol";
import {DeployHelper} from "./DeployHelper.sol";
import {MockHyperswapPair, MockHyperswapFactory} from "./mocks/MockHyperswapRouter.sol";
import {MockERC20} from "./mocks/MockERC20.sol";
import {MockLeveragedToken} from "./mocks/MockLeveragedToken.sol";

interface IVenue {
    function buy(uint256 usdcIn) external returns (uint256 tokensOut);
    function sell(uint256 tokenIn) external returns (uint256 usdcOut);
}

/// @dev Local wrapper for the deployed-equivalent Zap path.
contract ZapVenue is IVenue {
    Zap public immutable zap;
    address public immutable token;
    MockERC20 public immutable usdc;
    constructor(Zap z, address t, MockERC20 u) { zap = z; token = t; usdc = u; }
    function buy(uint256 usdcIn) external returns (uint256 tokensOut) {
        usdc.transferFrom(msg.sender, address(this), usdcIn);
        usdc.approve(address(zap), usdcIn);
        tokensOut = zap.buy(token, usdcIn, 0, address(0));
        IERC20(token).transfer(msg.sender, tokensOut);
    }
    function sell(uint256 tokenIn) external returns (uint256 usdcOut) {
        IERC20(token).transferFrom(msg.sender, address(this), tokenIn);
        IERC20(token).approve(address(zap), tokenIn);
        usdcOut = zap.sell(token, tokenIn, 0);
        usdc.transfer(msg.sender, usdcOut);
    }
}

/// @dev Known-positive control: injected sell bonus creates a profitable round-trip.
contract VulnVenue is IVenue {
    MockERC20 public immutable usdc;
    uint256 public tokensOut;
    constructor(MockERC20 u) { usdc = u; }
    function buy(uint256 usdcIn) external returns (uint256) {
        usdc.transferFrom(msg.sender, address(this), usdcIn);
        tokensOut = usdcIn;
        return tokensOut;
    }
    function sell(uint256 tokenIn) external returns (uint256) {
        // BUG: pays input + 1 wei (value creation)
        usdc.transfer(msg.sender, tokenIn + 1);
        return tokenIn + 1;
    }
}

/// @dev Known-positive control for PRD-05: public drain authority reachable after buyout.
contract VulnCurveDrain {
    mapping(address => uint256) public bal;
    uint256 public pot = 100 ether;
    bool public boughtOut;
    constructor() { bal[address(this)] = pot; }
    function buyTo100() external {
        bal[msg.sender] = 1000 ether;
        boughtOut = true;
    }
    function withdrawAuthority() external returns (uint256) {
        require(boughtOut, "not bought out");
        uint256 a = pot; pot = 0; bal[msg.sender] += a;
        return a;
    }
}

contract AltFunFuzzTest is DeployHelper {
    Zap public zap;
    address public fuzzToken;
    address public stranger = makeAddr("strangerFuzz");

    function setUp() public {
        _deployCore();
        Zap zapImpl = new Zap();
        bytes memory zapInit = abi.encodeCall(
            Zap.initialize, (address(bonding), address(usdc), address(hyperswapRouter), address(feeVault), 75, 75, 3333)
        );
        zap = Zap(address(new ERC1967Proxy(address(zapImpl), zapInit)));
        bonding.addRouter(address(zap));
        feeVault.addDepositor(address(zap));
        bonding.addRouter(creator);
        bonding.addRouter(trader);
        bonding.addRouter(trader2);
        usdc.mint(address(lt), 1_000_000 ether);

        Bonding.LaunchParams memory params = Bonding.LaunchParams({
            name: "AuditFuzz", ticker: "AFZ", description: "", image: "", urls: ["", "", ""],
            ltAddress: address(lt), salt: _mineVanitySalt(creator, "AuditFuzz", "AFZ")
        });
        uint256 seed = _defaultSeedUsdc();
        usdc.mint(creator, seed);
        vm.startPrank(creator);
        usdc.approve(address(zap), seed);
        fuzzToken = zap.createToken(params, seed);
        vm.stopPrank();
        vm.roll(block.number + bonding.LAUNCH_TRADING_DELAY_BLOCKS() + 1);
    }

    // ---- fuzz: Zap buy->sell roundtrip never profits, FeeVault backed, Zap no stranded USDC ----
    function testFuzz_zap_buy_sell_roundtrip(uint96 usdcIn) public {
        usdcIn = uint96(bound(uint256(usdcIn), 11e18, _mediumBuyUsdc()));
        address buyer = makeAddr("fuzzBuyer");
        usdc.mint(buyer, usdcIn);
        vm.startPrank(buyer);
        usdc.approve(address(zap), usdcIn);
        uint256 beforeBal = usdc.balanceOf(buyer);
        uint256 tokensOut = zap.buy(fuzzToken, usdcIn, 0, address(0));
        require(tokensOut > 0, "buy produced no tokens");
        IERC20(fuzzToken).approve(address(zap), tokensOut);
        uint256 usdcOut = zap.sell(fuzzToken, tokensOut, 0);
        uint256 afterBal = usdc.balanceOf(buyer);
        vm.stopPrank();
        require(afterBal <= beforeBal, "roundtrip must not profit");
        require(usdcOut <= usdcIn, "sell must not exceed buy");
        uint256 fbal = usdc.balanceOf(address(feeVault));
        require(fbal >= feeVault.totalAccruedCreator() + feeVault.protocolBalance(), "feeVault unbacked");
        require(usdc.balanceOf(address(zap)) == 0, "zap usdc not zero");
        require(IERC20(fuzzToken).balanceOf(address(zap)) == 0, "zap token not zero");
    }

    // ---- fuzz: direct Bonding curve roundtrip never profits ----
    function testFuzz_bonding_buy_sell_roundtrip(uint96 ltIn) public {
        ltIn = uint96(bound(uint256(ltIn), _ltForUsd(0.1 ether), _smallBuyLt()));
        lt.mintDirect(trader, ltIn);
        vm.startPrank(trader);
        lt.approve(address(curveRouter), ltIn);
        (uint256 tokensOut,) = bonding.buy(ltIn, fuzzToken, 0, trader);
        Token(fuzzToken).approve(address(curveRouter), tokensOut);
        uint256 ltBack = bonding.sell(tokensOut, fuzzToken, 0, trader);
        vm.stopPrank();
        require(ltBack <= ltIn, "curve roundtrip must not profit");
    }

    // ---- harness helper: same measurement on venue interface (also used by known-positive control) ----
    function _measureRoundTrip(IVenue venue, uint256 usdcIn, MockERC20 token) internal returns (int256) {
        usdc.mint(address(this), usdcIn);
        usdc.approve(address(venue), usdcIn);
        uint256 beforeBal = usdc.balanceOf(address(this));
        uint256 tOut = venue.buy(usdcIn);
        IERC20(address(token)).approve(address(venue), tOut);
        venue.sell(tOut);
        return int256(usdc.balanceOf(address(this))) - int256(beforeBal);
    }

    function test_known_positive_control_roundtrip() public {
        // Same harness, deployed-equivalent Zap: no profit
        ZapVenue good = new ZapVenue(zap, fuzzToken, usdc);
        int256 goodDelta = _measureRoundTrip(good, _smallBuyUsdc(), MockERC20(fuzzToken));
        require(goodDelta <= 0, "equivalent Zap venue must not profit");

        // Same harness, deliberately vulnerable venue: detected profit
        VulnVenue bad = new VulnVenue(usdc);
        usdc.mint(address(bad), 1);
        int256 badDelta = _measureRoundTrip(bad, 1 ether, MockERC20(fuzzToken));
        require(badDelta > 0, "known-positive injected-bug venue must be detected as profitable");
    }

    function _publicDrainSucceeds(address target) internal returns (bool) {
        (bool ok, bytes memory ret) = target.call(abi.encodeWithSignature("withdrawAuthority()"));
        return ok && ret.length >= 32 && abi.decode(ret, (uint256)) > 0;
    }

    function test_known_positive_control_curve_drain() public {
        // Known-positive: mock curve allows any buyer to drain after buying to 100%
        VulnCurveDrain bad = new VulnCurveDrain();
        bad.buyTo100();
        require(_publicDrainSucceeds(address(bad)), "vulnerable curve drain control must be detected");

        // Deployed-equivalent core exposes no such unprivileged authority
        require(!_publicDrainSucceeds(address(bonding)), "Bonding must not expose public drain");
        require(!_publicDrainSucceeds(address(zap)), "Zap must not expose public drain");
        require(!_publicDrainSucceeds(address(curveRouter)), "Router must not expose public drain");
    }

    // ---- local access control / initializer checks ----
    function test_local_access_control() public {
        vm.startPrank(stranger);
        (bool ok,) = address(bonding).call(abi.encodeWithSignature("addRouter(address)", stranger));
        require(!ok, "addRouter owner-gated");
        (ok,) = address(zap).call(abi.encodeWithSignature("setFees(uint256,uint256,uint256)", 1, 1, 1));
        require(!ok, "setFees owner-gated");
        (ok,) = address(feeVault).call(abi.encodeWithSignature("accrue(address,address,uint256,uint256,bool)", address(0), stranger, 1, 1, true));
        require(!ok, "accrue depositor-gated");
        (ok,) = address(lpLockContract).call(abi.encodeWithSignature("recordLock(address,address,uint256)", stranger, stranger, 1));
        require(!ok, "recordLock locker-gated");
        (ok,) = address(factory).call(abi.encodeWithSignature("createPair(address,address)", address(usdc), address(lt)));
        require(!ok, "createPair BONDING_ROLE-gated");
        (ok,) = address(curveRouter).call(abi.encodeWithSignature("setFactory(address)", stranger));
        require(!ok, "router setFactory owner-gated");
        (ok,) = address(bonding).call(abi.encodeWithSignature("initialize(address,address,address,address,address,address,uint256,address)", address(0), address(0), address(0), address(0), address(0), address(0), 1, address(0)));
        require(!ok, "Bonding cannot be reinitialized");
        (ok,) = address(zap).call(abi.encodeWithSignature("initialize(address,address,address,address,uint256,uint256,uint256)", address(0), address(0), address(0), address(0), 1, 1, 1));
        require(!ok, "Zap cannot be reinitialized");
        vm.stopPrank();
    }
}

contract AltFunGraduationTest is DeployHelper {
    address public tokenAddr;
    address public griefer = makeAddr("grieferGrad");
    address public stranger = makeAddr("strangerGrad");

    function setUp() public {
        _deployCore();
        bonding.addRouter(creator);
        bonding.addRouter(trader);
        bonding.addRouter(trader2);
        Bonding.LaunchParams memory params = Bonding.LaunchParams({
            name: "GradToken", ticker: "GRD", description: "", image: "", urls: ["", "", ""],
            ltAddress: address(lt), salt: _mineVanitySalt(creator, "GradToken", "GRD")
        });
        vm.prank(creator);
        (tokenAddr,) = bonding.launch(params, creator);
        vm.roll(block.number + bonding.LAUNCH_TRADING_DELAY_BLOCKS() + 1);

        _buyNoFinalize(tokenAddr, trader, _ltStageBeforeGraduation());
        lt.setExchangeRate(_ratePumpForStagedGraduation());
        _buyNoFinalize(tokenAddr, trader2, _ltGraduationTrigger());
        require(bonding.isGraduating(tokenAddr), "phase 1 did not fire");
    }

    function _buyNoFinalize(address token_, address buyer, uint256 ltAmount) internal {
        lt.mintDirect(buyer, ltAmount);
        vm.startPrank(buyer);
        lt.approve(address(curveRouter), ltAmount);
        bonding.buy(ltAmount, token_, 0, buyer);
        vm.stopPrank();
    }

    function _grieferMintPreSeed(address token_, uint256 reserveTokenAmt, uint256 reserveLtAmt) internal returns (address hyperPair) {
        MockHyperswapFactory hsFactory = MockHyperswapFactory(hyperswapRouter.factory());
        hyperPair = hsFactory.createPair(token_, address(lt));
        deal(token_, griefer, reserveTokenAmt);
        lt.mintDirect(griefer, reserveLtAmt);
        vm.startPrank(griefer);
        IERC20(token_).transfer(hyperPair, reserveTokenAmt);
        lt.transfer(hyperPair, reserveLtAmt);
        MockHyperswapPair(hyperPair).mint(griefer);
        vm.stopPrank();
    }

    function _lpValueAtCurveClose(address hyperPair, address token_, uint256 lp, uint256 tokensForLP, uint256 ltFromPair) internal view returns (uint256) {
        uint256 totalLp = MockHyperswapPair(hyperPair).totalSupply();
        if (totalLp == 0) return 0;
        (uint112 r0, uint112 r1,) = MockHyperswapPair(hyperPair).getReserves();
        bool tokenIs0 = MockHyperswapPair(hyperPair).token0() == token_;
        (uint256 reserveToken, uint256 reserveLt) = tokenIs0 ? (uint256(r0), uint256(r1)) : (uint256(r1), uint256(r0));
        uint256 claimToken = (lp * reserveToken) / totalLp;
        uint256 claimLt = (lp * reserveLt) / totalLp;
        return (claimToken * ltFromPair) / tokensForLP + claimLt;
    }

    function test_POC_direct_mint_subsidy_bound() public {
        (uint256 tokensForLP, uint256 ltFromPair,,) = bonding.pendingGraduation(tokenAddr);
        uint256 band = bonding.DIRECT_MINT_PRESEED_BPS();
        require(band == 1, "deployed band must be 1bp");
        uint256 reserveToken = (tokensForLP * band) / 10_000;
        uint256 reserveLt = 1;
        address hyperPair = _grieferMintPreSeed(tokenAddr, reserveToken, reserveLt);
        uint256 grieferLp = MockHyperswapPair(hyperPair).balanceOf(griefer);
        bonding.finalizeGraduation(tokenAddr);
        require(bonding.isGraduated(tokenAddr), "finalize");
        uint256 claimValue = _lpValueAtCurveClose(hyperPair, tokenAddr, grieferLp, tokensForLP, ltFromPair);
        uint256 depositValue = (reserveToken * ltFromPair) / tokensForLP + reserveLt;
        uint256 diff = claimValue > depositValue ? claimValue - depositValue : 0;
        emit log_named_uint("tokensForLP", tokensForLP);
        emit log_named_uint("ltFromPair", ltFromPair);
        emit log_named_uint("depositValueLtWei", depositValue);
        emit log_named_uint("claimValueLtWei", claimValue);
        emit log_named_uint("subsidyLtWei", diff);
        require(diff <= (ltFromPair * band) / 10_000 + 10, "bounded by 1bp");
    }

    // Fuzz hostile mint pre-seed shape space: finalize never bricks; pre-seeder P&L <= 0 at fair price (+rounding slack).
    function testFuzz_graduation_preseed_never_profits_never_bricks(uint256 seedMultiple, bool ltRich) public {
        seedMultiple = bound(seedMultiple, 1, 1000);
        (uint256 tokensForLP, uint256 ltFromPair,,) = bonding.pendingGraduation(tokenAddr);
        (uint256 reserveToken, uint256 reserveLt) = ltRich
            ? (tokensForLP, ltFromPair * seedMultiple)
            : (tokensForLP * seedMultiple, ltFromPair);
        address hyperPair = _grieferMintPreSeed(tokenAddr, reserveToken, reserveLt);
        uint256 grieferLp = MockHyperswapPair(hyperPair).balanceOf(griefer);
        bonding.finalizeGraduation(tokenAddr);
        require(bonding.isGraduated(tokenAddr), "finalize must never brick");
        require(MockHyperswapPair(hyperPair).balanceOf(address(lpLockContract)) > 0, "lpLock must hold LP");
        uint256 claimValue = _lpValueAtCurveClose(hyperPair, tokenAddr, grieferLp, tokensForLP, ltFromPair);
        uint256 depositValue = (reserveToken * ltFromPair) / tokensForLP + reserveLt;
        // Guardian M-02/P&L bound; integer rounding slack 1e9 wei-LT is negligible vs graduation scale.
        require(claimValue <= depositValue + 1e9, "pre-seeder LP claim must not exceed deposit");
    }

    function test_access_control_finalize_and_trigger() public {
        vm.prank(stranger);
        (bool ok,) = address(bonding).call(abi.encodeWithSignature("addRouter(address)", stranger));
        require(!ok, "owner-gated");
        vm.prank(stranger);
        (ok,) = address(bonding).call(abi.encodeWithSignature("setGraduationThresholdUsd(uint256)", 1));
        require(!ok, "threshold owner-gated");
    }
}

// ---- stateful invariant handler ----
contract AltFunInvariantHandler is Test {
    MockERC20 public usdc;
    MockLeveragedToken public lt;
    Zap public zap;
    address public token;
    uint256 public maxBuy;
    uint256 public spent;
    uint256 public received;

    constructor(MockERC20 u, MockLeveragedToken l, Zap z, address t, uint256 mb) {
        usdc = u; lt = l; zap = z; token = t; maxBuy = mb;
    }

    function roundTrip(uint96 amount) external {
        uint256 amt = bound(uint256(amount), 11e18, maxBuy);
        usdc.mint(address(this), amt);
        usdc.approve(address(zap), amt);
        uint256 beforeBal = usdc.balanceOf(address(this));
        uint256 tokensOut = zap.buy(token, amt, 0, address(0));
        uint256 used = beforeBal + amt - usdc.balanceOf(address(this));
        spent += used;
        IERC20(token).approve(address(zap), tokensOut);
        uint256 beforeSell = usdc.balanceOf(address(this));
        zap.sell(token, tokensOut, 0);
        received += usdc.balanceOf(address(this)) - beforeSell;
    }
}

contract AltFunInvariantTest is DeployHelper {
    Zap public zap;
    AltFunInvariantHandler public handler;
    address public fuzzToken;

    function setUp() public {
        _deployCore();
        Zap zapImpl = new Zap();
        bytes memory zapInit = abi.encodeCall(
            Zap.initialize, (address(bonding), address(usdc), address(hyperswapRouter), address(feeVault), 75, 75, 3333)
        );
        zap = Zap(address(new ERC1967Proxy(address(zapImpl), zapInit)));
        bonding.addRouter(address(zap));
        feeVault.addDepositor(address(zap));
        usdc.mint(address(lt), 1_000_000 ether);

        Bonding.LaunchParams memory params = Bonding.LaunchParams({
            name: "InvToken", ticker: "INV", description: "", image: "", urls: ["", "", ""],
            ltAddress: address(lt), salt: _mineVanitySalt(creator, "InvToken", "INV")
        });
        uint256 seed = _defaultSeedUsdc();
        usdc.mint(creator, seed);
        vm.startPrank(creator);
        usdc.approve(address(zap), seed);
        fuzzToken = zap.createToken(params, seed);
        vm.stopPrank();
        vm.roll(block.number + bonding.LAUNCH_TRADING_DELAY_BLOCKS() + 1);

        handler = new AltFunInvariantHandler(usdc, lt, zap, fuzzToken, _smallBuyUsdc() / 4);
        targetContract(address(handler));
    }

    function invariant_noUserProfit() public view {
        assertLe(handler.received(), handler.spent(), "aggregate sell proceeds must never exceed buy spend");
    }

    function invariant_feeVaultBacked() public view {
        assertGe(usdc.balanceOf(address(feeVault)), feeVault.totalAccruedCreator() + feeVault.protocolBalance(), "FeeVault must be fully backed");
    }

    function invariant_zapNoStrandedUsdc() public view {
        assertEq(usdc.balanceOf(address(zap)), 0, "Zap must hold no USDC after trades");
    }
}

// ---- pinned-block fork checks against deployed HyperEVM contracts ----
contract AltFunForkTest is Test {
    uint256 constant BLOCK = 54514660;
    address constant BONDING_PROXY = 0xb68811BcC0e4FcD825aA49F9453b065ddF752FcB;
    address constant BONDING_IMPL = 0xa86c98783D2ed24075BD22A699EFaf44941580Ec;
    address constant ZAP_PROXY = 0x693F12E9E6B35b34458793546065E8b08e0299d6;
    address constant ZAP_IMPL = 0xf457a883284851b1d92C07A098c2903B4D86c571;
    address constant FEEVAULT_PROXY = 0xb4894380282533A86cb241145fac54AaAc995F18;
    address constant FEEVAULT_IMPL = 0xEBE048d9478d2e6B9EDebb5030928326Af9BEfa2;
    address constant LPLOCK_PROXY = 0x8Deb9603d5F31471E993c23f73E4bDdB702a7476;
    address constant LPLOCK_IMPL = 0x5D4886E94160677C029Fcdb0e7c0734EBFA2B12f;
    address constant FACTORY = 0xd5E5Fef4cFeFb67bbA0aA1dc74B2Cd196B4786AC;
    address constant ROUTER = 0x70c7eC6f85B960379b7ee60Af72E0f419d915878;
    address constant SAFE = 0xA9117ef9cDd376087e0847d1D10E915EABbf8a43;
    address constant USDC = 0xb88339CB7199b77E23DB6E890353E22632Ba630f;
    bytes32 constant IMPL_SLOT = 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;
    address constant STRANGER = 0x000000000000000000000000000000000000bEEF;

    function setUp() public {
        vm.createSelectFork("https://rpc.hyperliquid.xyz/evm", BLOCK);
    }

    function test_deployed_proxy_impl_slots_and_state() public {
        assertEq(vm.load(BONDING_PROXY, IMPL_SLOT), bytes32(uint256(uint160(BONDING_IMPL))), "bonding impl");
        assertEq(vm.load(ZAP_PROXY, IMPL_SLOT), bytes32(uint256(uint160(ZAP_IMPL))), "zap impl");
        assertEq(address(Bonding(BONDING_PROXY).router()), ROUTER, "router");
        assertEq(address(Zap(ZAP_PROXY).bonding()), BONDING_PROXY, "zap bonding");
        assertEq(Factory(FACTORY).pairCount(), 7991, "pairCount pinned");
        assertTrue(Bonding(BONDING_PROXY).isRouter(ZAP_PROXY), "zap is router");
        assertTrue(LPLock(LPLOCK_PROXY).isLocker(BONDING_PROXY), "bonding is locker");
        assertEq(FeeVault(FEEVAULT_PROXY).feeTo(), SAFE, "feeTo safe");
        assertTrue(FeeVault(FEEVAULT_PROXY).isDepositor(ZAP_PROXY), "zap depositor");
        uint256 fbal = IERC20(USDC).balanceOf(FEEVAULT_PROXY);
        uint256 creatorBal = FeeVault(FEEVAULT_PROXY).totalAccruedCreator();
        uint256 protoBal = FeeVault(FEEVAULT_PROXY).protocolBalance();
        require(fbal >= creatorBal + protoBal, "FeeVault backed at pinned block");
        emit log_named_uint("feeVaultUsdc", fbal);
        emit log_named_uint("creatorAccrued", creatorBal);
        emit log_named_uint("protocolAccrued", protoBal);
        emit log_named_uint("pairCount", Factory(FACTORY).pairCount());
    }

    function test_deployed_unauthorized_calls_revert() public {
        (bool ok,) = BONDING_PROXY.call(abi.encodeWithSignature("addRouter(address)", STRANGER));
        require(!ok, "addRouter owner-gated");
        (ok,) = ZAP_PROXY.call(abi.encodeWithSignature("setFees(uint256,uint256,uint256)", 1, 1, 1));
        require(!ok, "setFees owner-gated");
        (ok,) = FEEVAULT_PROXY.call(abi.encodeWithSignature("accrue(address,address,uint256,uint256,bool)", address(0), STRANGER, 1, 1, true));
        require(!ok, "accrue depositor-gated");
        (ok,) = LPLOCK_PROXY.call(abi.encodeWithSignature("recordLock(address,address,uint256)", STRANGER, STRANGER, 1));
        require(!ok, "recordLock locker-gated");
        require(Bonding(BONDING_PROXY).owner() == SAFE, "bonding owner safe");
        require(Zap(ZAP_PROXY).owner() == SAFE, "zap owner safe");
        require(FeeVault(FEEVAULT_PROXY).owner() == SAFE, "feeVault owner safe");
        require(FeeVault(FEEVAULT_PROXY).pendingOwner() == address(0), "no pending owner");
    }
}
