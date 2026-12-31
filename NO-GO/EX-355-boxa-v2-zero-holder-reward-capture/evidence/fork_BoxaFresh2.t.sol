// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

interface VmB2 { function createSelectFork(string calldata, uint256) external returns (uint256); }
interface IHookB2 { function releaseHolderRewards(bytes32 poolId) external; function claimRewards(address token, address to) external; }
interface IPMB2 {
    struct SwapParams { bool zeroForOne; int256 amountSpecified; uint160 sqrtPriceLimitX96; }
    struct PoolKey { address currency0; address currency1; uint24 fee; int24 tickSpacing; address hooks; }
    function unlock(bytes calldata data) external returns (bytes memory);
    function swap(PoolKey memory key, SwapParams memory params, bytes calldata hookData) external returns (int256);
    function take(address currency, address to, uint256 amount) external;
    function settle() external payable returns (uint256);
    function sync(address currency) external;
}
contract RunnerB2 {
    IPMB2 constant PM = IPMB2(0xE2e105d3F7209A9DA11f83cCf3E7398a753823F1);
    address constant HOOK = 0x5125Be1752dE3c7dC16D68Fa10b2D6236697eAeC;
    address constant NATIVE = address(0);
    address public immutable owner;
    address public curToken;
    constructor() { owner = msg.sender; }
    receive() external payable {}
    function buyAll(address[] calldata tokens) external payable {
        require(msg.sender == owner, "owner");
        for (uint i=0;i<tokens.length;i++) {
            curToken = tokens[i];
            uint256 amt = msg.value / tokens.length;
            PM.unlock(abi.encode(amt));
        }
    }
    function buyOne(address token) external payable {
        require(msg.sender == owner, "owner");
        curToken = token;
        PM.unlock(abi.encode(msg.value));
    }
    function claimAll(address[] calldata tokens, bytes32[] calldata pids) external {
        require(msg.sender == owner, "owner");
        for (uint i=0;i<tokens.length;i++) {
            IHookB2(HOOK).releaseHolderRewards(pids[i]);
            IHookB2(HOOK).claimRewards(tokens[i], address(this));
        }
        uint256 bal = address(this).balance;
        if (bal>0) payable(owner).transfer(bal);
    }
    function claimOnly(address token, bytes32 pid) external {
        require(msg.sender == owner, "owner");
        IHookB2(HOOK).claimRewards(token, address(this));
        uint256 bal = address(this).balance;
        if (bal>0) payable(owner).transfer(bal);
    }
    function releaseOnly(bytes32 pid) external {
        require(msg.sender == owner, "owner");
        IHookB2(HOOK).releaseHolderRewards(pid);
    }
    function unlockCallback(bytes calldata data) external returns (bytes memory) {
        require(msg.sender == address(PM), "pm");
        uint256 amountIn = abi.decode(data, (uint256));
        address token = curToken;
        IPMB2.PoolKey memory key = IPMB2.PoolKey({currency0: NATIVE, currency1: token, fee: 0, tickSpacing: 200, hooks: HOOK});
        int256 d = PM.swap(key, IPMB2.SwapParams({zeroForOne: true, amountSpecified: -int256(amountIn), sqrtPriceLimitX96: 4295128740}), "");
        int128 d0 = int128(d >> 128); int128 d1 = int128(d);
        if (d0 < 0) PM.settle{value: uint256(uint128(-d0))}();
        if (d1 > 0) PM.take(token, address(this), uint256(uint128(d1)));
        return "";
    }
}
contract BoxaFresh2Test {
    VmB2 constant vm = VmB2(address(uint160(uint256(keccak256("hevm cheat code")))));
    event log_named_uint(string key, uint256 val);
    event log_named_int(string key, int256 val);
    event log_named_address(string key, address val);
    string constant RPC = "https://rpc.elysium.kinetiq.xyz";
    uint256 constant PIN = 33384421;
    uint256 constant BUY_IN = 1e11;
    address constant HOOK = 0x5125Be1752dE3c7dC16D68Fa10b2D6236697eAeC;
    address constant TOK_CHUTORO = 0xfE00d1B15c57E5Fb79e2cdBFBb2d626D83694e69;
    bytes32 constant PID_CHUTORO = 0xdfc6125c176907979989e97f72e01e75ef637d0fded696980f84c3c9a2fb0c6b;
    address constant TOK_NONONO = 0x19240df9BC1772D11239397d4F59BD33AeA0ca39;
    bytes32 constant PID_NONONO = 0x9f7a84d178ce2f4746a310e5fcd29de4e73cbad1befc3992f544cee18c254f82;
    address constant TOK_AMU = 0x9a466bBCC0338B69C65Bde42CA7D4dc6F8585120;
    bytes32 constant PID_AMU = 0x223562ae5a2d9e3f1818633f078cf55cdc37ad3d069208b70638fd604006fff5;
    receive() external payable {}
    function pending(bytes32 pid) internal view returns (uint256 p, uint256 b) {
        (bool ok, bytes memory r) = HOOK.staticcall(abi.encodeWithSelector(bytes4(0xa9f9795b), pid));
        require(ok); p = abi.decode(r, (uint256));
        (ok, r) = HOOK.staticcall(abi.encodeWithSelector(bytes4(0x13d142f3), pid));
        require(ok); b = abi.decode(r, (uint256));
    }
    function test_buyAll_then_claimAll() public {
        vm.createSelectFork(RPC, PIN);
        RunnerB2 r = new RunnerB2();
        address[] memory toks = new address[](3);
        bytes32[] memory pids = new bytes32[](3);
        toks[0]=TOK_CHUTORO; toks[1]=TOK_NONONO; toks[2]=TOK_AMU;
        pids[0]=PID_CHUTORO; pids[1]=PID_NONONO; pids[2]=PID_AMU;
        uint256 bal0 = address(this).balance;
        uint256 g0 = gasleft();
        r.buyAll{value: 3*BUY_IN}(toks);
        uint256 gBuy = g0 - gasleft();
        uint256 g1 = gasleft();
        r.claimAll(toks, pids);
        uint256 gClaim = g1 - gasleft();
        emit log_named_uint("g_buyAll", gBuy);
        emit log_named_uint("g_claimAll", gClaim);
        emit log_named_uint("net_delta", address(this).balance - bal0);
        for (uint i=0;i<3;i++) {
            (uint p,) = pending(pids[i]);
            emit log_named_uint("pending_after_idx", p);
        }
    }
    function test_release_no_holder() public {
        vm.createSelectFork(RPC, PIN);
        RunnerB2 r = new RunnerB2();
        (uint p0, uint b0) = pending(PID_CHUTORO);
        emit log_named_uint("pending_before", p0);
        emit log_named_uint("buyback_before", b0);
        uint256 bal0 = address(this).balance;
        (bool ok,) = address(r).call(abi.encodeWithSelector(RunnerB2.releaseOnly.selector, PID_CHUTORO));
        (uint p1, uint b1) = pending(PID_CHUTORO);
        emit log_named_uint("release_no_holder_ok", ok?1:0);
        emit log_named_uint("pending_after", p1);
        emit log_named_uint("buyback_after", b1);
        emit log_named_uint("net_delta", address(this).balance - bal0);
    }
    function test_claim_before_buy() public {
        vm.createSelectFork(RPC, PIN);
        RunnerB2 r = new RunnerB2();
        (uint p0,) = pending(PID_AMU);
        (bool ok,) = address(r).call(abi.encodeWithSelector(RunnerB2.claimOnly.selector, TOK_AMU, PID_AMU));
        (uint p1,) = pending(PID_AMU);
        emit log_named_uint("claim_before_buy_ok", ok?1:0);
        emit log_named_uint("pending_before", p0);
        emit log_named_uint("pending_after", p1);
    }
    function test_claim_only_after_buy() public {
        vm.createSelectFork(RPC, PIN);
        RunnerB2 r = new RunnerB2();
        uint256 bal0 = address(this).balance;
        r.buyOne{value: BUY_IN}(TOK_AMU);
        uint256 bal1 = address(this).balance;
        uint256 g0 = gasleft();
        r.claimOnly(TOK_AMU, PID_AMU);
        emit log_named_uint("claim_only_gas", g0 - gasleft());
        emit log_named_uint("claim_only_net_after_buy", address(this).balance - bal1);
        (uint p1,) = pending(PID_AMU);
        emit log_named_uint("pending_after", p1);
        emit log_named_uint("total_net_vs_start", address(this).balance - bal0);
    }
}
