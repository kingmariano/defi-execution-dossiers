// SPDX-License-Identifier: MIT
pragma solidity ^0.8.18;
import "forge-std/Test.sol";
import {RefVault, ApplePieVault} from "../src/ApplePieVault.sol";

interface IERC20D { function balanceOf(address) external view returns(uint256); function approve(address,uint256) external returns(bool); function transfer(address,uint256) external returns(bool); }
interface IWBNBD is IERC20D { function deposit() external payable; }
interface IRouterD { function swapExactETHForTokens(uint,address[] calldata,address,uint) external payable returns(uint[] memory); function swapExactTokensForTokens(uint,uint,address[] calldata,address,uint) external returns(uint[] memory); }

contract DryRunApplePieTest is Test {
    address constant BUSD_OLD = 0x80BA0231ef8264467B38A7858672eF17664e43aE;
    address constant CAKE_CURRENT = 0x4356c2d63e9376024e7E953e18cfC7125e643eE5;
    address constant CAKE_OLD = 0xE14Cfe7B3A155Ea27ED24A3301B1A061499C24c9;
    address constant NATIVE_OLD = 0xCB84B415bD61839d4AF48F2926aa05D4039429c2;
    address constant BUSD = 0xe9e7CEA3DedcA5984780Bafc599bD69ADd087D56;
    address constant CAKE = 0x0E09FaBB73Bd3Ade0a17ECC321fD13a19e81cE82;
    address constant USDT = 0x55d398326f99059fF775485246999027B3197955;
    address constant WBNB = 0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c;
    address constant ROUTER = 0x10ED43C718714eb63d5aA57B78B54704E256024E;
    receive() external payable {}
    uint256 sStartUsdt;

    function _swapToUsdt(address token, uint256 amt) internal returns (uint256 out) {
        if (amt == 0) return 0;
        address[] memory p = new address[](2); p[0]=token; p[1]=USDT;
        uint[] memory o = IRouterD(ROUTER).swapExactTokensForTokens(amt, 0, p, address(this), block.timestamp);
        out = o[o.length-1];
    }

    function test_dryrun_90d_vault_flow() public {
        string memory rpc = vm.envOr("RPC_URL", string("https://bsc-dataseed.binance.org"));
        vm.createSelectFork(rpc);
        sStartUsdt = IERC20D(USDT).balanceOf(address(this));
        emit log_named_uint("start_USDT", sStartUsdt);
        emit log_named_uint("fork_block", block.number);
        emit log_named_uint("fork_timestamp", block.timestamp);
        uint256 bridgeBnb = 16558884605383204; // 0.005 ETH deBridge quote
        vm.deal(address(this), bridgeBnb);
        RefVault refV = new RefVault();
        ApplePieVault vault = new ApplePieVault(address(refV));
        uint256 Ab = IERC20D(BUSD).balanceOf(BUSD_OLD) * 36 / 100;
        uint256 Acc = IERC20D(CAKE).balanceOf(CAKE_CURRENT) * 36 / 100;
        uint256 Aco = IERC20D(CAKE).balanceOf(CAKE_OLD) * 36 / 100;
        uint256 An = NATIVE_OLD.balance * 55 / 100;
        address[] memory pB = new address[](2); pB[0]=WBNB; pB[1]=BUSD;
        address[] memory pC = new address[](2); pC[0]=WBNB; pC[1]=CAKE;
        uint256 g0 = gasleft();
        IRouterD(ROUTER).swapExactETHForTokens{value:17e14}(Ab, pB, address(vault), block.timestamp);
        IRouterD(ROUTER).swapExactETHForTokens{value:18e14}(Acc + Aco, pC, address(vault), block.timestamp);
        vault.depositToken(BUSD_OLD, BUSD, Ab);
        vault.depositToken(CAKE_CURRENT, CAKE, Acc);
        vault.depositToken(CAKE_OLD, CAKE, Aco);
        vault.depositNative{value:An}(NATIVE_OLD);
        refV.claim(BUSD_OLD, BUSD);
        refV.claim(CAKE_CURRENT, CAKE);
        refV.claim(CAKE_OLD, CAKE);
        refV.claim(NATIVE_OLD, address(0));
        vault.sweepToken(BUSD, address(this));
        vault.sweepToken(CAKE, address(this));
        emit log_named_uint("gas_deposit_and_ref", g0 - gasleft());
        address[] memory mines = new address[](3);
        mines[0]=BUSD_OLD; mines[1]=CAKE_CURRENT; mines[2]=CAKE_OLD;
        address[] memory toks = new address[](3);
        toks[0]=BUSD; toks[1]=CAKE; toks[2]=CAKE;
        uint256 g1 = gasleft();
        for (uint256 d=1; d<=90; d++) {
            vm.warp(block.timestamp + 1 days);
            vault.claimAll(mines, toks);
            if (d % 12 == 0 || d == 90) vault.sell(NATIVE_OLD, address(0));
        }
        emit log_named_uint("gas_loop_90d", g1 - gasleft());
        emit log_named_uint("end_BUSD_owner", IERC20D(BUSD).balanceOf(address(this)));
        emit log_named_uint("end_CAKE_owner", IERC20D(CAKE).balanceOf(address(this)));
        emit log_named_uint("end_BNB_owner", address(this).balance);
        uint256 bB = IERC20D(BUSD).balanceOf(address(this));
        uint256 bC = IERC20D(CAKE).balanceOf(address(this));
        uint256 bN = address(this).balance;
        uint256 g2 = gasleft();
        IERC20D(BUSD).approve(ROUTER, type(uint256).max);
        IERC20D(CAKE).approve(ROUTER, type(uint256).max);
        uint256 oB = _swapToUsdt(BUSD, bB);
        uint256 oC = _swapToUsdt(CAKE, bC);
        IWBNBD(WBNB).deposit{value:bN}();
        IERC20D(WBNB).approve(ROUTER, type(uint256).max);
        uint256 oN = _swapToUsdt(WBNB, IERC20D(WBNB).balanceOf(address(this)));
        emit log_named_uint("exit_USDT_BUSD", oB);
        emit log_named_uint("exit_USDT_CAKE", oC);
        emit log_named_uint("exit_USDT_BNB", oN);
        emit log_named_uint("final_USDT_delta", IERC20D(USDT).balanceOf(address(this)) - sStartUsdt);
        emit log_named_uint("gas_exit", g2 - gasleft());
        assertGt(IERC20D(USDT).balanceOf(address(this)) - sStartUsdt, 14e18);
    }
}
