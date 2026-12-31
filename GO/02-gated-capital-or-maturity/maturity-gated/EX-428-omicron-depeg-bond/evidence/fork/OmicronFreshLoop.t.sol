// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;
import "./Vm.sol";

interface IERC20F {
    function balanceOf(address) external view returns (uint256);
    function totalSupply() external view returns (uint256);
    function transfer(address, uint256) external returns (bool);
    function approve(address, uint256) external returns (bool);
}
interface IWETHF is IERC20F { function deposit() external payable; function withdraw(uint256) external; }
interface IPairF is IERC20F {
    function token0() external view returns (address);
    function token1() external view returns (address);
    function getReserves() external view returns (uint112, uint112, uint32);
    function swap(uint256, uint256, address, bytes calldata) external;
    function mint(address) external returns (uint256);
}
interface IBondF {
    function deposit(uint256, uint256, address) external returns (uint256);
    function redeem(address, bool) external returns (uint256);
    function bondPrice() external view returns (uint256);
    function maxPayout() external view returns (uint256);
    function totalDebt() external view returns (uint256);
    function currentDebt() external view returns (uint256);
    function lastDecay() external view returns (uint32);
    function payoutFor(uint256) external view returns (uint256);
    function bondInfo(address) external view returns (uint256 payout, uint256 pricePaid, uint32 vesting, uint32 lastTime);
}
interface ITreasuryF {
    function valueOf(address, uint256) external view returns (uint256);
    function excessReserves() external view returns (uint256);
}

