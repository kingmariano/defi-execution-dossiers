// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Test.sol";

interface IERC20 {
    function balanceOf(address) external view returns (uint256);
    function totalSupply() external view returns (uint256);
    function approve(address, uint256) external returns (bool);
    function transfer(address, uint256) external returns (bool);
}
interface IUniV3Router {
    struct ExactInputSingleParams {
        address tokenIn;
        address tokenOut;
        uint24 fee;
        address recipient;
        uint256 deadline;
        uint256 amountIn;
        uint256 amountOutMinimum;
        uint160 sqrtPriceLimitX96;
    }
    function exactInputSingle(ExactInputSingleParams calldata params) external payable returns (uint256 amountOut);
}
interface IWETH is IERC20 {
    function deposit() external payable;
    function withdraw(uint256) external;
}
interface IDailyVesting {
    function stake(uint256) external;
    function claim() external;
    function lockPeriod() external view returns (uint256);
    function APY() external view returns (uint256);
    function isVestingStop() external view returns (bool);
    function totalVesting() external view returns (uint256);
    function accTotalVesting() external view returns (uint256);
}
interface IVault4 {
    function stake(uint256) external;
    function claim() external;
    function announce(uint256) external;
    function withdraw() external;
    function perSecondInterestRate() external view returns (uint256);
    function announceTimestamp() external view returns (uint256);
    function totalDeposited() external view returns (uint256);
    function totalWithdrawal() external view returns (uint256);
    function totalClaimed() external view returns (uint256);
}

