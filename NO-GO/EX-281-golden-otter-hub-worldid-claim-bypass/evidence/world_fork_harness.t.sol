// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;
interface Vm {
    function createSelectFork(string calldata, uint256) external returns (uint256);
    function deal(address,uint256) external;
    function prank(address) external;
    function startPrank(address) external;
    function stopPrank() external;
    function store(address,bytes32,bytes32) external;
}
interface IERC20 { function balanceOf(address) external view returns (uint256); function totalSupply() external view returns (uint256); }

contract Claimer {
    address constant DAILY = 0xE970563e587fD975E38260df145EedA0fFa3341B;
    function fire() external returns (bool ok, bytes memory ret) {
        uint256[8] memory p;
        bytes memory cd = abi.encodeWithSelector(bytes4(0x752d7b7c), uint256(1), uint256(2), p, bytes(""));
        (ok, ret) = DAILY.call(cd);
    }
    receive() external payable {}
}
contract Batcher {
    address constant DAILY = 0xE970563e587fD975E38260df145EedA0fFa3341B;
    function fireMany(uint256 n) external returns (uint256 successes) {
        uint256[8] memory p;
        bytes memory cd = abi.encodeWithSelector(bytes4(0x752d7b7c), uint256(1), uint256(2), p, bytes(""));
        for (uint i=0;i<n;i++) {
            Claimer c = new Claimer();
            (bool ok, ) = address(c).call(abi.encodeWithSignature("fire()"));
            if (ok) successes++;
        }
    }
}
contract WorldTest {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant DAILY = 0xE970563e587fD975E38260df145EedA0fFa3341B;
    address constant BOTR = 0x00471C596755C5EB197a3e43683534b4858C2c0f;
    address constant WORLDID = 0x17B354dD2595411ff79041f930e491A4Df39A278;
    uint256 constant PIN = 39629520;
    event log_named_uint(string key, uint256 val);
    event log_named_string(string key, string val);
    event log_named_bytes(string key, bytes val);

    function setUp() public { vm.createSelectFork("https://worldchain-mainnet.g.alchemy.com/public", PIN); }

    function _u(address a, bytes memory d) internal view returns (uint256) {
        (bool ok, bytes memory r) = a.staticcall(d);
        require(ok, "view");
        return abi.decode(r,(uint256));
    }
    function _claim(bytes memory cd, address user) internal returns (bool ok, uint256 gasUsed, bytes memory ret) {
        vm.prank(user);
        uint256 g = gasleft();
        (ok, ret) = DAILY.call(cd);
        gasUsed = g - gasleft();
    }
    function test_claim_fresh() public {
        uint256[8] memory p;
        bytes memory cd = abi.encodeWithSelector(bytes4(0x752d7b7c), uint256(1), uint256(2), p, bytes(""));
        emit log_named_uint("ts", block.timestamp);
        emit log_named_uint("day", block.timestamp/86400);
        emit log_named_uint("totalSupply before", _u(BOTR, abi.encodeWithSignature("totalSupply()")));
        emit log_named_uint("dailyMinted before", _u(DAILY, abi.encodeWithSelector(bytes4(0x0d5c4430))));
        emit log_named_uint("lastMintDay before", _u(DAILY, abi.encodeWithSelector(bytes4(0xe27cafb9))));
        emit log_named_uint("claimAmount", _u(DAILY, abi.encodeWithSelector(bytes4(0x00b5d2c9))));
        emit log_named_uint("dailyLimit", _u(DAILY, abi.encodeWithSelector(bytes4(0x248ec326))));
        address u = address(0xA11CE);
        (bool ok, uint256 gasUsed, bytes memory ret) = _claim(cd, u);
        emit log_named_string("claim1 ok", ok?"yes":"no");
        emit log_named_uint("claim1 gas", gasUsed);
        emit log_named_uint("u BOTR", IERC20(BOTR).balanceOf(u));
        emit log_named_uint("totalSupply after", _u(BOTR, abi.encodeWithSignature("totalSupply()")));
        emit log_named_uint("dailyMinted after", _u(DAILY, abi.encodeWithSelector(bytes4(0x0d5c4430))));
        emit log_named_uint("lastMintDay after", _u(DAILY, abi.encodeWithSelector(bytes4(0xe27cafb9))));
        emit log_named_uint("lastClaim u", _u(DAILY, abi.encodeWithSelector(bytes4(0x5c16e15e), u)));
        (ok, gasUsed, ret) = _claim(cd, u);
        emit log_named_string("claim2 same user ok", ok?"yes":"no");
        emit log_named_uint("claim2 gas", gasUsed);
        emit log_named_bytes("claim2 ret", ret);
        address u2 = address(0xB0B);
        (ok, gasUsed, ret) = _claim(cd, u2);
        emit log_named_string("claim3 fresh user ok", ok?"yes":"no");
        emit log_named_uint("claim3 gas", gasUsed);
        emit log_named_uint("u2 BOTR", IERC20(BOTR).balanceOf(u2));
        emit log_named_uint("dailyMinted after3", _u(DAILY, abi.encodeWithSelector(bytes4(0x0d5c4430))));
    }
    function test_batch_gas() public {
        Batcher b = new Batcher();
        uint256 g = gasleft();
        uint256 succ = b.fireMany(3);
        uint256 used = g - gasleft();
        emit log_named_uint("batch successes", succ);
        emit log_named_uint("batch total gas", used);
        emit log_named_uint("batch gas per claim", used/3);
    }
    function test_cap_override() public {
        // set dailyMinted slot3 to limit and lastMintDay slot4 to current day
        vm.store(DAILY, bytes32(uint256(3)), bytes32(uint256(20000e18)));
        vm.store(DAILY, bytes32(uint256(4)), bytes32(block.timestamp/86400));
        uint256[8] memory p;
        bytes memory cd = abi.encodeWithSelector(bytes4(0x752d7b7c), uint256(1), uint256(2), p, bytes(""));
        (bool ok, uint256 gasUsed, bytes memory ret) = _claim(cd, address(0xC0FFEE));
        emit log_named_string("claim at cap ok", ok?"yes":"no");
        emit log_named_uint("claim at cap gas", gasUsed);
        emit log_named_bytes("claim at cap ret", ret);
    }
    function test_worldid_direct_revert() public {
        uint256[8] memory p;
        bytes memory cd = abi.encodeWithSelector(bytes4(0x3bc778e3), uint256(1), uint256(1), uint256(uint160(address(0xA11CE))), uint256(2), uint256(0), p);
        (bool ok, bytes memory ret) = WORLDID.staticcall(cd);
        emit log_named_string("worldid direct ok", ok?"yes":"no");
        emit log_named_bytes("worldid ret", ret);
    }
}
