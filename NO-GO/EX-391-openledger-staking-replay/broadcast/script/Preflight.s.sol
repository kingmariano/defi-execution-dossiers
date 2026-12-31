// SPDX-License-Identifier: MIT
pragma solidity 0.8.27;
import {Script, console2} from "forge-std/Script.sol";

interface IStakingV {
    function nextStakeId() external view returns (uint256);
    function owner() external view returns (address);
    function replayGuard(bytes32) external view returns (bool);
    function configs(uint256) external view returns (address bank,address manager,address token,uint256 interestRate,uint256 stakeDuration,uint256 cooldownDuration,uint256 maxStake,uint256 minStake,bool isActive,bool isTopupEnabled,bool isPublic);
}
interface IERC20V { function balanceOf(address) external view returns (uint256); function totalSupply() external view returns (uint256); }

contract Preflight is Script {
    address constant STAKING_P1 = 0x339c888C71605937661F58F6115B693f6a62057D;
    address constant BANK_P1 = 0xd12A277f2F0f66d187F6cEaf32654bBBeFFdb143;
    address constant OPEN = 0xA227Cc36938f0c9E09CE0e64dfab226cad739447;
    address constant WETH = 0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2;
    bytes constant SIG_P1 = hex"4581a8efc1efa2a76f271fd36f3e014ab75eb4a1b146f333835291ba72f283817c33ae3d44ca18d6849dc31dfeda6e43425aae40d476f9aa7ee7d6c074adf39e1c";

    function run() external view {
        require(block.chainid == 1, "ABORT: chain id != 1 Ethereum mainnet");
        IStakingV s = IStakingV(STAKING_P1);
        (address bank,address manager,address token,,uint256 duration,uint256 cooldown,,,bool active,,bool isPublic) = s.configs(1);
        console2.log("CHAIN_ID", block.chainid);
        console2.log("BLOCK", block.number);
        console2.log("staking_p1", STAKING_P1);
        console2.log("bank_from_config", bank);
        console2.log("manager", manager);
        console2.log("token", token);
        console2.log("stakeDuration", duration);
        console2.log("cooldownDuration", cooldown);
        console2.log("isActive", active);
        console2.log("isPublic", isPublic);
        console2.log("nextStakeId", s.nextStakeId());
        console2.log("bank_OPEN_balance", IERC20V(OPEN).balanceOf(BANK_P1));
        console2.log("OPEN_totalSupply", IERC20V(OPEN).totalSupply());
        console2.log("original_sig_replayGuard", s.replayGuard(keccak256(SIG_P1)) ? 1 : 0);
        console2.log("VERDICT_NO_GO_GATE", "requestUnstakeWithCommitment binds msg.sender as signed recipient; only permit recipient/manager-signed fresh permit can execute");
        console2.log("PREFLIGHT_OK");
    }
}
