// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;
import {Vm,IEscrowPF,IMarketPF,IGamePF} from "./Common.sol";
contract Preflight {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant MARKET = 0x681CbdC19d25705A03E71D431CC47693c69f0299;
    address constant ADAPTER= 0x5FE01caeE2389c9D71ee0F7b26a938167cf21bd4;
    address constant GAME   = 0x750DFB2EE21e9cEb361fdb7bAe2C74AD8D427a51;
    address constant ESCROW = 0x4253fbD3c0DbdaD1919F1aAA8e69F63E8A9DeaFa;
    event PreflightOK(uint64 round, uint64 validated, uint64 lastSeq, uint64 through);
    function run() external {
        vm.createSelectFork(vm.envString("RPC_URL"));
        uint64 round = uint64(vm.envOr("ROUND", uint256(15)));
        uint64 through = uint64(vm.envOr("THROUGH", uint256(0)));
        require(IMarketPF(MARKET).marketFloorBps() == 0, "ABORT: marketFloorBps != 0 (bug fixed)");
        require(IMarketPF(MARKET).ADAPTER() == ADAPTER, "ABORT: ADAPTER changed");
        require(!IGamePF(GAME).deactivated(), "ABORT: game deactivated");
        (uint64 lastSeq, uint64 validated, , bool closed) = IEscrowPF(ESCROW).rounds(round);
        require(!closed, "ABORT: round closed");
        require(validated > 0 && validated < lastSeq, "ABORT: no pending authenticated prefix (validated==lastSeq or zero) - NO-GO at pin");
        if (through == 0) through = lastSeq;
        require(through > validated && through <= lastSeq, "ABORT: through outside pending prefix");
        require(through - validated <= 100, "ABORT: chunk >100");
        emit PreflightOK(round, validated, lastSeq, through);
    }
}
