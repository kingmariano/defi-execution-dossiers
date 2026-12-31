// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface Vm {
    function createSelectFork(string calldata rpcUrl, uint256 blockNumber) external returns (uint256);
    function deal(address who, uint256 newBalance) external;
    function envString(string calldata name) external view returns (string memory);
    function envUint(string calldata name) external view returns (uint256);
}
interface IERC20 {
    function balanceOf(address) external view returns (uint256);
    function totalSupply() external view returns (uint256);
    function getPriorVotes(address,uint256) external view returns (uint256);
    function delegate(address) external;
}
interface IPair {
    function getReserves() external view returns (uint112,uint112,uint32);
    function swap(uint256 amount0Out, uint256 amount1Out, address to, bytes calldata data) external;
}
interface IGovernor {
    function createDefaultPropose(address[] calldata targets, uint256[] calldata values, string[] calldata signatures, bytes[] calldata calldatas, string calldata description) external returns (uint256);
    function getAllowedTargets() external view returns (address[] memory);
    function proposalThreshold(uint256) external view returns (uint256);
    function quorumVotes(uint256) external view returns (uint256);
    function _proposalCount() external view returns (uint256);
}
interface ITeamPool {
    function owner() external view returns (address);
    function _PACT() external view returns (address);
}

contract SimpleReceiver {
    receive() external payable {}
}

contract P2PB2BETHLiveTest {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant PACT = 0x66e7CE35578A37209d01F99F3d2fF271f981F581;
    address constant GOV = 0x13c674c7F56232592c19e5fBBa345b8D3A9DC99f;
    address constant TEAMPOOL = 0x3d16dF5a174D86F036ba31f43292C2496BB764Ac;
    address constant BASEPOOL = 0x67b8a88106A225903974ba70FA8DfB2eEe5b1d63;
    address constant PACTSWAP_PAIR = 0x78A84Be0fdA4FC6c94F2e927F417432eF9F53882;
    address constant UNI_PAIR = 0x2350bA305b6d00B9fD070BA0E75fb7511063653c;
    uint256 constant PIN = 26682326;
    event log_named_uint(string key, uint256 val);
    event log_named_int(string key, int256 val);
    event log_named_string(string key, string val);

    function setUp() public {
        vm.createSelectFork(vm.envString("FORK_URL"), vm.envUint("FORK_BLOCK"));
        require(block.chainid == 1, "eth fork required");
    }

    function test_live_eth_negative_controls() public {
        IERC20 pact = IERC20(PACT);
        IGovernor gov = IGovernor(GOV);
        uint256 pairBal = pact.balanceOf(PACTSWAP_PAIR);
        uint256 uniBal = pact.balanceOf(UNI_PAIR);
        uint256 threshold = gov.proposalThreshold(0);
        uint256 quorum = gov.quorumVotes(0);
        emit log_named_uint("pact_pair_balance", pairBal);
        emit log_named_uint("uni_pair_balance", uniBal);
        emit log_named_uint("total_dex_pact", pairBal + uniBal);
        emit log_named_uint("threshold", threshold);
        emit log_named_uint("quorum", quorum);
        emit log_named_uint("teamPool_pact", pact.balanceOf(TEAMPOOL));
        emit log_named_uint("basePool_pact", pact.balanceOf(BASEPOOL));
        emit log_named_uint("teamPool_owner_is_gov", ITeamPool(TEAMPOOL).owner() == GOV ? 1 : 0);
        emit log_named_uint("proposalCount", gov._proposalCount());
        emit log_named_uint("gov_votes", pact.getPriorVotes(GOV, block.number - 1));

        // Negative control 1: cannot flash-borrow 1.3M PACT from the largest ETH PACT pool (only 44,703.8 PACT).
        require(pairBal < threshold, "pair unexpectedly above threshold");
        SimpleReceiver r = new SimpleReceiver();
        (bool ok,) = PACTSWAP_PAIR.call(abi.encodeWithSignature("swap(uint256,uint256,address,bytes)", threshold, 0, address(r), bytes("")));
        emit log_named_uint("flash_1_3m_swap_ok", ok ? 1 : 0);
        require(!ok, "flash borrow unexpectedly succeeded");

        // Negative control 2: zero-vote account cannot create proposal.
        address attacker = address(0xBEEF);
        vm.deal(attacker, 1 ether);
        address[] memory targets = new address[](1);
        targets[0] = BASEPOOL;
        uint256[] memory values = new uint256[](1);
        string[] memory sigs = new string[](1);
        sigs[0] = "buylimitsUpdate(uint256)";
        bytes[] memory datas = new bytes[](1);
        datas[0] = abi.encode(uint256(0));
        (bool ok2,) = GOV.call(abi.encodeWithSignature("createDefaultPropose(address[],uint256[],string[],bytes[],string)", targets, values, sigs, datas, "probe"));
        emit log_named_uint("zero_vote_propose_ok", ok2 ? 1 : 0);
        require(!ok2, "zero-vote proposal unexpectedly succeeded");

        // Negative control 3: TeamPool is not an allowed target on ETH.
        address[] memory allowed = gov.getAllowedTargets();
        bool teamAllowed = false;
        for (uint i=0;i<allowed.length;i++) if (allowed[i]==TEAMPOOL) teamAllowed = true;
        emit log_named_uint("teamPool_allowed", teamAllowed ? 1 : 0);
        require(!teamAllowed, "TeamPool unexpectedly allowed");
    }
}
