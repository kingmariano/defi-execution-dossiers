// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.20;

interface Vm {
    function envUint(string calldata) external view returns (uint256);
    function envOr(string calldata, uint256) external view returns (uint256);
    function startBroadcast(uint256 privateKey) external;
    function stopBroadcast() external;
}
interface IERC20S { function decimals() external view returns (uint8); }
interface IE2S {
    function totalSupply() external view returns (uint256);
    function circulatingSupply() external view returns (uint256);
}
interface IE3S {
    function epoch() external view returns (uint256,uint256,uint32,uint32);
    function contractBalance() external view returns (uint256);
}
interface IT2S {
    function excessReserves() external view returns (uint256);
    function totalReserves() external view returns (uint256);
}
interface IDCS {
    function nextEpochTime() external view returns (uint32);
    function epochLength() external view returns (uint32);
}
import {MidasAttack} from "../src/MidasAttack.sol";

/// Guarded single-tx deployer for MidasAttack.
/// NEVER broadcasts unless CONFIRM_BROADCAST=1, PRIVATE_KEY env set, and live chain/state checks pass.
contract MidasAttackScript {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    IE2S constant E2 = IE2S(0xeef736feFC77B9a49C6e6200FCf74BFc074a5080);
    IE3S constant E3 = IE3S(0xE752ED6e6e7aab8DF272804c6EdC242056dFB5E1);
    IT2S constant T2 = IT2S(0x6D9Cfb705C7b7A5ca1C4565A47Fa1b26FC1bE3d0);
    IDCS constant DC = IDCS(0xE4631790249Be4Db1AE8905b4144c85D80BA56e2);
    IERC20S constant CROWN = IERC20S(0x39912D83acb4A373321387300f4FBE88Aa5d6F14);

    function run() external {
        require(block.chainid == 43114, "wrong chain: Avalanche 43114 required");
        require(vm.envOr("CONFIRM_BROADCAST", uint256(0)) == 1, "set CONFIRM_BROADCAST=1 to broadcast");
        require(CROWN.decimals() == 9, "CROWN decimals changed");
        require(E2.circulatingSupply() == 1, "E2 circulating state changed; re-audit before broadcast");
        require(T2.excessReserves() > 1e18, "no excess reserves");
        (,uint256 dist,uint32 len,uint32 endTime) = E3.epoch();
        // require epoch overdue so rebase path executes
        require(endTime <= uint32(block.timestamp), "epoch not yet overdue");
        require(len == 28800, "epoch length changed");
        require(DC.nextEpochTime() <= uint32(block.timestamp), "distributor not overdue");
        uint256 nRebase = vm.envOr("N_REBASE", uint256(2));
        require(nRebase >= 1 && nRebase <= 20, "N_REBASE out of economic range 1..20");
        uint256 seed = vm.envOr("SEED_WEI", uint256(100000000000000)); // 0.0001 AVAX
        uint256 pk = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(pk);
        new MidasAttack{value: seed}(nRebase);
        vm.stopBroadcast();
    }
}
