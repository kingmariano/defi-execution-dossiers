// SPDX-License-Identifier: MIT
pragma solidity 0.8.19;

interface Vm {
    function createSelectFork(string calldata urlOrAlias, uint256 blockNumber) external returns (uint256);
    function envString(string calldata) external view returns (string memory);
    function store(address target, bytes32 slot, bytes32 value) external;
    function deal(address who, uint256 newBalance) external;
    function prank(address) external;
    function snapshotState() external returns (uint256);
    function revertToState(uint256) external returns (bool);
    function label(address, string calldata) external;
}

interface IERC20 {
    function balanceOf(address) external view returns (uint256);
    function transfer(address, uint256) external returns (bool);
    function approve(address, uint256) external returns (bool);
}

interface IUniV3Pool {
    function swap(address recipient, bool zeroForOne, int256 amountSpecified, uint160 sqrtPriceLimitX96, bytes calldata data)
        external returns (int256 amount0, int256 amount1);
    function token0() external view returns (address);
    function token1() external view returns (address);
    function slot0() external view returns (uint160 sqrtPriceX96, int24 tick, uint16 obs, uint16 obsCard, uint16 obsCardNext, uint8 feeProtocol, bool unlocked);
}

interface IUniV2Pair {
    function token0() external view returns (address);
    function token1() external view returns (address);
    function getReserves() external view returns (uint112, uint112, uint32);
    function swap(uint amount0Out, uint amount1Out, address to, bytes calldata data) external;
    function skim(address to) external;
}