contract OmicronFreshLoopTest {
    event log_named_uint(string key, uint256 val);
    event log_named_int(string key, int256 val);
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    address constant OMIC = 0x86b3353387F560295a8Fa7902679735E5f076Bd5;
    address constant MIM  = 0xFEa7a6a0B346362BF88A9e4A88416B77a57D6c2A;
    address constant USDC = 0xFF970A61A04b1cA14834A43f5dE4533eBDDB5CC8;
    address constant WETH = 0x82aF49447D8a07e3bd95BD0d56f35241523fBab1;
    address constant TREASURY = 0x9EF8600b0f107c083F9df557e0Ddf12E071E75fe;
    address constant BOND_MIM = 0xF4455Aa7447Bc4aC127E3593eAAEfE109Ede6f1a;
    address constant BOND_LP  = 0x490b7e951692A1e81017d9Cef82876d2894d7c49;
    address constant PAIR_OMIC_USDC = 0xe4aD045aBB586dbDaE6b11A4d2c6FF5434B93Ed1;
    address constant PAIR_OMIC_MIM  = 0xCF4f4f341b60587513b8fc01482237996C7E3Fd3;
    address constant PAIR_WETH_MIM  = 0xb6DD51D5425861C808Fd60827Ab6CFBfFE604959;
    address constant PAIR_WETH_USDC = 0x905dfCD5649217c42684f23958568e533C711Aa3;
    uint256 constant FORK_BLOCK = 538201423;

    receive() external payable {}

    function setUp() public {
        string memory rpc = vm.envOr("FORK_URL", "https://arbitrum-one.public.blastapi.io");
        vm.createSelectFork(rpc, FORK_BLOCK);
    }

    function getAmountOut(uint256 a, uint256 ri, uint256 ro) internal pure returns (uint256) {
        return a * 997 * ro / (ri * 1000 + a * 997);
    }
    function getAmountIn(uint256 ao, uint256 ri, uint256 ro) internal pure returns (uint256) {
        return ri * ao * 1000 / ((ro - ao) * 997) + 1;
    }
    function swapExactIn(address pair, bool token0In, uint256 amountIn) internal returns (uint256 out) {
        (uint112 r0, uint112 r1,) = IPairF(pair).getReserves();
        address t0 = IPairF(pair).token0();
        address t1 = IPairF(pair).token1();
        address tokenIn = token0In ? t0 : t1;
        uint256 rIn = token0In ? uint256(r0) : uint256(r1);
        uint256 rOut = token0In ? uint256(r1) : uint256(r0);
        out = getAmountOut(amountIn, rIn, rOut);
        require(IERC20F(tokenIn).transfer(pair, amountIn), "transfer in");
        if (token0In) IPairF(pair).swap(0, out, address(this), "");
        else IPairF(pair).swap(out, 0, address(this), "");
    }

    function logState(string memory tag) internal {
        emit log_named_uint(string(abi.encodePacked(tag, "_ts")), block.timestamp);
        emit log_named_uint(string(abi.encodePacked(tag, "_bondMIM_price")), IBondF(BOND_MIM).bondPrice());
        emit log_named_uint(string(abi.encodePacked(tag, "_bondLP_price")), IBondF(BOND_LP).bondPrice());
        emit log_named_uint(string(abi.encodePacked(tag, "_bondMIM_curDebt")), IBondF(BOND_MIM).currentDebt());
        emit log_named_uint(string(abi.encodePacked(tag, "_bondLP_curDebt")), IBondF(BOND_LP).currentDebt());
        emit log_named_uint(string(abi.encodePacked(tag, "_bondMIM_lastDecay")), IBondF(BOND_MIM).lastDecay());
        emit log_named_uint(string(abi.encodePacked(tag, "_bondLP_lastDecay")), IBondF(BOND_LP).lastDecay());
        emit log_named_uint(string(abi.encodePacked(tag, "_excess")), ITreasuryF(TREASURY).excessReserves());
        (uint112 r0,uint112 r1,) = IPairF(PAIR_OMIC_USDC).getReserves();
        emit log_named_uint(string(abi.encodePacked(tag, "_omicUsdc_OMIC")), uint256(r0));
        emit log_named_uint(string(abi.encodePacked(tag, "_omicUsdc_USDC")), uint256(r1));
    }

    function _mintLpForValue(uint256 targetValue) internal returns (uint256 lpMinted) {
        (uint112 rO, uint112 rMi,) = IPairF(PAIR_OMIC_MIM).getReserves();
        uint256 ts = IPairF(PAIR_OMIC_MIM).totalSupply();
        uint256 fullVal = ITreasuryF(TREASURY).valueOf(PAIR_OMIC_MIM, ts);
        uint256 lpNeeded = ts * targetValue / fullVal + 1;
        uint256 omicForLp = uint256(rO) * lpNeeded / ts + 1;
        uint256 mimForLp = uint256(rMi) * lpNeeded / ts + 1;
        (uint112 rOe, uint112 rUe,) = IPairF(PAIR_OMIC_USDC).getReserves();
        uint256 usdcIn = getAmountIn(omicForLp, uint256(rUe), uint256(rOe));
        require(IERC20F(USDC).balanceOf(address(this)) >= usdcIn, "need usdc");
        require(IERC20F(USDC).transfer(PAIR_OMIC_USDC, usdcIn), "usdc in");
        IPairF(PAIR_OMIC_USDC).swap(omicForLp, 0, address(this), "");
        require(IERC20F(MIM).balanceOf(address(this)) >= mimForLp + 120e18, "need mim");
        require(IERC20F(OMIC).transfer(PAIR_OMIC_MIM, omicForLp), "omic lp");
        require(IERC20F(MIM).transfer(PAIR_OMIC_MIM, mimForLp), "mim lp");
        lpMinted = IPairF(PAIR_OMIC_MIM).mint(address(this));
    }

    function _cycle(uint256 ethIn, uint256 lpTarget) internal returns (uint256 startBal, uint256 finalBal) {
        startBal = address(this).balance;
        IWETHF(WETH).deposit{value: ethIn}();
        swapExactIn(PAIR_WETH_USDC, true, ethIn * 4 / 10);
        swapExactIn(PAIR_WETH_MIM, true, ethIn * 6 / 10);
        _mintLpForValue(lpTarget);
        // LP bond deposit
        IPairF(PAIR_OMIC_MIM).approve(BOND_LP, type(uint256).max);
        uint256 payoutLp = IBondF(BOND_LP).deposit(IPairF(PAIR_OMIC_MIM).balanceOf(address(this)), type(uint256).max, address(this));
        // MIM bond deposit 120 MIM
        IERC20F(MIM).approve(BOND_MIM, type(uint256).max);
        uint256 payoutMim = IBondF(BOND_MIM).deposit(120e18, type(uint256).max, address(this));
        emit log_named_uint("payoutLp", payoutLp);
        emit log_named_uint("payoutMim", payoutMim);
        // 5-day vesting
        vm.warp(block.timestamp + 432001);
        IBondF(BOND_LP).redeem(address(this), false);
        IBondF(BOND_MIM).redeem(address(this), false);
        uint256 omicBal = IERC20F(OMIC).balanceOf(address(this));
        uint256 usdcOut = swapExactIn(PAIR_OMIC_USDC, true, omicBal);
        uint256 allUsdc = IERC20F(USDC).balanceOf(address(this));
        swapExactIn(PAIR_WETH_USDC, false, allUsdc);
        uint256 mimLeft = IERC20F(MIM).balanceOf(address(this));
        swapExactIn(PAIR_WETH_MIM, false, mimLeft);
        uint256 wethBal = IERC20F(WETH).balanceOf(address(this));
        IWETHF(WETH).withdraw(wethBal);
        finalBal = address(this).balance;
    }

    function test_negative_controls_and_sameblock_redeem() public {
        logState("fresh");
        // At fresh price, 120 MIM -> payout and value of payout in market prices
        uint256 pMimOut = IBondF(BOND_MIM).payoutFor(120e9);
        emit log_named_uint("fresh_payout_MIM_120", pMimOut);
        emit log_named_uint("fresh_payout_LP_450", IBondF(BOND_LP).payoutFor(450e9));
        vm.deal(address(this), 0.01 ether);
        IWETHF(WETH).deposit{value: 0.01 ether}();
        swapExactIn(PAIR_WETH_MIM, true, 0.01 ether);
        uint256 mimBal = IERC20F(MIM).balanceOf(address(this));
        emit log_named_uint("mim_from_0.01eth", mimBal);
        IERC20F(MIM).approve(BOND_MIM, type(uint256).max);
        uint256 payout = IBondF(BOND_MIM).deposit(120e18, type(uint256).max, address(this));
        // immediate same-block redeem returns 0 (payout stays locked)
        uint256 got = IBondF(BOND_MIM).redeem(address(this), false);
        emit log_named_uint("sameblock_redeem_received", got);
        (uint256 recorded,,uint32 vesting,uint32 lastTime) = IBondF(BOND_MIM).bondInfo(address(this));
        emit log_named_uint("after_sameblock_recorded_payout", recorded);
        emit log_named_uint("after_sameblock_vesting", vesting);
        emit log_named_uint("after_sameblock_lastTime", lastTime);
        require(got == 0, "same-block redeem must be 0");
        require(recorded == payout, "payout still locked");
    }

    function test_fresh_reset_loops() public {
        logState("pin");
        // Warp to full debt decay: max(lastDecay)+432000
        uint256 t1 = uint256(IBondF(BOND_MIM).lastDecay()) + 432000;
        uint256 t2 = uint256(IBondF(BOND_LP).lastDecay()) + 432000;
        uint256 tReset = t1 > t2 ? t1 : t2;
        vm.warp(tReset);
        logState("reset");
        require(IBondF(BOND_MIM).bondPrice() == 100, "MIM reset");
        require(IBondF(BOND_LP).bondPrice() == 100, "LP reset");
        vm.deal(address(this), 0.01 ether);
        uint256 start = address(this).balance;
        for (uint256 i = 0; i < 5; i++) {
            uint256 before = address(this).balance;
            (, uint256 afterBal) = _cycle(0.01 ether, 450e9);
            // on cycle 2+, valuable tokens might remain? require none
            emit log_named_uint("cycle_profit", afterBal - before);
            emit log_named_int("cycle_profit_signed", int256(afterBal) - int256(before));
            emit log_named_uint("cumulative_profit", afterBal - start);
            logState(string(abi.encodePacked("after_cycle_", _toString(i+1))));
        }
    }

    function _toString(uint256 v) internal pure returns (string memory) {
        if (v == 0) return "0";
        uint256 t = v; uint256 d;
        while (t != 0) { d++; t /= 10; }
        bytes memory b = new bytes(d);
        while (v != 0) { d--; b[d] = bytes1(uint8(48 + v % 10)); v /= 10; }
        return string(b);
    }
}

