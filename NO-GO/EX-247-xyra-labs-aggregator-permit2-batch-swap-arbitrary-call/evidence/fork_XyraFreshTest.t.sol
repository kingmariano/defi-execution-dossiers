// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

interface Vm {
    function createSelectFork(string calldata, uint256) external returns (uint256);
    function readFile(string calldata) external returns (string memory);
    function envString(string calldata) external view returns (string memory);
    function envOr(string calldata, uint256) external view returns (uint256);
    function prank(address) external;
    function sign(uint256, bytes32) external returns (uint8, bytes32, bytes32);
    function addr(uint256) external returns (address);
    function deal(address, uint256) external;
    function load(address, bytes32) external view returns (bytes32);
}
interface IERC20 {
    function balanceOf(address) external view returns (uint256);
    function allowance(address,address) external view returns (uint256);
}
interface IRouter {
    function getAmountsOut(uint256,address[] calldata) external view returns (uint256[] memory);
}
contract FreshTest {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant DIAMOND = 0xA1BB807fF6701f4e1b404Eb35Da55d8E9f3fb25c;
    address constant OWNER = 0x3f80A4947a59406501D0e4216b9D1539DBE38fAd;
    address constant BLCK = 0xb986A63DBB567E2DBB97436ae917cEaB4C50407c;
    address constant WPOL = 0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270;
    address constant WMATIC = 0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270;
    address constant QS_ROUTER = 0xa5E0829CaCEd8fFDD4De3c43696c57F7D7A678ff;
    address constant QS_PAIR = 0xe4B60C0DeC60dcD8F8444fb4C292Ed100c5D0116;
    address constant PERMIT2 = 0x000000000022D473030F116dDEE9F6B43aC78BA3;

    event log_named_uint(string key, uint256 val);
    event log_named_address(string key, address val);

    function hexToBytes(string memory s) internal pure returns (bytes memory) {
        bytes memory b = bytes(s);
        require(b.length >= 2 && b[0] == '0' && (b[1] == 'x' || b[1] == 'X'), "hex");
        bytes memory out = new bytes((b.length - 2) / 2);
        for (uint256 i = 0; i < out.length; i++) {
            uint8 hi = uint8(b[2 + i * 2]);
            uint8 lo = uint8(b[3 + i * 2]);
            hi = hi >= 97 ? hi - 87 : (hi >= 65 ? hi - 55 : hi - 48);
            lo = lo >= 97 ? lo - 87 : (lo >= 65 ? lo - 55 : lo - 48);
            out[i] = bytes1(hi * 16 + lo);
        }
        return out;
    }
    function writeAddr(bytes memory buf, uint256 off, address a) internal pure {
        bytes32 w = bytes32(uint256(uint160(a)));
        assembly { mstore(add(add(buf, 32), off), w) }
    }
    function writeU256(bytes memory buf, uint256 off, uint256 v) internal pure {
        bytes32 w = bytes32(v);
        assembly { mstore(add(add(buf, 32), off), w) }
    }
    function hashPermit(address token, uint160 amount, uint48 exp, uint48 nonce, address spender, uint256 deadline)
        internal view returns (bytes32)
    {
        bytes32 domain = keccak256(abi.encode(
            keccak256("EIP712Domain(string name,uint256 chainId,address verifyingContract)"),
            keccak256("Permit2"), block.chainid, PERMIT2));
        bytes32 detailsHash = keccak256(abi.encode(
            keccak256("PermitDetails(address token,uint160 amount,uint48 expiration,uint48 nonce)"),
            token, amount, exp, nonce));
        bytes32 structHash = keccak256(abi.encode(
            keccak256("PermitSingle(PermitDetails details,address spender,uint256 sigDeadline)PermitDetails(address token,uint160 amount,uint48 expiration,uint48 nonce)"),
            detailsHash, spender, deadline));
        return keccak256(abi.encodePacked("\x19\x01", domain, structHash));
    }
    function buildCalldata(address attacker, bytes memory sig) internal returns (bytes memory out) {
        bytes memory pref = hexToBytes(vm.readFile("evidence/prefix.hex"));
        out = new bytes(pref.length + 64 + 384);
        for (uint i = 0; i < pref.length; i++) out[i] = pref[i];
        writeAddr(out, 0x284, attacker); // receiver field from historical tx
        uint256 sigOff = 0x1c4;
        for (uint i = 0; i < sig.length; i++) out[sigOff + i] = sig[i];
        writeU256(out, 0x304, 1);
        writeU256(out, 0x324, 0x20);
        uint256 e = 0x344;
        writeAddr(out, e + 0*32, BLCK);
        writeAddr(out, e + 1*32, WMATIC);
        writeAddr(out, e + 2*32, WPOL);
        writeAddr(out, e + 3*32, WPOL);
        writeU256(out, e + 4*32, 1);
        writeU256(out, e + 5*32, 0xe0);
        writeU256(out, e + 6*32, 0);
        writeU256(out, e + 7*32, 100);
        uint256 cd = e + 8*32;
        out[cd] = 0x23; out[cd+1] = 0xb8; out[cd+2] = 0x72; out[cd+3] = 0xdd;
        for (uint i=4;i<32;i++) out[cd+i]=0;
        writeAddr(out, cd+4, OWNER);
        writeAddr(out, cd+36, attacker);
        writeU256(out, cd+68, 89000e18);
    }
    function test_fresh_pin_state() public {
        vm.createSelectFork(vm.envString("POLYGON_FRESH_RPC"), vm.envOr("PIN", 99928318));
        require(DIAMOND.code.length == 4152, "diamond code size");
        require(BLCK.code.length == 7345, "blck code size");
        // facetAddress(bytes4) selector 0xcdffacc6
        (bool ok, bytes memory ret) = DIAMOND.staticcall(abi.encodeWithSelector(bytes4(0xcdffacc6), bytes4(0xf5d29362)));
        require(ok, "facetAddress call failed");
        address facet = address(uint160(uint256(bytes32(ret))));
        emit log_named_address("facet_f5d29362", facet);
        require(facet == 0x3bddfe817B98c35c26376DCB1c1E3517B9E955cf, "facet changed");
        require(facet.code.length == 7808, "facet code len");
        // BLCK stor10[OWNER] at mapping slot 10 must be 0
        bytes32 slot = keccak256(abi.encode(OWNER, uint256(10)));
        bytes32 val = vm.load(BLCK, slot);
        uint256 ownerAllowFlag = uint256(val);
        emit log_named_uint("owner_stor10_value", ownerAllowFlag);
        require(ownerAllowFlag == 0, "stor10 owner changed");
        emit log_named_uint("owner_balance", IERC20(BLCK).balanceOf(OWNER));
        emit log_named_uint("owner_allowance_diamond", IERC20(BLCK).allowance(OWNER, DIAMOND));
        emit log_named_uint("owner_stor10_slot_index", uint256(slot));
        address[] memory path = new address[](2); path[0]=BLCK; path[1]=WMATIC;
        uint256[] memory outs = IRouter(QS_ROUTER).getAmountsOut(89000e18, path);
        emit log_named_uint("getAmountsOut_WMATIC", outs[1]);
        emit log_named_uint("quote_gross_usd_1e18price_check", outs[1]);
        require(outs[1] > 18e18 && outs[1] < 19e18, "unexpected quote");
    }
    function test_fresh_blck_drain_reverts() public {
        vm.createSelectFork(vm.envString("POLYGON_FRESH_RPC"), vm.envOr("PIN", 99928318));
        uint256 pk = uint256(keccak256("ex247-fork-test-key-1"));
        address attacker = vm.addr(pk);
        vm.deal(attacker, 1 ether);
        uint48 exp = type(uint48).max;
        uint256 deadline = type(uint256).max;
        bytes32 digest = hashPermit(WPOL, 1, exp, 0, DIAMOND, deadline);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        bytes memory sig = abi.encodePacked(r, s, v);
        bytes memory data = buildCalldata(attacker, sig);
        uint256 ownerBefore = IERC20(BLCK).balanceOf(OWNER);
        vm.prank(attacker);
        (bool ok, ) = DIAMOND.call(data);
        emit log_named_uint("diamond_call_success_1_true", ok ? 1 : 0);
        require(!ok, "expected revert at BLCK transferFrom");
        require(IERC20(BLCK).balanceOf(OWNER) == ownerBefore, "owner changed");
    }
    function test_direct_transferFrom_from_diamond_reverts() public {
        vm.createSelectFork(vm.envString("POLYGON_FRESH_RPC"), vm.envOr("PIN", 99928318));
        address attacker = address(0x7015a8cde7FDDDd52569567faA6a7407b6f2bE13);
        vm.prank(DIAMOND);
        (bool ok, bytes memory ret) = BLCK.call(abi.encodeWithSelector(bytes4(0x23b872dd), OWNER, attacker, 89000e18));
        emit log_named_uint("direct_transferFrom_success_1_true", ok ? 1 : 0);
        emit log_named_uint("revert_data_len", ret.length);
        require(!ok, "expected transferFrom revert");
    }
}
