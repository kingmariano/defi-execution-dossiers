// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;
import "forge-std/Test.sol";

interface IERC20Q {
    function balanceOf(address) external view returns (uint256);
    function approve(address,uint256) external returns(bool);
    function transfer(address,uint256) external returns(bool);
}
interface IUniV3Pool {
    function token0() external view returns (address);
    function token1() external view returns (address);
    function fee() external view returns (uint24);
    function liquidity() external view returns (uint128);
    function slot0() external view returns (uint160 sqrtPriceX96, int24 tick, uint16 a, uint16 b, uint16 c, uint8 d, bool e);
    function swap(address recipient, bool zeroForOne, int256 amountSpecified, uint160 sqrtPriceLimitX96, bytes calldata data) external returns (int256 amount0, int256 amount1);
}
interface IWS is IERC20Q { function deposit() external payable; function withdraw(uint256) external; }

contract V3QuoteTest is Test {
    IUniV3Pool constant POOL = IUniV3Pool(0x324963c267C354c7660Ce8CA3F5f167E05649970);
    IERC20Q constant USDC = IERC20Q(0x29219dd400f2Bf60E5a23d13Be72B486D4038894);
    IWS constant WS = IWS(0x039e2fB66102314Ce7b64Ce5Ce3E5183bc94aD38);
    IERC20Q t0;
    IERC20Q t1;

    receive() external payable {}

    function setUp() public {
        vm.createSelectFork(vm.envOr("RPC_URL", string("https://sonic-rpc.publicnode.com")), 84578816);
        t0 = IERC20Q(POOL.token0());
        t1 = IERC20Q(POOL.token1());
    }

    function uniswapV3SwapCallback(int256 amount0Delta, int256 amount1Delta, bytes calldata) external {
        require(msg.sender == address(POOL), "cb");
        if (amount0Delta > 0) t0.transfer(msg.sender, uint256(amount0Delta));
        if (amount1Delta > 0) t1.transfer(msg.sender, uint256(amount1Delta));
    }

    function _swap(address tokenIn, uint256 amountIn) internal returns (uint256 out) {
        bool zeroForOne = tokenIn == address(t0);
        uint160 limit = zeroForOne ? uint160(4295128740) : uint160(1461446703485210103287273052203988822378723970341);
        (int256 a0, int256 a1) = POOL.swap(address(this), zeroForOne, int256(amountIn), limit, "");
        out = uint256(-(zeroForOne ? a1 : a0));
        emit log_named_int("a0", a0);
        emit log_named_int("a1", a1);
    }

    function test_ws_to_usdc_6902() public {
        uint256 wSIn = 6902.360113442812 ether;
        // acquire wS by wrapping S
        vm.deal(address(this), wSIn);
        WS.deposit{value: wSIn}();
        uint256 uBefore = USDC.balanceOf(address(this));
        uint256 out = _swap(address(WS), wSIn);
        emit log_named_uint("usdc_out", out);
        emit log_named_uint("usdc_balance", USDC.balanceOf(address(this))-uBefore);
    }

    function test_usdc_to_ws_6247() public {
        uint256 wSNeed = 6246.928900705052 ether;
        // simulate buying wS with USDC: fund USDC from fork? use deal USDC
        deal(address(USDC), address(this), 1000e6);
        // just swap enough USDC; we need find input for exact? here swap 161.2 USDC and see wS out
        uint256 uIn = 162e6;
        uint256 out = _swap(address(USDC), uIn);
        emit log_named_uint("ws_out_for_162usdc", out);
    }

    function test_small_roundtrip() public {
        // buy 6247 wS using USDC amount found by binary search offchain? just test 161.16
        deal(address(USDC), address(this), 1000e6);
        emit log_named_uint("usdc_start", USDC.balanceOf(address(this)));
        uint256 out = _swap(address(USDC), 161_158_337); // 161.158337 USDC from DeFive quote
        emit log_named_uint("ws_out", out);
        uint256 out2 = _swap(address(WS), out);
        emit log_named_uint("usdc_back", out2);
    }
}

contract V3BuyTest is V3QuoteTest {
    function test_find_usdc_for_6246928900705052() public {
        deal(address(USDC), address(this), 1000e6);
        uint256 target = 6246928900705052000000; // 6246.928900705052e18
        // linear guess
        uint256 lo = 150_000_000; uint256 hi = 160_000_000;
        for (uint i=0;i<25;i++){
            uint256 mid=(lo+hi)/2;
            uint256 snap=vm.snapshotState();
            uint256 before_ws = WS.balanceOf(address(this));
            _swap(address(USDC), mid);
            uint256 got = WS.balanceOf(address(this))-before_ws;
            if (got >= target) hi = mid; else lo = mid+1;
            vm.revertToState(snap);
        }
        emit log_named_uint("usdc_required_units", hi);
        // execute at hi and record exact
        uint256 before_ws = WS.balanceOf(address(this));
        _swap(address(USDC), hi);
        emit log_named_uint("ws_received", WS.balanceOf(address(this))-before_ws);
    }
}