contract EX419ForkTest is Test {
    address constant DEAI = 0x1495bc9e44Af1F8BCB62278D2bEC4540cF0C05ea;
    address constant WETH = 0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2;
    address constant ROUTER = 0xE592427A0AEce92De3Edee1F18E0157C05861564;
    address constant DAILY1 = 0x7AabE771aCcAa3F54a1B7c05d65c6E55d0Cd0Af6;
    address constant DAILY2 = 0x88062FE2751f3D5cEC18F6113A532A611632ae79;
    address constant DAILY3 = 0x8DBA1f564458dd46283ca3a4CDf6CA019963aB42;
    address constant VAULT4 = 0x68605AA964F25aC8c7C159331F9dF050321FDcc6;
    address constant POOL = 0x1385Fc1Fe0418ea0B4Fcf7Adc61FC7535AB7F80d;
    address constant ATTACKER = address(0xA11CE);

    string rpc = "https://ethereum-rpc.publicnode.com";
    uint256 constant PIN = 26746630;
    uint256 constant PIN_TS = 1798676171;
    uint256 constant GAS_PRICE = 366421561; // wei, eth_gasPrice at pin
    uint256 constant ETH_USD_1E8 = 160036000000; // Chainlink ETH/USD at pin = $1600.36

    uint256 snapshotId;

    function setUp() public {
        vm.createSelectFork(rpc, PIN);
        snapshotId = vm.snapshot();
    }

    function _reset() internal {
        vm.revertTo(snapshotId);
        vm.warp(PIN_TS);
        vm.deal(ATTACKER, 1000 ether);
    }

    function _buyDeai(uint256 ethIn) internal returns (uint256 deaiOut, uint256 gBuy) {
        uint256 g0 = gasleft();
        vm.startPrank(ATTACKER);
        IWETH(WETH).deposit{value: ethIn}();
        IERC20(WETH).approve(ROUTER, type(uint256).max);
        deaiOut = IUniV3Router(ROUTER).exactInputSingle(IUniV3Router.ExactInputSingleParams({
            tokenIn: WETH, tokenOut: DEAI, fee: 3000, recipient: ATTACKER,
            deadline: block.timestamp, amountIn: ethIn, amountOutMinimum: 0, sqrtPriceLimitX96: 0
        }));
        vm.stopPrank();
        gBuy = g0 - gasleft();
    }

    function _sellDeai(uint256 deaiIn) internal returns (uint256 wethOut, uint256 gSell) {
        uint256 g0 = gasleft();
        vm.startPrank(ATTACKER);
        IERC20(DEAI).approve(ROUTER, type(uint256).max);
        wethOut = IUniV3Router(ROUTER).exactInputSingle(IUniV3Router.ExactInputSingleParams({
            tokenIn: DEAI, tokenOut: WETH, fee: 3000, recipient: ATTACKER,
            deadline: block.timestamp, amountIn: deaiIn, amountOutMinimum: 0, sqrtPriceLimitX96: 0
        }));
        IWETH(WETH).withdraw(wethOut);
        vm.stopPrank();
        gSell = g0 - gasleft();
    }

    function _runDaily(address vault, uint256 ethIn, string memory tag) internal returns (uint256 ethOut, uint256 gasUsed, uint256 deaiStaked, uint256 deaiClaimed) {
        _reset();
        uint256 gTotal = 0;
        uint256 g;
        uint256 deaiOut;
        (deaiOut, g) = _buyDeai(ethIn); gTotal += g;
        deaiStaked = deaiOut;
        uint256 g0 = gasleft();
        vm.startPrank(ATTACKER);
        IERC20(DEAI).approve(vault, type(uint256).max);
        IDailyVesting(vault).stake(deaiOut);
        vm.stopPrank();
        gTotal += g0 - gasleft();
        uint256 lock = IDailyVesting(vault).lockPeriod();
        vm.warp(block.timestamp + lock + 1);
        uint256 b0 = IERC20(DEAI).balanceOf(ATTACKER);
        g0 = gasleft();
        vm.prank(ATTACKER);
        IDailyVesting(vault).claim();
        gTotal += g0 - gasleft();
        deaiClaimed = IERC20(DEAI).balanceOf(ATTACKER) - b0;
        uint256 wethOut; (wethOut, g) = _sellDeai(deaiClaimed); gTotal += g;
        // WETH was withdrawn to ATTACKER; read attacker ETH minus initial deal remainder
        uint256 attEth = ATTACKER.balance;
        // attacker was dealt 1000 ether; spent ethIn; so returned ETH = attEth - (1000 ether - ethIn)
        ethOut = attEth - (1000 ether - ethIn);
        gasUsed = gTotal;
        emit log_named_string("tag", tag);
        emit log_named_uint("eth_in_wei", ethIn);
        emit log_named_uint("deai_bought", deaiOut);
        emit log_named_uint("deai_claimed", deaiClaimed);
        emit log_named_uint("eth_out_wei", ethOut);
        emit log_named_uint("gross_gain_wei", ethOut > ethIn ? ethOut - ethIn : 0);
        emit log_named_uint("gross_loss_wei", ethOut < ethIn ? ethIn - ethOut : 0);
        emit log_named_uint("gas_used", gasUsed);
        uint256 gasCostWei = gasUsed * GAS_PRICE;
        emit log_named_uint("gas_cost_wei", gasCostWei);
        uint256 netWei = int256(ethOut) - int256(ethIn) - int256(gasCostWei) > 0 ? uint256(int256(ethOut) - int256(ethIn) - int256(gasCostWei)) : 0;
        emit log_named_uint("net_profit_wei", netWei);
        emit log_named_uint("net_profit_usd_1e8", netWei * ETH_USD_1E8 / 1e18);
        emit log_named_uint("gross_out_usd_1e8", ethOut * ETH_USD_1E8 / 1e18);
    }

    function test_compare_vaults_500usd() public {
        // $500 ~ 0.3124 ETH at $1600.36
        uint256 ethIn = 0.3124 ether;
        _runDaily(DAILY1, ethIn, "DAILY1_500usd");
        _runDaily(DAILY2, ethIn, "DAILY2_500usd");
        _runDaily(DAILY3, ethIn, "DAILY3_500usd");
    }

    function test_sweep_v3_sizes() public {
        uint256[11] memory sizes = [uint256(0.01 ether), 0.03 ether, 0.05 ether, 0.1 ether, 0.2 ether, 0.3124 ether, 0.5 ether, 1 ether, 2 ether, 3 ether, 5 ether];
        for (uint256 i = 0; i < sizes.length; i++) {
            _runDaily(DAILY3, sizes[i], string.concat("DAILY3_size_", vm.toString(i)));
        }
    }

    function test_v4_10pct_365d() public {
        _reset();
        uint256 ethIn = 0.3124 ether;
        (uint256 deaiOut, uint256 g) = _buyDeai(ethIn);
        uint256 gTotal = g;
        uint256 g0 = gasleft();
        vm.startPrank(ATTACKER);
        IERC20(DEAI).approve(VAULT4, type(uint256).max);
        IVault4(VAULT4).stake(deaiOut);
        vm.stopPrank();
        gTotal += g0 - gasleft();
        uint256 perSec = IVault4(VAULT4).perSecondInterestRate();
        uint256 delay = IVault4(VAULT4).announceTimestamp();
        // hold 1 year, claim reward, announce, wait delay, withdraw
        vm.warp(block.timestamp + 365 days);
        uint256 b0 = IERC20(DEAI).balanceOf(ATTACKER);
        g0 = gasleft(); vm.prank(ATTACKER); IVault4(VAULT4).claim(); gTotal += g0 - gasleft();
        g0 = gasleft(); vm.prank(ATTACKER); IVault4(VAULT4).announce(deaiOut); gTotal += g0 - gasleft();
        vm.warp(block.timestamp + delay + 1);
        g0 = gasleft(); vm.prank(ATTACKER); IVault4(VAULT4).withdraw(); gTotal += g0 - gasleft();
        uint256 deaiClaimed = IERC20(DEAI).balanceOf(ATTACKER) - b0 + deaiOut;
        // withdraw also returned principal to attacker inside, so balance difference b0.. includes reward+principal
        deaiClaimed = IERC20(DEAI).balanceOf(ATTACKER);
        ( , g) = _sellDeai(deaiClaimed); gTotal += g;
        uint256 ethOut = ATTACKER.balance - (1000 ether - ethIn);
        uint256 gasCostWei = gTotal * GAS_PRICE;
        int256 net = int256(ethOut) - int256(ethIn) - int256(gasCostWei);
        emit log_named_uint("v4_per_second_rate", perSec);
        emit log_named_uint("v4_announce_delay", delay);
        emit log_named_uint("v4_deai_bought", deaiOut);
        emit log_named_uint("v4_deai_final", deaiClaimed);
        emit log_named_uint("v4_eth_out_wei", ethOut);
        emit log_named_uint("v4_gas_used", gTotal);
        emit log_named_int("v4_net_profit_wei", net);
        emit log_named_int("v4_net_profit_usd_1e8", net * int256(ETH_USD_1E8) / 1e18);
    }


    function test_sweep_more_sizes() public {
        uint256[12] memory sizes = [uint256(0.015 ether), 0.02 ether, 0.025 ether, 0.04 ether, 6 ether, 8 ether, 10 ether, 12 ether, 15 ether, 20 ether, 25 ether, 30 ether];
        for (uint256 i = 0; i < sizes.length; i++) {
            _runDaily(DAILY3, sizes[i], string.concat("DAILY3_more_", vm.toString(i)));
        }
    }

    function test_owner_rescue_negative_control() public {
        _reset();
        address owner = 0xFA330efFB7E7ee28eF11e4D0460391E9fc4409e2;
        uint256 vaultBal = IERC20(DEAI).balanceOf(DAILY3);
        uint256 ownerBefore = IERC20(DEAI).balanceOf(owner);
        // unprivileged rescue must revert
        vm.prank(ATTACKER);
        (bool ok,) = DAILY3.call(abi.encodeWithSignature("rescueERC20Token(address,uint256,address)", DEAI, 1e18, ATTACKER));
        assertFalse(ok, "unprivileged rescue must revert");
        // owner rescue succeeds (proves owner can drain during lock)
        vm.prank(owner);
        (bool ok2,) = DAILY3.call(abi.encodeWithSignature("rescueERC20Token(address,uint256,address)", DEAI, 1e18, owner));
        assertTrue(ok2, "owner rescue must succeed");
        assertEq(IERC20(DEAI).balanceOf(owner) - ownerBefore, 1e18, "owner rescue amount");
        emit log_named_uint("vault_deai_before_rescue", vaultBal);
    }


    function test_recommended_sizes_with_conservative_gas() public {
        uint256[3] memory sizes = [uint256(0.02 ether), 0.3115 ether, 8 ether];
        for (uint256 i = 0; i < sizes.length; i++) {
            _reset();
            uint256 ethIn = sizes[i];
            (uint256 deaiOut, uint256 g) = _buyDeai(ethIn);
            uint256 gTotal = g;
            uint256 g0 = gasleft();
            vm.startPrank(ATTACKER);
            IERC20(DEAI).approve(DAILY3, type(uint256).max);
            IDailyVesting(DAILY3).stake(deaiOut);
            vm.stopPrank();
            gTotal += g0 - gasleft();
            vm.warp(block.timestamp + IDailyVesting(DAILY3).lockPeriod() + 1);
            uint256 b0 = IERC20(DEAI).balanceOf(ATTACKER);
            g0 = gasleft(); vm.prank(ATTACKER); IDailyVesting(DAILY3).claim(); gTotal += g0 - gasleft();
            uint256 deaiClaimed = IERC20(DEAI).balanceOf(ATTACKER) - b0;
            (, g) = _sellDeai(deaiClaimed); gTotal += g;
            uint256 ethOut = ATTACKER.balance - (1000 ether - ethIn);
            uint256 conservativeGas = 1_200_000 * GAS_PRICE;
            int256 net = int256(ethOut) - int256(ethIn) - int256(conservativeGas);
            emit log_named_uint("rec_eth_in_wei", ethIn);
            emit log_named_uint("rec_deai_bought", deaiOut);
            emit log_named_uint("rec_deai_claimed", deaiClaimed);
            emit log_named_uint("rec_eth_out_wei", ethOut);
            emit log_named_uint("rec_actual_gas", gTotal);
            emit log_named_int("rec_net_after_1p2m_gas_wei", net);
            emit log_named_int("rec_net_after_1p2m_gas_usd_1e8", net * int256(ETH_USD_1E8) / 1e18);
        }
    }

    function test_flashloan_hypotheses() public {
        // Read live provider balances at pin and check DEAI reserve / feasibility
        emit log_named_uint("deai_pool_balance", IERC20(DEAI).balanceOf(POOL));
        emit log_named_uint("deai_aave_pool_balance", IERC20(DEAI).balanceOf(0x87870Bca3F3fD6335C3F4ce8392D69350B4fA4E2));
        emit log_named_uint("deai_balancer_vault_balance", IERC20(DEAI).balanceOf(0xBA12222222228d8Ba445958a75a0704d566BF2C8));
        emit log_named_uint("deai_morpho_balance", IERC20(DEAI).balanceOf(0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb));
        emit log_named_uint("deai_euler_balance", IERC20(DEAI).balanceOf(0x0C9a3dd6b8F28529d72d7f9cE918D493519EE383));
        // immediate claim after stake pays 0 and principal is linearly vesting, so no same-block round trip
        _reset();
        address a = address(0xB0B);
        vm.prank(DEAI);
        IERC20(DEAI).transfer(a, 1000e18);
        vm.startPrank(a);
        IERC20(DEAI).approve(DAILY3, type(uint256).max);
        IDailyVesting(DAILY3).stake(1000e18);
        uint256 b0 = IERC20(DEAI).balanceOf(a);
        IDailyVesting(DAILY3).claim();
        uint256 b1 = IERC20(DEAI).balanceOf(a);
        vm.stopPrank();
        emit log_named_uint("same_block_claim_deai", b1 - b0);
        assertEq(b1 - b0, 0, "same-block claim must pay 0");
    }
}
