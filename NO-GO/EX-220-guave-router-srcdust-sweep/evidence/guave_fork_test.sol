// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {IGuaveRouter, IERC20} from "../src/IGuave.sol";

contract GuaveFreshDustTest is Test {
    IGuaveRouter constant BASE_ROUTER = IGuaveRouter(0x94583743e729377367ccF6B7cC5a973A62be9e99);
    IGuaveRouter constant POLY_ROUTER = IGuaveRouter(0x00d257E6B67370F4CfF49fE25d6c1A2e3DA452f6);
    address constant KYBER_META = 0x6131B5fae19EA4f9D964eAc0408E4408b66337b5;
    uint256 constant BASE_PIN = 74773568;
    uint256 constant POLYGON_PIN = 99626327;

    address[] baseTokens = [
        0xBE5f0E1de25b5031f6a8Ba2b3eD94A1079954CA3,
        0x51b92122fe58883601fbA4e99Fc6F7f98ce0D1e0,
        0xA8DEF24B9e5cF402E14D6f94e2e460499377d3aa,
        0xB200000000000000000000000FBeA5615f987111,
        0xb200000000000000000000367C3ad78777576713,
        0xb2000000000000000000002F2Ec0b841E5AaCFbd,
        0x158609Cc4E5E1Eb12d8D03329860E597d8048358,
        0xa530054B71c1Aeb63B2B4C7BF42773e2D6167323,
        0xbA42a3f0b0dBaDEeaa974C1D30dd46aBc7845468,
        0xA00302D7Ff6748f279058a20E92D18f38BF7df46,
        0x8BAE29C22c2738a50B711a274B2fD99bDC7934A1,
        0x3c9d20389406Bc2F478A5c594bE9dD76C10c2FC4,
        0xB200000000000000000000b23567AB79B58462d3,
        0xB200000000000000000000BD2E4630F7C783805A,
        0xB200000000000000000000F15E2f103D2AEc6ccC,
        0xb2000000000000000000000064923571b1CC0000,
        0x3D8e5BAa1f7c566cE0085C194Fe783c702e9e3a2,
        0xb2000000000000000000002877e0F4D702d567F5,
        0x7500cBc8efC0B9ef54E44fDfE816683c1de3C185,
        0xb20000000000000000000081EF1DdF3492de3766,
        0x96BE7F2970d6cC83bFF94A51027955214C3fD397,
        0x3f2EB20393e5f35e1cF4C024D90f8741A5e80454
    ];

    address[] polyTokens = [
        0xfB106B267d23A037893509E361275DCea6f55266,
        0x3504C1Bb5D78aC46C2FeFD3F70703a57c0D14Bc0,
        0x1Dd051CDb0e60e28ddc47EA2278285E43F4Df681,
        0xEB7aC98e4FfF85FaBA8EcAa10d0DED182b3294af,
        0xC098fF539Aa6354860D3D26753c673217B258D68,
        0x000E82652A3c0eA435E2fC67B436afB33E60F000
    ];

    function _runSweeps(address router, address[] memory toks, string memory chainTag) internal {
        address attacker = makeAddr("attacker");
        uint256 fee = IGuaveRouter(router).tierFees(0);
        uint256 okCount;
        uint256 failCount;
        uint256 totalHeldOk;
        for (uint256 i; i < toks.length; i++) {
            address token = toks[i];
            uint256 clen;
            assembly { clen := extcodesize(token) }
            if (clen <= 1) {
                emit log_named_string("SKIP_INVALID_1BYTE_CODE chain", chainTag);
                emit log_named_address("token", token);
                continue;
            }
            uint256 held;
            try IERC20(token).balanceOf(router) returns (uint256 b) { held = b; } catch {
                emit log_named_string("BALANCEOF_REVERT chain", chainTag);
                emit log_named_address("token", token);
                failCount++;
                continue;
            }
            if (held == 0) continue;
            emit log_named_string("chain", chainTag);
            emit log_named_address("token", token);
            emit log_named_uint("held", held);
            vm.deal(attacker, fee);
            uint256 g0 = gasleft();
            vm.prank(attacker);
            try IGuaveRouter(router).swap{value: fee}(KYBER_META, token, 0, token, 0, hex"8da5cb5b") returns (uint256 dstAmount) {
                uint256 gUsed = g0 - gasleft();
                uint256 got = IERC20(token).balanceOf(attacker);
                emit log_named_uint("SUCCESS gas_used", gUsed);
                emit log_named_uint("dstAmount", dstAmount);
                emit log_named_uint("attacker_got", got);
                emit log_named_uint("router_after", IERC20(token).balanceOf(router));
                require(got == held, "attacker delta mismatch");
                require(IGuaveRouter(router).tierFees(0) == fee, "fee changed");
                okCount++;
                totalHeldOk += held;
            } catch (bytes memory reason) {
                emit log_named_string("FAILED token", chainTag);
                emit log_named_bytes("revert", reason);
                failCount++;
            }
        }
        emit log_named_uint("TOTAL_SWEEP_OK", okCount);
        emit log_named_uint("TOTAL_SWEEP_FAIL", failCount);
        emit log_named_uint("TOTAL_HELD_OK_RAW", totalHeldOk);
    }

    function test_fork_polygon_fresh_all_tokens() public {
        vm.createSelectFork("https://polygon.drpc.org", POLYGON_PIN);
        require(POLY_ROUTER.whitelistedRouters(KYBER_META), "kyber not whitelisted");
        _runSweeps(address(POLY_ROUTER), polyTokens, "polygon");
    }

    function test_fork_base_fresh_all_tokens() public {
        vm.createSelectFork("https://base-rpc.publicnode.com", BASE_PIN);
        require(BASE_ROUTER.whitelistedRouters(KYBER_META), "kyber not whitelisted");
        _runSweeps(address(BASE_ROUTER), baseTokens, "base");
    }

    function test_fork_polygon_negative_controls() public {
        vm.createSelectFork("https://polygon.drpc.org", POLYGON_PIN);
        address attacker = makeAddr("attacker");
        uint256 fee = POLY_ROUTER.tierFees(0);
        // 1. no fee reverts InsufficientFee
        vm.prank(attacker);
        vm.expectRevert();
        POLY_ROUTER.swap(KYBER_META, polyTokens[0], 0, polyTokens[0], 0, hex"8da5cb5b");
        // 2. non-whitelisted router reverts RouterNotWhitelisted
        vm.deal(attacker, fee);
        vm.prank(attacker);
        vm.expectRevert();
        POLY_ROUTER.swap(address(0xdead), polyTokens[0], 0, polyTokens[0], 0, hex"8da5cb5b");
        // 3. tier clamp: high tier (9) charges tierCount-1 fee (tier 8), caller with only tier0 fee reverts
        vm.prank(attacker);
        vm.expectRevert();
        POLY_ROUTER.swap(KYBER_META, polyTokens[0], 0, polyTokens[0], 9, hex"8da5cb5b");
        emit log_named_uint("negative_controls_checked", 3);
    }

    function test_fork_base_negative_controls() public {
        vm.createSelectFork("https://base-rpc.publicnode.com", BASE_PIN);
        address attacker = makeAddr("attacker");
        uint256 fee = BASE_ROUTER.tierFees(0);
        vm.prank(attacker);
        vm.expectRevert();
        BASE_ROUTER.swap(KYBER_META, baseTokens[0], 0, baseTokens[0], 0, hex"8da5cb5b");
        vm.deal(attacker, fee);
        vm.prank(attacker);
        vm.expectRevert();
        BASE_ROUTER.swap(address(0xdead), baseTokens[0], 0, baseTokens[0], 0, hex"8da5cb5b");
        emit log_named_uint("negative_controls_checked", 2);
    }
}
