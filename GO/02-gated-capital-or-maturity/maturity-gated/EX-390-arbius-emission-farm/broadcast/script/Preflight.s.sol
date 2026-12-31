// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;
import {Script, console2} from "forge-std/Script.sol";

interface IEngineView {
    function owner() external view returns(address);
    function pauser() external view returns(address);
    function paused() external view returns(bool);
    function version() external view returns(uint256);
    function getReward() external view returns(uint256);
    function getPsuedoTotalSupply() external view returns(uint256);
    function getValidatorMinimum() external view returns(uint256);
    function totalHeld() external view returns(uint256);
    function accruedFees() external view returns(uint256);
    function veRewards() external view returns(uint256);
    function masterContesterRegistry() external view returns(address);
    function veStaking() external view returns(address);
    function voter() external view returns(address);
    function masterContesterVoteAdder() external view returns(uint32);
    function minClaimSolutionTime() external view returns(uint256);
    function exitValidatorMinUnlockTime() external view returns(uint256);
    function solutionsStakeAmount() external view returns(uint256);
    function models(bytes32) external view returns(uint256 fee, address addr, uint256 rate, bytes memory cid);
    }
interface IERC20V { function balanceOf(address) external view returns(uint256); }
interface IMCR { function getMasterContesters() external view returns(address[] memory); function masterContesterCount() external view returns(uint256); }
interface IVoter { function getGaugeMultiplier(bytes32) external view returns(uint256); function isGauge(bytes32) external view returns(bool); }

contract Preflight is Script {
    address constant ENGINE = 0x9b51Ef044d3486A1fB0A2D55A6e0CeeAdd323E66;
    address constant AIUS = 0x4a24B101728e07A52053c13FB4dB2BcF490CAbc3;
    address constant MCR = 0x64Dd63B7e41D0DfD3B55fC9ae5990464a7890F9D;
    address constant VOTER = 0x80E9B3dA81258705eC7C3DC89a799b78f2c68968;
    bytes32 constant MODEL1 = bytes32(uint256(0xa473c70e9d7c872ac948d20546bc79db55fa64ca325a4b229aaffddb7f86aae0));

    function run() external view {
        uint256 cid = block.chainid;
        require(cid == 42161, "ABORT: chain id != 42161 Arbitrum One");
        IEngineView eng = IEngineView(ENGINE);
        require(!eng.paused(), "ABORT: engine paused");
        require(eng.version() == 6, "ABORT: engine version != 6");
        require(eng.minClaimSolutionTime() >= 3600, "ABORT: claim delay changed unexpectedly");
        require(eng.exitValidatorMinUnlockTime() >= 259200, "ABORT: unlock delay changed unexpectedly");
        (uint256 fee, address maddr, uint256 rate,) = eng.models(MODEL1);
        require(fee == 3500000000000000, "ABORT: model1 fee changed");
        require(rate == 1e18, "ABORT: model1 rate changed");
        require(IVoter(VOTER).isGauge(MODEL1), "ABORT: model1 gauge not alive");
        uint256 mult = IVoter(VOTER).getGaugeMultiplier(MODEL1);
        address[] memory mc = IMCR(MCR).getMasterContesters();
        require(mc.length == 0, "ABORT: master contesters exist - contestation now possible");
        require(IMCR(MCR).masterContesterCount() == 1, "ABORT: masterContesterCount changed");
        console2.log("CHAIN_ID", cid);
        console2.log("BLOCK", block.number);
        console2.log("engine_owner", eng.owner());
        console2.log("paused", eng.paused());
        console2.log("model1_fee", fee);
        console2.log("model1_addr", maddr);
        console2.log("model1_rate", rate);
        console2.log("gauge_multiplier", mult);
        console2.log("getReward_wei", eng.getReward());
        console2.log("pseudoTotalSupply_wei", eng.getPsuedoTotalSupply());
        console2.log("validatorMinimum_wei", eng.getValidatorMinimum());
        console2.log("totalHeld_wei", eng.totalHeld());
        console2.log("accruedFees_wei", eng.accruedFees());
        console2.log("veRewards_wei", eng.veRewards());
        console2.log("masterContesters_len", mc.length);
        console2.log("engine_aius_balance", IERC20V(AIUS).balanceOf(ENGINE));
        console2.log("PRIVATE_MEMPOOL", "Arbitrum sequencer-first private: use bloXroute Protect/Builder or Merkle/Titan via PRIVATE_RPC_URL; avoid public broadcast");
        console2.log("PREFLIGHT_OK");
    }
}
