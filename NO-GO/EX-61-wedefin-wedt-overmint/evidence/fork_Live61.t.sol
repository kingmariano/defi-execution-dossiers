// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";

interface IERC20X { function balanceOf(address) external view returns (uint256); }
interface IManagerX {
    function totalRankSum() external view returns (uint256);
    function getRankingList() external view returns (address[] memory);
    function getTraderScore(address) external view returns (uint256);
    function getNPoints() external view returns (uint256);
}
interface ITreasuryX is IERC20X {
    function depositRewardFee() external payable;
    function depositGeneralFee() external payable;
    function redeem(uint256 amount) external returns (uint256);
    function totalSupply() external view returns (uint256);
}
interface IProFactoryX {
    function createProPortfolio() external;
    function getUserPortfolioAddress(address) external view returns (address);
}
interface IVaultX is IERC20X {
    function owner() external view returns (address);
    function deposit(uint256 assets, address receiver) external returns (uint256);
    function rankMe() external;
    function totalAssets() external view returns (uint256);
}
interface IUSDCX is IERC20X { function approve(address spender, uint256 amount) external returns (bool); }

contract MockFixedTreasury {
    mapping(address => uint256) internal bal;
    uint256 public totalSupply;
    function balanceOf(address a) external view returns (uint256) { return bal[a]; }
    function depositRewardFee() external payable { bal[msg.sender] += msg.value; totalSupply += msg.value; }
    function redeem(uint256 amount) external returns (uint256) {
        require(bal[msg.sender] >= amount, "bal");
        bal[msg.sender] -= amount; totalSupply -= amount;
        payable(msg.sender).transfer(amount); return amount;
    }
}

