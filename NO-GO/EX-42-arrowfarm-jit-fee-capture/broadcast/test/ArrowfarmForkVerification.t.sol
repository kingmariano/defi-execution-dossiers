// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;
import "forge-std/Test.sol";
import {TickMath} from "../src/TickMath.sol";
interface IERC20J { function balanceOf(address) external view returns(uint256); function approve(address,uint256) external returns(bool); function transfer(address,uint256) external returns(bool); function decimals() external view returns(uint8); }
interface IUniPoolJ {
    function token0() external view returns(address);
    function token1() external view returns(address);
    function slot0() external view returns(uint160 sqrtPriceX96,int24 tick,uint16,uint16,uint16,uint8,bool);
    function fee() external view returns(uint24);
    function liquidity() external view returns(uint128);
    function swap(address recipient,bool zeroForOne,int256 amountSpecified,uint160 sqrtPriceLimitX96,bytes calldata data) external returns(int256 amount0,int256 amount1);
}
interface IStrategyJ {
    function fees0() external view returns(uint256);
    function fees1() external view returns(uint256);
    function totalLocked0() external view returns(uint256);
    function totalLocked1() external view returns(uint256);
    function lockedProfit() external view returns(uint256,uint256);
    function lastHarvest() external view returns(uint256);
    function price() external view returns(uint256);
    function harvest(uint256) external;
    function isCalm() external view returns(bool);
    function twap() external view returns(int56);
    function currentTick() external view returns(int24);
    function maxTickDeviation() external view returns(int56);
}
interface IVaultJ {
    function previewDeposit(uint256,uint256) external view returns(uint256,uint256,uint256,uint256,uint256);
    function deposit(uint256,uint256,uint256) external;
    function withdrawAll(uint256,uint256) external;
    function balanceOf(address) external view returns(uint256);
    function totalSupply() external view returns(uint256);
    function balances() external view returns(uint256,uint256);
    function depositFee() external view returns(uint256);
    function wants() external view returns(address,address);
    function strategy() external view returns(address);
}
interface IFactoryJ {
    function owner() external view returns(address);
    function keeper() external view returns(address);
    function rebalancers(address) external view returns(bool);
}
contract ArrowfarmForkVerificationTest is Test {
    IERC20J constant SPCX = IERC20J(0x4a0E65A3EcceC6dBe60AE065F2e7bb85Fae35eEa);
    IERC20J constant USDG = IERC20J(0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168);
    address constant VAULT = 0x71B146Ab3824683e0e928d114CCe9CF95BF6CD5f;
    address constant STRAT = 0x0D86129112Bc7F6193240b668B527Fa520119530;
    IUniPoolJ constant POOL = IUniPoolJ(0xc61284332117c3FB23A2A56cceFFD07F7aF60029);
    address constant USDG_WHALE = 0xBeEff033F34C046626B8D0A041844C5d1A5409dd;
    address constant KEEPER = 0xa7B4877C8cD7B90382EE56796d9a588D3c998cb9;
    address constant FACTORY = 0xd626504db63FBe10Ea98a99f52717c5315e9eD46;
    uint160 startSqrt; int24 startTick;
    function setUp() public {
        uint256 pin = vm.envUint("PIN_BLOCK");
        vm.createSelectFork(vm.envString("RPC_URL"), pin);
        vm.prank(USDG_WHALE); USDG.transfer(address(this), 25000e6);
        USDG.approve(VAULT, type(uint256).max);
        SPCX.approve(VAULT, type(uint256).max);
        (uint160 sp, int24 tk,,,,,) = POOL.slot0();
        startSqrt = sp; startTick = tk;
    }
    function uniswapV3SwapCallback(int256 a0, int256 a1, bytes calldata) external {
        require(msg.sender == address(POOL), "pool only");
        if (a0 > 0) SPCX.transfer(address(POOL), uint256(a0));
        if (a1 > 0) USDG.transfer(address(POOL), uint256(a1));
    }
    function _buyAndDeposit(uint256 usdgIn) internal returns (uint256 sharesGot) {
        IVaultJ va = IVaultJ(VAULT);
        uint160 limBuy = TickMath.getSqrtRatioAtTick(startTick + 8);
        (int256 d0, int256 d1) = POOL.swap(address(this), false, int256(usdgIn), limBuy, "");
        emit log_named_int("buy d0(SPCX)", d0); emit log_named_int("buy d1(USDG)", d1);
        (uint256 sh,uint256 a0,uint256 a1,uint256 f0,uint256 f1) = va.previewDeposit(SPCX.balanceOf(address(this)), usdgIn);
        emit log_named_uint("preview sh", sh); emit log_named_uint("preview a0", a0); emit log_named_uint("preview a1", a1); emit log_named_uint("preview f0", f0); emit log_named_uint("preview f1", f1);
        va.deposit(a0, a1, 0);
        sharesGot = va.balanceOf(address(this));
        emit log_named_uint("shares got", sharesGot);
        emit log_named_uint("share fraction bps", sharesGot * 10000 / va.totalSupply());
    }
    function _sellSpcx() internal {
        uint256 spcxBal = SPCX.balanceOf(address(this));
        if (spcxBal > 0) {
            (,int24 tk2,,,,,) = POOL.slot0();
            uint160 limSell = TickMath.getSqrtRatioAtTick(tk2 - 100);
            (int256 s0, int256 s1) = POOL.swap(address(this), true, int256(spcxBal), limSell, "");
            emit log_named_int("sell d0", s0); emit log_named_int("sell d1", s1);
        }
    }
    function test_fresh_jit_spcx() public {
        IStrategyJ st = IStrategyJ(STRAT); IVaultJ va = IVaultJ(VAULT);
        emit log_named_uint("chainid", block.chainid);
        emit log_named_uint("PIN_BLOCK", vm.envUint("PIN_BLOCK"));
        emit log_named_uint("block_timestamp", block.timestamp);
        emit log_named_uint("fees0 before", st.fees0()); emit log_named_uint("fees1 before", st.fees1());
        emit log_named_uint("lastHarvest before", st.lastHarvest());
        (uint256 b0,uint256 b1) = va.balances();
        emit log_named_uint("vault bal0 before", b0); emit log_named_uint("vault bal1 before", b1);
        emit log_named_uint("totalSupply before", va.totalSupply());
        emit log_named_uint("depositFee", va.depositFee());
        uint256 initU = USDG.balanceOf(address(this));
        uint256 t0 = block.timestamp;
        uint256 sharesGot = _buyAndDeposit(350e6);
        vm.prank(KEEPER); st.harvest(0);
        emit log_named_uint("harvest_elapsed_sec", block.timestamp - t0);
        (uint256 l0,uint256 l1) = st.lockedProfit();
        emit log_named_uint("lockedProfit after harvest 0", l0); emit log_named_uint("lockedProfit after harvest 1", l1);
        emit log_named_uint("totalLocked0 after", st.totalLocked0()); emit log_named_uint("totalLocked1 after", st.totalLocked1());
        emit log_named_uint("fees0 after harvest", st.fees0()); emit log_named_uint("fees1 after harvest", st.fees1());
        (uint256 ab0,uint256 ab1) = va.balances();
        emit log_named_uint("vault bal0 after harvest", ab0); emit log_named_uint("vault bal1 after harvest", ab1);
        vm.warp(block.timestamp + 3601); vm.roll(block.number + 1);
        (uint256 l0b,uint256 l1b) = st.lockedProfit();
        emit log_named_uint("lockedProfit after wait 0", l0b); emit log_named_uint("lockedProfit after wait 1", l1b);
        (uint256 wb0,uint256 wb1) = va.balances();
        emit log_named_uint("vault bal0 pre-withdraw", wb0); emit log_named_uint("vault bal1 pre-withdraw", wb1);
        va.withdrawAll(0,0);
        emit log_named_uint("shares after withdraw", va.balanceOf(address(this)));
        emit log_named_uint("SPCX after withdraw", SPCX.balanceOf(address(this)));
        emit log_named_uint("USDG after withdraw", USDG.balanceOf(address(this)));
        _sellSpcx();
        uint256 endU = USDG.balanceOf(address(this));
        emit log_named_uint("initial USDG", initU); emit log_named_uint("final USDG", endU);
        emit log_named_int("net USDG raw profit", int256(endU)-int256(initU));
        emit log_named_int("net USDG", (int256(endU)-int256(initU))/1e6);
    }
    function test_control_random_harvest_reverts() public {
        IStrategyJ st = IStrategyJ(STRAT);
        emit log_named_uint("factory.owner", uint160(IFactoryJ(FACTORY).owner()));
        emit log_named_uint("factory.keeper", uint160(IFactoryJ(FACTORY).keeper()));
        emit log_named_uint("rebalancer_keeper", IFactoryJ(FACTORY).rebalancers(KEEPER)?1:0);
        emit log_named_uint("rebalancer_random", IFactoryJ(FACTORY).rebalancers(address(0xBEEF))?1:0);
        vm.prank(address(0xBEEF));
        vm.expectRevert(bytes4(0xea8e4eb5));
        st.harvest(0);
    }
    function test_control_deposit_does_not_harvest_and_early_exit_negative() public {
        IStrategyJ st = IStrategyJ(STRAT); IVaultJ va = IVaultJ(VAULT);
        uint256 f0 = st.fees0(); uint256 f1 = st.fees1(); uint256 lh = st.lastHarvest();
        uint256 initU = USDG.balanceOf(address(this));
        _buyAndDeposit(350e6);
        emit log_named_uint("fees0_before", f0);
        emit log_named_uint("fees0_after_deposit", st.fees0());
        emit log_named_int("fees0_delta_deposit_fee", int256(st.fees0())-int256(f0));
        emit log_named_uint("fees1_before", f1);
        emit log_named_uint("fees1_after_deposit", st.fees1());
        emit log_named_uint("lastHarvest_before", lh);
        emit log_named_uint("lastHarvest_after_deposit", st.lastHarvest());
        (uint256 lp0,uint256 lp1) = st.lockedProfit();
        require(lp0 == 0 && lp1 == 0, "no harvest / no lock");
        emit log_named_uint("lockedProfit after deposit 0", lp0); emit log_named_uint("lockedProfit after deposit 1", lp1);
        va.withdrawAll(0,0);
        _sellSpcx();
        uint256 endU = USDG.balanceOf(address(this));
        emit log_named_uint("early_exit_initial_usdg", initU);
        emit log_named_uint("early_exit_final_usdg", endU);
        emit log_named_int("early_exit_net_raw", int256(endU)-int256(initU));
    }
}
