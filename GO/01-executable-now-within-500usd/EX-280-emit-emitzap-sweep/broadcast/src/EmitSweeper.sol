// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IERC20 {
    function balanceOf(address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
    function transfer(address, uint256) external returns (bool);
}
interface IWPLS is IERC20 {
    function deposit() external payable;
    function withdraw(uint256) external;
}
interface IPair {
    function token0() external view returns (address);
    function token1() external view returns (address);
    function getReserves() external view returns (uint112, uint112, uint32);
    function balanceOf(address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
}
interface IRouter {
    function removeLiquidity(address,address,uint256,uint256,uint256,address,uint256) external returns (uint256,uint256);
    function swapExactTokensForTokensSupportingFeeOnTransferTokens(uint256,uint256,address[] calldata,address,uint256) external;
}
interface IEmitZap { function zap(uint256 poolId) external payable; }
interface IEMISSIONS {
    function getUserView(uint256 pid, address account) external view returns (uint256,uint256,uint256,uint256,uint256);
    function withdraw(uint256 pid, uint256 amount) external;
}

/// @title EmitSweeper
/// @notice Guarded, owner-only sweep of the stranded balances held by the PulseChain
///         EmitZap 0x61BAc6bad7c863A4C10f85950fAc7Dc2A7C51eEF via its public zap(poolId).
///         Deploy with a funded EOA on PulseChain (chainId 369), then call start(), processWplsPools(),
///         processEmitBatch(...), sweepResidualWpls(...), finalize().
contract EmitSweeper {
    address public immutable owner;
    address constant ZAP = 0x61BAc6bad7c863A4C10f85950fAc7Dc2A7C51eEF;
    address constant EMISSIONS = 0x7Cc0a0ca2f9346AceAdd5110cfa15C4FA12f9251;
    address constant ROUTER = 0x165C3410fC91EF562C50559f7d2289fEbed552d9;
    address constant WPLS = 0xA1077a294dDE1B09bB078844df40758a5D0f9a27;
    address constant EMIT = 0x32fB5663619A657839A80133994E45c5e5cDf427;
    address constant VPLS = 0x79BB3A0Ee435f957ce4f54eE8c3CFADc7278da0C;
    address constant ISLAND = 0xDFB10795E6fE7D0Db68F9778Ba4C575a28E8Cd4c;
    address constant RHINO = 0x6C6D7De6C5f366a1995ed5f1e273C5B3760C6043;
    address constant IMPLS = 0x5f63BC3d5bd234946f18d24e98C324f629D9d60e;

    uint256 public constant INITIAL_EMIT_WPLS = 5_050_000e18;
    bool public started;

    modifier onlyOwner() { require(msg.sender == owner, "owner"); _; }
    receive() external payable {}

    constructor() {
        owner = msg.sender;
        IERC20(WPLS).approve(ROUTER, type(uint256).max);
        IERC20(EMIT).approve(ROUTER, type(uint256).max);
        IERC20(WPLS).approve(ZAP, type(uint256).max);
        IERC20(EMIT).approve(ZAP, type(uint256).max);
    }

    function _pairOf(uint256 pid) internal view returns (address lp) {
        (bool ok, bytes memory ret) = EMISSIONS.staticcall(abi.encodeWithSelector(bytes4(0xd0c9bb59), pid));
        require(ok, "getPoolView");
        assembly { lp := mload(add(ret, 64)) }
    }
    function _ceilDiv(uint256 a, uint256 b) internal pure returns (uint256) { return (a + b - 1) / b; }

    function buyEmit(uint256 wplsIn) public onlyOwner {
        address[] memory path = new address[](2);
        path[0] = WPLS; path[1] = EMIT;
        IRouter(ROUTER).swapExactTokensForTokensSupportingFeeOnTransferTokens(wplsIn, 0, path, address(this), block.timestamp);
    }

    /// @notice Wrap `INITIAL_EMIT_WPLS` of msg.value into WPLS and buy the initial EMIT working balance.
    ///         Any remaining msg.value stays as PLS for zap msg.value and is refunded at finalize.
    function start() external payable onlyOwner {
        require(!started, "started");
        require(msg.value >= INITIAL_EMIT_WPLS + 10_000e18, "need >= 5.06M PLS");
        started = true;
        IWPLS(WPLS).deposit{value: INITIAL_EMIT_WPLS}();
        buyEmit(INITIAL_EMIT_WPLS);
        require(IERC20(EMIT).balanceOf(address(this)) > 270e18, "EMIT buy too small");
    }

    function sellToken(address token) public onlyOwner returns (uint256 out) {
        uint256 b = IERC20(token).balanceOf(address(this));
        if (b == 0 || token == WPLS) return b;
        uint256 wBefore = IERC20(WPLS).balanceOf(address(this));
        IERC20(token).approve(ROUTER, type(uint256).max);
        address[] memory path = new address[](2);
        path[0] = token; path[1] = WPLS;
        IRouter(ROUTER).swapExactTokensForTokensSupportingFeeOnTransferTokens(b, 0, path, address(this), block.timestamp);
        out = IERC20(WPLS).balanceOf(address(this)) - wBefore;
    }

    function _captureEmit(uint256 pid, address tokenT, uint256 msgVal) internal {
        address lp = _pairOf(pid);
        address t0 = IPair(lp).token0();
        address t1 = IPair(lp).token1();
        (uint112 r0, uint112 r1,) = IPair(lp).getReserves();
        uint256 balT = IERC20(tokenT).balanceOf(ZAP);
        require(balT > 0, "no stranded token");
        uint256 rT; uint256 rE;
        if (t0 == tokenT) { rT = uint256(r0); rE = uint256(r1); }
        else { require(t1 == tokenT, "token not in pair"); rT = uint256(r1); rE = uint256(r0); }
        require(t0 == EMIT || t1 == EMIT, "not emit pair");
        uint256 ePair = balT * rE / rT;
        uint256 ePre = _ceilDiv(ePair * 100, 95) + 2;
        require(IERC20(EMIT).balanceOf(address(this)) >= ePre, "insufficient EMIT");
        IERC20(EMIT).transfer(ZAP, ePre);
        IEmitZap(ZAP).zap{value: msgVal}(pid);
        (, uint256 staked,,,) = IEMISSIONS(EMISSIONS).getUserView(pid, address(this));
        require(staked > 0, "no LP");
        IEMISSIONS(EMISSIONS).withdraw(pid, staked);
        uint256 lpBal = IPair(lp).balanceOf(address(this));
        IPair(lp).approve(ROUTER, type(uint256).max);
        IRouter(ROUTER).removeLiquidity(t0, t1, lpBal, 0, 0, address(this), block.timestamp);
        sellToken(tokenT);
    }

    /// @notice Process an explicit batch of EMIT-paired pools (max 10 per tx to stay below block gas limit).
    function processEmitBatch(uint256[] calldata pids, address[] calldata tokens) external onlyOwner {
        require(pids.length == tokens.length && pids.length <= 10, "bad batch");
        for (uint i = 0; i < pids.length; i++) {
            uint256 msgVal = (pids[i] == 71 || pids[i] == 53) ? 1000e18 : 1e15;
            _captureEmit(pids[i], tokens[i], msgVal);
        }
    }

    function _captureWpls(uint256 pid) internal {
        address lp = _pairOf(pid);
        address t0 = IPair(lp).token0();
        address t1 = IPair(lp).token1();
        IEmitZap(ZAP).zap{value: 1e15}(pid);
        (, uint256 staked,,,) = IEMISSIONS(EMISSIONS).getUserView(pid, address(this));
        require(staked > 0, "no LP");
        IEMISSIONS(EMISSIONS).withdraw(pid, staked);
        uint256 lpBal = IPair(lp).balanceOf(address(this));
        IPair(lp).approve(ROUTER, type(uint256).max);
        address tok = t0 == WPLS ? t1 : t0;
        IRouter(ROUTER).removeLiquidity(t0, t1, lpBal, 0, 0, address(this), block.timestamp);
        sellToken(tok);
    }

    /// @notice Capture the four WPLS-paired pools (10 vPLS, 27 ISLAND, 52 RHINO, 81 IMPLS) using existing Zap balances.
    function processWplsPools() external onlyOwner {
        _captureWpls(10);
        _captureWpls(27);
        _captureWpls(52);
        _captureWpls(81);
    }

    /// @notice Sweep the residual WPLS left in Zap by temporarily pre-funding a zero-fee pool (52 RHINO).
    function sweepResidualWpls(uint256 wplsToBuyToken) external onlyOwner {
        IERC20(WPLS).approve(ROUTER, type(uint256).max);
        address[] memory path = new address[](2);
        path[0] = WPLS; path[1] = RHINO;
        IRouter(ROUTER).swapExactTokensForTokensSupportingFeeOnTransferTokens(wplsToBuyToken, 0, path, address(this), block.timestamp);
        uint256 zW = IERC20(WPLS).balanceOf(ZAP);
        if (zW < 10_000e18) return;
        address lp = _pairOf(52);
        address t0 = IPair(lp).token0();
        address t1 = IPair(lp).token1();
        bool tokenIs0 = (t0 == RHINO);
        uint256 msgVal = 1e15;
        (uint112 r0, uint112 r1,) = IPair(lp).getReserves();
        uint256 rW = tokenIs0 ? uint256(r1) : uint256(r0);
        uint256 rT = tokenIs0 ? uint256(r0) : uint256(r1);
        // RHINO has a ~2% transfer tax on PulseChain; add 2.5% buffer to prefund so Zap can match WPLS.
        uint256 need = _ceilDiv((zW + msgVal/2 + 2) * rT * 1025, rW * 1000) + 1000;
        require(IERC20(RHINO).balanceOf(address(this)) >= need, "not enough RHINO");
        IERC20(RHINO).transfer(ZAP, need);
        IEmitZap(ZAP).zap{value: msgVal}(52);
        (, uint256 staked,,,) = IEMISSIONS(EMISSIONS).getUserView(52, address(this));
        require(staked > 0, "no LP");
        IEMISSIONS(EMISSIONS).withdraw(52, staked);
        uint256 lpBal = IPair(lp).balanceOf(address(this));
        IPair(lp).approve(ROUTER, type(uint256).max);
        IRouter(ROUTER).removeLiquidity(t0, t1, lpBal, 0, 0, address(this), block.timestamp);
        sellToken(RHINO);
    }

    /// @notice Sell remaining EMIT, unwrap WPLS to native PLS, sweep any stray balances to owner.
    function finalize(address[] calldata extraTokens) external onlyOwner {
        sellToken(EMIT);
        uint256 w = IERC20(WPLS).balanceOf(address(this));
        if (w > 0) IWPLS(WPLS).withdraw(w);
        for (uint i = 0; i < extraTokens.length; i++) {
            uint256 b = IERC20(extraTokens[i]).balanceOf(address(this));
            if (b > 0) IERC20(extraTokens[i]).transfer(owner, b);
        }
        (bool ok,) = owner.call{value: address(this).balance}("");
        require(ok, "PLS refund failed");
    }
}