contract ExitSimTest {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant TOSHI = 0x8544FE9D190fD7EC52860abBf45088E81Ee24a8c;
    address constant WETH = 0x4200000000000000000000000000000000000006;
    uint256 constant PIN = 77062031;
    address constant ME = address(0xBEEF);

    address constant V3A = 0x5F0a153A64fD734c111b770da11de2C385Ca8042;
    address constant V3B = 0x2b3918676cdD5B82be25e77cB35F4fa017D90Afe;
    address[] v2s = [
        0xf419722a09d3FcBf9a7B2f31E6F69574Fd49E163,
        0x58D3Cd60861d1350A0b5b3b52600BbFC48344836,
        0xF94F61e2Cb07Dca2d2a58aaa384de6ad387E23E7,
        0xE693BCA867cEfcba689c102d0Add8C3AA8d46b5f,
        0x5714669256C1eC8de5Ae4bC7D6E27B83090C2D03,
        0x94Fe2DC68a1ABD3053F380E51799E0f52700DB0F
    ];

    function setUp() public {
        vm.createSelectFork(vm.envString("BASE_RPC"), PIN);
        // model-change: fund attacker with TOSHI for swap simulation (acquisition cost computed separately)
        vm.store(TOSHI, keccak256(abi.encode(ME, uint256(0))), bytes32(uint256(1_000_000_000e18)));
        vm.store(TOSHI, keccak256(abi.encode(address(this), uint256(0))), bytes32(uint256(1_000_000_000e18)));
        vm.deal(ME, 10 ether);
    }

    function _v3Swap(address pool, uint256 amountIn) internal returns (uint256 outWeth, uint256 inToshi) {
        (int256 a0, int256 a1) = IUniV3Pool(pool).swap(address(this), false, int256(amountIn), uint160(1461446703485210103287273052203988822378723970341), abi.encode(pool));
        // a0 negative => WETH out, a1 positive => TOSHI in
        outWeth = uint256(-a0);
        inToshi = uint256(a1);
    }

    function uniswapV3SwapCallback(int256 amount0Delta, int256 amount1Delta, bytes calldata data) external {
        require(msg.sender == abi.decode(data, (address)), "bad caller");
        if (amount1Delta > 0) {
            IERC20(TOSHI).transfer(msg.sender, uint256(amount1Delta));
        }
        if (amount0Delta > 0) {
            IERC20(WETH).transfer(msg.sender, uint256(amount0Delta));
        }
    }
    function algebraSwapCallback(int256 amount0Delta, int256 amount1Delta, bytes calldata data) external {
        require(msg.sender == abi.decode(data, (address)), "bad caller");
        if (amount1Delta > 0) IERC20(TOSHI).transfer(msg.sender, uint256(amount1Delta));
        if (amount0Delta > 0) IERC20(WETH).transfer(msg.sender, uint256(amount0Delta));
    }
    function pancakeV3SwapCallback(int256 amount0Delta, int256 amount1Delta, bytes calldata data) external {
        require(msg.sender == abi.decode(data, (address)), "bad caller");
        if (amount1Delta > 0) IERC20(TOSHI).transfer(msg.sender, uint256(amount1Delta));
        if (amount0Delta > 0) IERC20(WETH).transfer(msg.sender, uint256(amount0Delta));
    }

    receive() external payable {}

    function testV3Amounts() public {
        uint256[8] memory amts = [uint256(1e24), 5e24, 1e25, 2e25, 5e25, 64219736900000000000000000, 1e26, 2e26];
        for (uint i=0;i<amts.length;i++) {
            uint256 snap = vm.snapshotState();
            try IUniV3Pool(V3A).swap(address(this), false, int256(amts[i]), uint160(1461446703485210103287273052203988822378723970341), abi.encode(V3A)) returns (int256 a0, int256 a1) {
                emit log_named_uint("V3A in", amts[i]);
                emit log_named_uint("V3A out", uint256(-a0));
            } catch (bytes memory reason) { emit log_named_bytes("V3A reason", reason); }
            vm.revertToState(snap);
        }
        for (uint i=0;i<amts.length;i++) {
            uint256 snap = vm.snapshotState();
            try IUniV3Pool(V3B).swap(address(this), false, int256(amts[i]), uint160(1461446703485210103287273052203988822378723970341), abi.encode(V3B)) returns (int256 a0, int256 a1) {
                emit log_named_uint("V3B in", amts[i]);
                emit log_named_uint("V3B out", uint256(-a0));
            } catch (bytes memory reason) { emit log_named_bytes("V3B reason", reason); }
            vm.revertToState(snap);
        }
    }

    function testV2Amounts() public {
        uint256 amt = 64219736900000000000000000; // 64.2M TOSHI
        for (uint i=0;i<v2s.length;i++) {
            IUniV2Pair p = IUniV2Pair(v2s[i]);
            (uint112 r0, uint112 r1, ) = p.getReserves();
            address t0 = p.token0();
            uint256 rT = t0 == TOSHI ? uint256(r0) : uint256(r1);
            uint256 rW = t0 == TOSHI ? uint256(r1) : uint256(r0);
            // allocate proportional to rW? test full amt individually
            uint256 f = 997;
            if (v2s[i] == 0xE693BCA867cEfcba689c102d0Add8C3AA8d46b5f) f = 990;
            if (v2s[i] == 0x94Fe2DC68a1ABD3053F380E51799E0f52700DB0F) f = 987;
            uint256 out = (amt * f * rW) / (rT * 1000 + amt * f);
            if (t0 == TOSHI) {
                vm.prank(ME); IERC20(TOSHI).transfer(v2s[i], amt);
                vm.prank(ME); p.swap(0, out, ME, "");
            } else {
                vm.prank(ME); IERC20(TOSHI).transfer(v2s[i], amt);
                vm.prank(ME); p.swap(out, 0, ME, "");
            }
            emit log_named_address("V2 pair", v2s[i]);
            emit log_named_uint("V2 out WETH wei", out);
        }
    }

    function testSkimE693() public {
        IUniV2Pair p = IUniV2Pair(0xE693BCA867cEfcba689c102d0Add8C3AA8d46b5f);
        uint256 bT = IERC20(TOSHI).balanceOf(address(p));
        uint256 bW = IERC20(WETH).balanceOf(address(p));
        (uint112 r0, uint112 r1, ) = p.getReserves();
        emit log_named_uint("E693 TOSHI bal", bT);
        emit log_named_uint("E693 TOSHI reserve", r1);
        emit log_named_uint("E693 WETH bal", bW);
        emit log_named_uint("E693 WETH reserve", r0);
        uint256 meT = IERC20(TOSHI).balanceOf(ME);
        uint256 meW = IERC20(WETH).balanceOf(ME);
        vm.prank(ME);
        try p.skim(ME) {
            emit log_named_uint("skim succeeded TOSHI gained", IERC20(TOSHI).balanceOf(ME) - meT);
            emit log_named_uint("skim succeeded WETH gained", IERC20(WETH).balanceOf(ME) - meW);
        } catch (bytes memory reason) {
            emit log_named_bytes("skim reverted", reason);
        }
    }


    function testV3BOne() public {
        uint256[4] memory amts = [uint256(1e18), 1e20, 1e22, 1e24];
        for (uint i=0;i<amts.length;i++) {
            uint256 snap = vm.snapshotState();
            try IUniV3Pool(0x2b3918676cdD5B82be25e77cB35F4fa017D90Afe).swap(address(this), false, int256(amts[i]), uint160(1461446703485210103287273052203988822378723970341), abi.encode(0x2b3918676cdD5B82be25e77cB35F4fa017D90Afe)) returns (int256 a0, int256 a1) {
                emit log_named_uint("V3B ok out", uint256(-a0));
            } catch (bytes memory reason) {
                emit log_named_bytes("V3B reason", reason);
            }
            vm.snapshotState();
            vm.revertToState(snap);
        }
    }

    function throneV3SwapCallback(int256 amount0Delta, int256 amount1Delta, bytes calldata data) external {
        require(msg.sender == abi.decode(data, (address)), "bad caller");
        if (amount1Delta > 0) IERC20(TOSHI).transfer(msg.sender, uint256(amount1Delta));
        if (amount0Delta > 0) IERC20(WETH).transfer(msg.sender, uint256(amount0Delta));
    }


    function testFee94Fe() public {
        IUniV2Pair p = IUniV2Pair(0x94Fe2DC68a1ABD3053F380E51799E0f52700DB0F);
        uint256 amt = 3000000e18;
        for (uint256 f = 997; f >= 900; f -= 5) {
            uint256 snap = vm.snapshotState();
            (uint112 r0, uint112 r1, ) = p.getReserves();
            uint256 out = (amt * f * uint256(r0)) / (uint256(r1) * 1000 + amt * f);
            vm.prank(ME); IERC20(TOSHI).transfer(address(p), amt);
            vm.prank(ME);
            try p.swap(out, 0, ME, "") { emit log_named_uint("94fe success f", f); emit log_named_uint("94fe out", out); vm.revertToState(snap); return; }
            catch { vm.revertToState(snap); }
        }
        emit log_named_uint("94fe no fee worked", 0);
    }

    function testAggregateSell() public {
        // sell 64.2197369M TOSHI across all 8 WETH pools, allocation proportional to depth
        uint256 total = 64219736900000000000000000;
        uint256[8] memory alloc = [uint256(42966000e18), 1301600e18, 5759300e18, 14799000e18, 3248000e18, 1324400e18, 638100e18, 3939400e18];
        uint256 sum;
        for (uint i=0;i<alloc.length;i++) sum += alloc[i];
        emit log_named_uint("alloc sum", sum);
        uint256 wBefore = IERC20(WETH).balanceOf(address(this));
        // V3A sell 37.3M
        { (int256 a0, int256 a1) = IUniV3Pool(V3A).swap(address(this), false, int256(alloc[0]), uint160(1461446703485210103287273052203988822378723970341), abi.encode(V3A)); emit log_named_uint("agg V3A out", uint256(-a0)); }
        // V3B sell 1.13M
        { (int256 a0, int256 a1) = IUniV3Pool(V3B).swap(address(this), false, int256(alloc[1]), uint160(1461446703485210103287273052203988822378723970341), abi.encode(V3B)); emit log_named_uint("agg V3B out", uint256(-a0)); }
        // V2 sells
        for (uint j=0;j<6;j++) {
            address p = v2s[j];
            IUniV2Pair pair = IUniV2Pair(p);
            (uint112 r0, uint112 r1, ) = pair.getReserves();
            uint256 f = 997;
            if (p == 0xE693BCA867cEfcba689c102d0Add8C3AA8d46b5f) f = 990;
            if (p == 0x94Fe2DC68a1ABD3053F380E51799E0f52700DB0F) f = 987;
            uint256 out = (alloc[j+2] * f * uint256(r0)) / (uint256(r1) * 1000 + alloc[j+2] * f);
            vm.prank(ME); IERC20(TOSHI).transfer(p, alloc[j+2]);
            vm.prank(ME);
            try pair.swap(out, 0, ME, "") { emit log_named_uint("agg V2 out", out); }
            catch { emit log_named_uint("agg V2 FAILED pool index", j); }
        }
        emit log_named_uint("agg total WETH out", IERC20(WETH).balanceOf(ME) + IERC20(WETH).balanceOf(address(this)) - wBefore);
    }

    function testBuyCost() public {
        // buy 1.4M and 10M TOSHI using V3A WETH->TOSHI exact-in WETH approximate; use V2 0x58D3 exact formula as check
        IUniV2Pair p = IUniV2Pair(0x58D3Cd60861d1350A0b5b3b52600BbFC48344836);
        (uint112 r0, uint112 r1, ) = p.getReserves(); // r0 WETH, r1 TOSHI
        uint256[2] memory want = [uint256(1400000e18), 10000000e18];
        for (uint i=0;i<2;i++) {
            // solve wethIn = want * r0 * 1000 / ((r1 - want) * 997) approximately exact-out formula
            uint256 wethIn = (want[i] * uint256(r0) * 1000) / ((uint256(r1) - want[i]) * 997) + 1;
            emit log_named_uint("buy wantTOSHI", want[i]);
            emit log_named_uint("buy WETH cost wei", wethIn);
        }
    }

    event log_named_uint(string key, uint256 val);
    event log_named_address(string key, address val);
    event log_named_bytes(string key, bytes val);
}