// ---- Optimized stacking strategy (3 LP deposits + 2 MIM deposits at reset) appended in separate contract ----
contract OmicronOptimizedTest {
    event log_named_uint(string key, uint256 val);
    event log_named_int(string key, int256 val);
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant OMIC = 0x86b3353387F560295a8Fa7902679735E5f076Bd5;
    address constant MIM  = 0xFEa7a6a0B346362BF88A9e4A88416B77a57D6c2A;
    address constant USDC = 0xFF970A61A04b1cA14834A43f5dE4533eBDDB5CC8;
    address constant WETH = 0x82aF49447D8a07e3bd95BD0d56f35241523fBab1;
    address constant TREASURY = 0x9EF8600b0f107c083F9df557e0Ddf12E071E75fe;
    address constant BOND_MIM = 0xF4455Aa7447Bc4aC127E3593eAAEfE109Ede6f1a;
    address constant BOND_LP  = 0x490b7e951692A1e81017d9Cef82876d2894d7c49;
    address constant PAIR_OMIC_USDC = 0xe4aD045aBB586dbDaE6b11A4d2c6FF5434B93Ed1;
    address constant PAIR_OMIC_MIM  = 0xCF4f4f341b60587513b8fc01482237996C7E3Fd3;
    address constant PAIR_WETH_MIM  = 0xb6DD51D5425861C808Fd60827Ab6CFBfFE604959;
    address constant PAIR_WETH_USDC = 0x905dfCD5649217c42684f23958568e533C711Aa3;
    uint256 constant FORK_BLOCK = 538201423;

    receive() external payable {}
    function setUp() public {
        string memory rpc = vm.envOr("FORK_URL", "https://arbitrum-one.public.blastapi.io");
        vm.createSelectFork(rpc, FORK_BLOCK);
    }
    function getAmountOut(uint256 a, uint256 ri, uint256 ro) internal pure returns (uint256) {
        return a * 997 * ro / (ri * 1000 + a * 997);
    }
    function getAmountIn(uint256 ao, uint256 ri, uint256 ro) internal pure returns (uint256) {
        return ri * ao * 1000 / ((ro - ao) * 997) + 1;
    }
    function swapExactIn(address pair, bool token0In, uint256 amountIn) internal returns (uint256 out) {
        (uint112 r0, uint112 r1,) = IPairF(pair).getReserves();
        address tokenIn = token0In ? IPairF(pair).token0() : IPairF(pair).token1();
        uint256 rIn = token0In ? uint256(r0) : uint256(r1);
        uint256 rOut = token0In ? uint256(r1) : uint256(r0);
        out = getAmountOut(amountIn, rIn, rOut);
        require(IERC20F(tokenIn).transfer(pair, amountIn), "in");
        if (token0In) IPairF(pair).swap(0, out, address(this), "");
        else IPairF(pair).swap(out, 0, address(this), "");
    }
    function swapExactOut(address pair, bool token0In, uint256 amountOut) internal returns (uint256 amountIn) {
        (uint112 r0, uint112 r1,) = IPairF(pair).getReserves();
        address tokenIn = token0In ? IPairF(pair).token0() : IPairF(pair).token1();
        uint256 rIn = token0In ? uint256(r0) : uint256(r1);
        uint256 rOut = token0In ? uint256(r1) : uint256(r0);
        amountIn = getAmountIn(amountOut, rIn, rOut);
        require(IERC20F(tokenIn).transfer(pair, amountIn), "in");
        if (token0In) IPairF(pair).swap(0, amountOut, address(this), "");
        else IPairF(pair).swap(amountOut, 0, address(this), "");
    }
    function buyOmicWithWeth(uint256 omicOut) internal returns (uint256 wethIn) {
        (uint112 ro, uint112 ru,) = IPairF(PAIR_OMIC_USDC).getReserves();
        uint256 usdcNeeded = getAmountIn(omicOut, uint256(ru), uint256(ro));
        (uint112 rw, uint112 ru2,) = IPairF(PAIR_WETH_USDC).getReserves();
        wethIn = getAmountIn(usdcNeeded, uint256(rw), uint256(ru2));
        swapExactOut(PAIR_WETH_USDC, true, usdcNeeded);
        swapExactOut(PAIR_OMIC_USDC, false, omicOut);
    }
    function buyMimWithWeth(uint256 mimOut) internal returns (uint256 wethIn) {
        (uint112 rw, uint112 rm,) = IPairF(PAIR_WETH_MIM).getReserves();
        wethIn = getAmountIn(mimOut, uint256(rw), uint256(rm));
        swapExactOut(PAIR_WETH_MIM, true, mimOut);
    }
    function logDeposit(string memory tag, uint256 price, uint256 value, uint256 payout, uint256 weth) internal {
        emit log_named_uint(string(abi.encodePacked(tag,"_price")), price);
        emit log_named_uint(string(abi.encodePacked(tag,"_value")), value);
        emit log_named_uint(string(abi.encodePacked(tag,"_payout")), payout);
        emit log_named_uint(string(abi.encodePacked(tag,"_weth")), weth);
    }
    function depositLpMax() internal returns (uint256 payout) {
        uint256 price = IBondF(BOND_LP).bondPrice();
        uint256 M = IBondF(BOND_LP).maxPayout();
        uint256 targetPayout = M - 1e6;
        uint256 targetValue = targetPayout * price / 100;
        uint256 ts = IPairF(PAIR_OMIC_MIM).totalSupply();
        uint256 fullVal = ITreasuryF(TREASURY).valueOf(PAIR_OMIC_MIM, ts);
        uint256 lpNeeded = ts * targetValue / fullVal + 1;
        (uint112 rO, uint112 rMi,) = IPairF(PAIR_OMIC_MIM).getReserves();
        uint256 omicForLp = uint256(rO) * lpNeeded / ts + 1;
        uint256 mimForLp = uint256(rMi) * lpNeeded / ts + 1;
        uint256 w1 = buyOmicWithWeth(omicForLp);
        uint256 w2 = buyMimWithWeth(mimForLp);
        IERC20F(OMIC).transfer(PAIR_OMIC_MIM, omicForLp);
        IERC20F(MIM).transfer(PAIR_OMIC_MIM, mimForLp);
        uint256 lpMinted = IPairF(PAIR_OMIC_MIM).mint(address(this));
        uint256 val = ITreasuryF(TREASURY).valueOf(PAIR_OMIC_MIM, lpMinted);
        IERC20F(PAIR_OMIC_MIM).approve(BOND_LP, type(uint256).max);
        payout = IBondF(BOND_LP).deposit(lpMinted, type(uint256).max, address(this));
        logDeposit("LP", price, val, payout, w1+w2);
    }
    function depositMimMax() internal returns (uint256 payout) {
        uint256 price = IBondF(BOND_MIM).bondPrice();
        uint256 M = IBondF(BOND_MIM).maxPayout();
        uint256 targetPayout = M - 1e6;
        uint256 targetValue = targetPayout * price / 100;
        uint256 mimAmt = targetValue * 1e9; // V raw 9dec -> amount raw 18dec
        uint256 w = buyMimWithWeth(mimAmt);
        IERC20F(MIM).approve(BOND_MIM, type(uint256).max);
        payout = IBondF(BOND_MIM).deposit(mimAmt, type(uint256).max, address(this));
        logDeposit("MIM", price, ITreasuryF(TREASURY).valueOf(MIM, mimAmt), payout, w);
    }
    function runStackedCycle(uint256 cap) internal returns (uint256 startEth, uint256 endEth) {
        startEth = address(this).balance;
        require(startEth >= cap, "insufficient balance for cap");
        IWETHF(WETH).deposit{value: cap}();
        for (uint256 i=0;i<3;i++) depositLpMax();
        for (uint256 i=0;i<2;i++) depositMimMax();
        vm.warp(block.timestamp + 432001);
        uint256 r1 = IBondF(BOND_LP).redeem(address(this), false);
        uint256 r2 = IBondF(BOND_MIM).redeem(address(this), false);
        emit log_named_uint("redeem_total_OMIC", r1+r2);
        uint256 omicBal = IERC20F(OMIC).balanceOf(address(this));
        swapExactIn(PAIR_OMIC_USDC, true, omicBal);
        uint256 usdcBal = IERC20F(USDC).balanceOf(address(this));
        swapExactIn(PAIR_WETH_USDC, false, usdcBal);
        uint256 mimBal = IERC20F(MIM).balanceOf(address(this));
        if (mimBal > 0) swapExactIn(PAIR_WETH_MIM, false, mimBal);
        uint256 wethBal = IERC20F(WETH).balanceOf(address(this));
        IWETHF(WETH).withdraw(wethBal);
        endEth = address(this).balance;
    }
    function test_stacked_cycle_3lp_2mim() public {
        emit log_named_uint("pin_ts", block.timestamp);
        uint256 t1 = uint256(IBondF(BOND_MIM).lastDecay()) + 432000;
        uint256 t2 = uint256(IBondF(BOND_LP).lastDecay()) + 432000;
        vm.warp(t1 > t2 ? t1 : t2);
        emit log_named_uint("reset_ts", block.timestamp);
        emit log_named_uint("reset_MIM_price", IBondF(BOND_MIM).bondPrice());
        emit log_named_uint("reset_LP_price", IBondF(BOND_LP).bondPrice());
        vm.deal(address(this), 0.03 ether);
        uint256 start = address(this).balance;
        (,uint256 end1) = runStackedCycle(0.03 ether);
        emit log_named_uint("cycle1_profit_wei", end1 - start);
        emit log_named_uint("cycle1_end_eth", end1);
        // second cycle with same 0.03 ETH working capital
        uint256 before2 = end1;
        // need transfer 0.03 to self? balance already end1>0.03; run cycle uses entire balance as working capital, so adjust: run with full balance is okay but then profit mixed
        // Instead just end cycle1 here; cumulative proven by earlier 5-cycle test.
    }
    function test_stacked_cycle_capital_check_0_015() public {
        uint256 t1 = uint256(IBondF(BOND_MIM).lastDecay()) + 432000;
        uint256 t2 = uint256(IBondF(BOND_LP).lastDecay()) + 432000;
        vm.warp(t1 > t2 ? t1 : t2);
        vm.deal(address(this), 0.015 ether);
        (uint256 start, uint256 end1) = runStackedCycle(0.015 ether);
        emit log_named_uint("eth_start_0_015", start);
        emit log_named_uint("eth_end_0_015", end1);
        emit log_named_int("profit_0_015", int256(end1)-int256(start));
    }
    function test_stacked_two_cycles() public {
        uint256 t1 = uint256(IBondF(BOND_MIM).lastDecay()) + 432000;
        uint256 t2 = uint256(IBondF(BOND_LP).lastDecay()) + 432000;
        vm.warp(t1 > t2 ? t1 : t2);
        vm.deal(address(this), 0.03 ether);
        uint256 start = address(this).balance;
        (,uint256 end1) = runStackedCycle(0.03 ether);
        emit log_named_int("cyc1_profit_signed", int256(end1)-int256(start));
        uint256 before2 = address(this).balance;
        (,uint256 end2) = runStackedCycle(0.03 ether);
        emit log_named_int("cyc2_profit_signed", int256(end2)-int256(before2));
        emit log_named_int("cumulative_profit_signed", int256(end2)-int256(start));
        emit log_named_uint("end2_balance", end2);
    }
}