contract Live61Test is Test {
    receive() external payable {}
    address constant FACTORY = 0xe68bf377f1F702c92e7104882d73Db7eA94D9b45;
    address constant MANAGER = 0xd0cEFCeaa5743F8c5232A8BF03CdEfB72dA1310E;
    address constant TREASURY = 0x9b2AE23A9693475f0588E09e814d6977821c1492;
    address constant USDC = 0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913;
    address constant TOP = 0xCe700A0D5D4D423fcC1e7BE8faDd9025edFE45e3;
    uint256 constant LIVE_BLOCK = 73555784;
    uint256 constant GAS_PRICE = 6_000_000; // 0.006 gwei live eth_gasPrice
    uint256 constant ETH_USD_1E8 = 147892807070; // Base Chainlink ETH/USD 2026-12-22

    function _best() internal view returns (address best, uint256 bestScore, uint256 sum, uint256 T, address[] memory rl) {
        IManagerX m = IManagerX(MANAGER);
        T = m.totalRankSum();
        rl = m.getRankingList();
        for (uint256 i; i < rl.length; i++) {
            uint256 s = m.getTraderScore(rl[i]);
            sum += s;
            if (s > bestScore) { bestScore = s; best = rl[i]; }
        }
    }

    function test_live_state() public view {
        (address best, uint256 bestScore, uint256 sum, uint256 T, address[] memory rl) = _best();
        require(block.number == LIVE_BLOCK, "wrong block");
        require(bestScore > T, "top outranks stale T");
        require(sum > T, "sum outranks stale T");
        require(rl.length == 7, "ranking len");
        // harness asserts via require; log values not needed for view; emit via non-view? use assertions only
        best; bestScore; sum;
    }

    function test_live_top_rank_overmint() public {
        (address best, uint256 bestScore, , uint256 T, ) = _best();
        require(best == TOP, "top");
        require(bestScore > T, "stale");
        uint256 bal = TREASURY.balance;
        uint256 X = (bal * T * 98) / (100 * (9 * bestScore) / 10);
        require(X > 1e6, "X");
        vm.deal(best, X);
        uint256 beforeEth = best.balance;
        uint256 beforeW = ITreasuryX(TREASURY).balanceOf(best);
        uint256 beforeSupply = ITreasuryX(TREASURY).totalSupply();
        uint256 g0 = gasleft();
        vm.prank(best);
        ITreasuryX(TREASURY).depositRewardFee{value: X}();
        uint256 gDeposit = g0 - gasleft();
        uint256 minted = ITreasuryX(TREASURY).balanceOf(best) - beforeW;
        uint256 mintedAll = ITreasuryX(TREASURY).totalSupply() - beforeSupply;
        g0 = gasleft();
        vm.prank(best);
        ITreasuryX(TREASURY).redeem(minted);
        uint256 gRedeem = g0 - gasleft();
        uint256 profit = best.balance - beforeEth;
        uint256 gasCost = (gDeposit + gRedeem) * GAS_PRICE;
        uint256 net = profit - gasCost;
        emit log_named_uint("LIVE_BLOCK", block.number);
        emit log_named_uint("totalRankSum", T);
        emit log_named_uint("bestScore", bestScore);
        emit log_named_uint("treasuryBal", bal);
        emit log_named_uint("X", X);
        emit log_named_uint("mintedToTop", minted);
        emit log_named_uint("mintedAll", mintedAll);
        emit log_named_uint("grossProfitWei", profit);
        emit log_named_uint("gasDeposit", gDeposit);
        emit log_named_uint("gasRedeem", gRedeem);
        emit log_named_uint("gasCostWei", gasCost);
        emit log_named_uint("netProfitWei", net);
        emit log_named_uint("grossProfitUsd1e8", profit * ETH_USD_1E8 / 1e18);
        emit log_named_uint("netProfitUsd1e8", net * ETH_USD_1E8 / 1e18);
        require(minted > X, "overmint");
        require(net > 0, "top account net positive at live gas");
    }

    function test_live_fresh_attacker_gas_and_net() public {
        address attacker = address(0xBEEF1234);
        IProFactoryX f = IProFactoryX(FACTORY);
        IManagerX m = IManagerX(MANAGER);
        deal(USDC, attacker, 10e6);
        uint256 gSetup0 = gasleft();
        vm.startPrank(attacker);
        f.createProPortfolio();
        address vaultAddr = f.getUserPortfolioAddress(attacker);
        IVaultX v = IVaultX(vaultAddr);
        IUSDCX(USDC).approve(vaultAddr, type(uint256).max);
        v.deposit(1e6, attacker);
        uint256 n = m.getNPoints();
        for (uint256 i = 1; i < n; i++) {
            vm.warp(block.timestamp + 10);
            v.deposit(100, attacker);
        }
        v.rankMe();
        vm.stopPrank();
        uint256 gSetup = gSetup0 - gasleft();
        uint256 score = m.getTraderScore(attacker);
        uint256 T = m.totalRankSum();
        uint256 bal = TREASURY.balance;
        uint256 X = (bal * T) / score;
        vm.deal(attacker, X);
        uint256 beforeEth = attacker.balance;
        uint256 beforeW = ITreasuryX(TREASURY).balanceOf(attacker);
        uint256 gExec0 = gasleft();
        vm.startPrank(attacker);
        ITreasuryX(TREASURY).depositRewardFee{value: X}();
        uint256 minted = ITreasuryX(TREASURY).balanceOf(attacker) - beforeW;
        ITreasuryX(TREASURY).redeem(minted);
        vm.stopPrank();
        uint256 gExec = gExec0 - gasleft();
        uint256 gross = attacker.balance - beforeEth;
        uint256 gasCost = (gSetup + gExec) * GAS_PRICE;
        uint256 net = gross > gasCost ? gross - gasCost : 0;
        emit log_named_uint("LIVE_BLOCK", block.number);
        emit log_named_uint("nPoints", n);
        emit log_named_uint("freshScore", score);
        emit log_named_uint("totalRankSum", T);
        emit log_named_uint("treasuryBal", bal);
        emit log_named_uint("X", X);
        emit log_named_uint("freshMinted", minted);
        emit log_named_uint("freshGrossWei", gross);
        emit log_named_uint("gasSetup", gSetup);
        emit log_named_uint("gasExec", gExec);
        emit log_named_uint("gasCostWei", gasCost);
        emit log_named_int("netAfterGasSignedWei", int256(gross) - int256(gasCost));
        emit log_named_uint("freshGrossUsd1e8", gross * ETH_USD_1E8 / 1e18);
        emit log_named_uint("gasCostUsd1e8", gasCost * ETH_USD_1E8 / 1e18);
        require(minted > X, "fresh overmint");
        require(gross > 0, "gross positive");
        // At live gas price, gas exceeds gross (decisive negative net)
        require(gasCost > gross, "fresh path negative at live gas");
    }

    function test_unranked_caller_negative_control() public {
        address stranger = address(0xCAFE);
        vm.deal(stranger, 1e12);
        uint256 before = stranger.balance;
        vm.prank(stranger);
        ITreasuryX(TREASURY).depositRewardFee{value: 1e12}();
        uint256 w = ITreasuryX(TREASURY).balanceOf(stranger);
        emit log_named_uint("strangerMinted", w);
        emit log_named_uint("strangerEthDelta", before - stranger.balance);
        require(w == 0, "unranked caller gets no WEDT");
        require(stranger.balance < before, "unranked caller loses ETH");
    }

    function test_fixed_1to1_negative_control() public {
        MockFixedTreasury fixedT = new MockFixedTreasury();
        vm.deal(address(this), 1 ether);
        uint256 beforeEth = address(this).balance;
        fixedT.depositRewardFee{value: 0.01 ether}();
        uint256 minted = fixedT.balanceOf(address(this));
        fixedT.redeem(minted);
        emit log_named_uint("fixedMinted", minted);
        require(minted == 0.01 ether, "1:1");
        require(address(this).balance == beforeEth, "no profit");
    }

    function test_fewer_points_attempt() public {
        address attacker = address(0xBEEF5678);
        IProFactoryX f = IProFactoryX(FACTORY);
        deal(USDC, attacker, 10e6);
        vm.startPrank(attacker);
        f.createProPortfolio();
        address vaultAddr = f.getUserPortfolioAddress(attacker);
        IVaultX v = IVaultX(vaultAddr);
        IUSDCX(USDC).approve(vaultAddr, type(uint256).max);
        v.deposit(1e6, attacker);
        vm.warp(block.timestamp + 10);
        v.deposit(100, attacker);
        vm.warp(block.timestamp + 10);
        v.deposit(100, attacker);
        try v.rankMe() {
            emit log_string("rankMe with 3 points SUCCEEDED");
            emit log_named_uint("score3", IManagerX(MANAGER).getTraderScore(attacker));
        } catch {
            emit log_string("rankMe with 3 points REVERTED");
        }
        vm.stopPrank();
    }
}
