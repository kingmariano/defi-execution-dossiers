// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;
interface VmM {
    function createSelectFork(string calldata, uint256) external returns (uint256);
    function roll(uint256) external;
    function warp(uint256) external;
    function prevrandao(bytes32) external;
    function setBlockhash(uint256, bytes32) external;
    function deal(address, uint256) external;
    function deal(address token, address to, uint256 give, bool adjust) external;
    function prank(address) external;
}
interface IGridM {
    function reset() external;
    function currentRoundId() external view returns (uint64);
    function deploy(uint8[] calldata) external payable;
    function claimETH() external;
    function claimBEAN() external;
    function checkpoint(uint64) external;
    function getCurrentRoundInfo() external view returns (uint64,uint256,uint256,uint256,uint256,bool);
    function getRound(uint64) external view returns (uint256,uint256,uint256,uint256,uint8,address,uint256,uint256,bool);
    function userUnclaimedETH(address) external view returns (uint256);
    function userUnclaimedBEAN(address) external view returns (uint256);
    function MIN_DEPLOY() external view returns (uint256);
    function totalUnclaimed() external view returns (uint256);
}
interface IERC20M { function balanceOf(address) external view returns (uint256); function transfer(address,uint256) external returns(bool); }
interface IPoolM {
    function swap(address recipient, bool zeroForOne, int256 amountSpecified, uint160 sqrtPriceLimitX96, bytes calldata data) external returns (int256 amount0, int256 amount1);
}
contract GrinderM {
    IGridM immutable grid;
    constructor(IGridM g) payable { grid=g; }
    receive() external payable {}
    function deploy(uint8[] calldata ids) external payable { grid.deploy{value:msg.value}(ids); }
    function settleIf(uint64 rid, uint8 wanted) external {
        grid.reset();
        (,,,,uint8 wb,,,,bool settled)=grid.getRound(rid);
        require(settled && wb==wanted, "unfavorable");
    }
    function claim() external { grid.claimETH(); }
    function claimB() external { grid.claimBEAN(); }
}
contract MultiTest {
    VmM constant vm = VmM(address(uint160(uint256(keccak256("hevm cheat code")))));
    IGridM constant GRID = IGridM(0x04aa48b2a431a8BB163A00003A37DB7f41209c5d);
    IERC20M constant MINE = IERC20M(0x16513005E80A20683b3527f977Ff74166F6Bcf73);
    IERC20M constant WETH = IERC20M(0x4200000000000000000000000000000000000006);
    IPoolM constant POOL = IPoolM(0x35a20d23D81210c74BAB3Ca2D896360C90dF7352);
    uint256 constant PIN = 35808466;
    event log_named_uint(string key, uint256 val);
    event log_named_int(string key, int256 val);
    uint256 swapPay; bool swapMineIn;
    function setUp() public {
        vm.createSelectFork("https://mainnet.megaeth.com/rpc", PIN);
    }
    function uni() internal {
        // warp to end, roll, set blockhash
    }
    function test_multi_round_self_mine() public {
        uint256 minDeploy = GRID.MIN_DEPLOY();
        uint256 totalStake;
        uint256 totalEthPayout;
        uint256 totalMine;
        for (uint256 round=0; round<3; round++) {
            // ensure current round ended: warp generously
            (uint64 rid0,uint256 st0,uint256 et0,uint256 td0,,)=GRID.getCurrentRoundInfo();
            if (block.timestamp < et0) vm.warp(et0+1);
            GRID.reset();
            uint64 roundId = GRID.currentRoundId();
            (,uint256 startTime,uint256 endTime,,,)=GRID.getCurrentRoundInfo();
            GrinderM attacker = new GrinderM{value:minDeploy}(GRID);
            uint8[] memory a = new uint8[](1); a[0]=0;
            attacker.deploy{value:minDeploy}(a);
            totalStake += minDeploy;
            vm.warp(endTime+1);
            vm.roll(block.number+1);
            vm.setBlockhash(block.number-1, bytes32(uint256(0x12345678+round)));
            bool settled;
            for(uint256 salt=1;salt<=300;salt++){
                vm.prevrandao(bytes32(salt));
                (bool ok,)=address(attacker).call(abi.encodeWithSelector(GrinderM.settleIf.selector,roundId,uint8(0)));
                if(ok){settled=true;break;}
            }
            require(settled,"grind");
            uint256 b0=address(attacker).balance;
            attacker.claim();
            uint256 ethOut=address(attacker).balance-b0;
            totalEthPayout+=ethOut;
            uint256 m0=MINE.balanceOf(address(attacker));
            uint256 uncl = GRID.userUnclaimedBEAN(address(attacker));
            attacker.claimB();
            uint256 mineOut=MINE.balanceOf(address(attacker))-m0;
            totalMine+=mineOut;
            emit log_named_uint("round", roundId);
            emit log_named_uint("unclaimedBEAN_before", uncl);
            emit log_named_uint("eth_payout", ethOut);
            emit log_named_uint("mine_claimed", mineOut);
        }
        emit log_named_uint("total_stake", totalStake);
        emit log_named_uint("total_eth_payout", totalEthPayout);
        emit log_named_int("eth_net_wei", int256(totalEthPayout)-int256(totalStake));
        emit log_named_uint("total_mine", totalMine);
    }
    function test_empty_round_no_reward() public {
        (uint64 rid0,uint256 st0,uint256 et0,,,)=GRID.getCurrentRoundInfo();
        vm.warp(et0+1);
        GRID.reset();
        uint64 roundId=GRID.currentRoundId();
        (,uint256 st1,uint256 et1,,,)=GRID.getCurrentRoundInfo();
        vm.warp(et1+1);
        GRID.reset();
        address a=address(0xA11CE);
        emit log_named_uint("round_advanced", GRID.currentRoundId());
        emit log_named_uint("unclaimedBEAN", GRID.userUnclaimedBEAN(a));
    }
    function uniswapV3SwapCallback(int256 amount0Delta, int256 amount1Delta, bytes calldata) external {
        require(msg.sender==address(POOL));
        if (amount0Delta>0) { // owe MINE token0
            MINE.transfer(address(POOL), uint256(amount0Delta));
        }
        if (amount1Delta>0) {
            WETH.transfer(address(POOL), uint256(amount1Delta));
        }
    }
    function _sellMine(uint256 amount) internal returns(uint256 wethOut) {
        vm.prank(address(GRID));
        MINE.transfer(address(this), amount);
        uint256 w0=WETH.balanceOf(address(this));
        POOL.swap(address(this), true, int256(amount), 4295128740, "");
        wethOut=WETH.balanceOf(address(this))-w0;
    }
    function test_sell_mine_quotes() public {
        emit log_named_uint("pool_WETH_before", WETH.balanceOf(address(POOL)));
        emit log_named_uint("pool_MINE_before", MINE.balanceOf(address(POOL)));
        for (uint256 k=0;k<4;k++){
            uint256 amt = k==0? 1e18 : k==1? 9e17 : k==2? 10e18 : 100e18;
            vm.createSelectFork("https://mainnet.megaeth.com/rpc", PIN);
            uint256 out=_sellMine(amt);
            emit log_named_uint("sell_MINE_wei", amt);
            emit log_named_uint("weth_out_wei", out);
        }
    }
}
