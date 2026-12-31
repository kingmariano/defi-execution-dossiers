// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console2} from "forge-std/Script.sol";
import {StremeFarmer} from "../src/StremeFarmer.sol";

interface IERC20S {
    function balanceOf(address) external view returns (uint256);
    function totalSupply() external view returns (uint256);
}
interface IStakedS {
    function stakeableToken() external view returns (address);
    function pool() external view returns (address);
    function unitDecimals() external view returns (uint256);
    function lockDuration() external view returns (uint256);
    function codehashOk() external view returns (bool);
}
interface IGDAPoolS {
    function getTotalUnits() external view returns (uint128);
    function getTotalFlowRate() external view returns (int96);
}

/// @notice Guarded execution script for EX-379 (Base).
/// Default (no PRIVATE_KEY) is a local simulation using a placeholder sender; no signing.
/// PHASE=setup  -> deploy StremeFarmer, buy+donate tokens, acquire 50% GDA share on 3 pools (900 calls total)
/// PHASE=harvest-> claim accrued rewards on 3 pools and swap reward tokens to WETH for owner.
contract StremeExecute is Script {
    address constant FARMER_PLACEHOLDER = address(0xBEEF);
    address constant WETH = 0x4200000000000000000000000000000000000006;
    address constant ROUTER = 0x2626664c2603336E57B271c5C0b26F421741e481;

    // Pool A (token 0x3eb289..., 175-weth pool 0.0296 WETH) / staked clone / GDA pool
    address constant STAKED_A = 0x41f47C7dC6D77Fc9B397930d7a6009C7Bf115A06;
    address constant TOKEN_A = 0x3eb289b7ad8F1a22649a07f5D903904481A649e3;
    address constant GDA_A = 0x377e73d5FDCD39701d86F6Ebc13930bC16Bbb737;
    // Pool B (TF5)
    address constant STAKED_B = 0x24e9FCf09B6Db5406b65208bfB446158bCebbB7d;
    address constant TOKEN_B = 0x235A8147a0272d6F0B87e58c817431fbE01AEB57;
    address constant GDA_B = 0xe709B411c42BC9D8bb2A7D168216Cd3e72c53dFA;
    // Pool C (token 0x02aa...)
    address constant STAKED_C = 0x169e13C1DaD950555194471784d8A8340fE2eBD0;
    address constant TOKEN_C = 0x02aA38278BacB433837228cd79B8C0C531F447DA;
    address constant GDA_C = 0x5c64b909b30A7FEB8573c6D75D21452dD7207571;

    // 300 calls per pool => 50% of each GDA pool at the pinned block 77071914 (100 calls/chunk)
    uint256 constant A_CALL = 16_666_667e18;
    uint256 constant B_CALL = 16_679_807e18;
    uint256 constant C_CALL = 16_666_667e18;
    string constant EXPECTED_IMPL_PREFIX = "0x363d3d373d3d3d363d7339efc394bfd63391172b59a43a1c613a05de6efb";

    function _sender(uint256 pk) internal view returns (address) {
        if (pk != 0) return vm.addr(pk);
        return vm.envOr("SIM_SENDER", FARMER_PLACEHOLDER);
    }

    function _donation(address token, address staked, uint256 targetPerCall) internal view returns (uint256) {
        uint256 existing = IERC20S(token).balanceOf(staked);
        return targetPerCall > existing ? targetPerCall - existing : 0;
    }

    function _checkState() internal view {
        require(block.chainid == 8453, "wrong chain: Base 8453 required");
        address[3] memory staked = [STAKED_A, STAKED_B, STAKED_C];
        address[3] memory tok = [TOKEN_A, TOKEN_B, TOKEN_C];
        for (uint i; i < 3; i++) {
            require(IStakedS(staked[i]).stakeableToken() == tok[i], "token mismatch");
            require(IStakedS(staked[i]).unitDecimals() == 18, "unitDecimals changed");
            require(IStakedS(staked[i]).lockDuration() == 2_592_000, "lockDuration changed");
            require(IERC20S(tok[i]).totalSupply() > 0, "token inactive");
        }
    }


    function _doSetup(uint256 wrapValue, uint256 dA, uint256 dB, uint256 dC) internal returns (address farmerAddr) {
        StremeFarmer farmer = new StremeFarmer();
        farmerAddr = address(farmer);
        console2.log("StremeFarmer deployed", farmerAddr);
        farmer.wrap{value: wrapValue}();
        farmer.donate(TOKEN_A, STAKED_A, dA);
        farmer.donate(TOKEN_B, STAKED_B, dB);
        farmer.donate(TOKEN_C, STAKED_C, dC);
        for (uint c; c < 3; c++) farmer.stakeBatch(STAKED_A, A_CALL, 100);
        for (uint c; c < 3; c++) farmer.stakeBatch(STAKED_B, B_CALL, 100);
        for (uint c; c < 3; c++) farmer.stakeBatch(STAKED_C, C_CALL, 100);
        farmer.refundWeth();
    }

    function _doHarvest(address farmerAddr, uint256 minOut) internal returns (uint256, uint256, uint256) {
        StremeFarmer farmer = StremeFarmer(payable(farmerAddr));
        return (farmer.harvest(GDA_A, TOKEN_A, minOut), farmer.harvest(GDA_B, TOKEN_B, minOut), farmer.harvest(GDA_C, TOKEN_C, minOut));
    }

    function run() external {
        uint256 pk = vm.envOr("PRIVATE_KEY", uint256(0));
        address sender = _sender(pk);
        if (pk == 0) vm.deal(sender, 1 ether); // local simulation only
        string memory phase = vm.envOr("PHASE", string("setup"));
        console2.log("chainid", block.chainid);
        console2.log("sender", sender);
        console2.log("phase", phase);
        _checkState();

        if (keccak256(bytes(phase)) == keccak256(bytes("setup"))) {
            uint256 donationA = _donation(TOKEN_A, STAKED_A, A_CALL);
            uint256 donationB = _donation(TOKEN_B, STAKED_B, B_CALL);
            uint256 donationC = _donation(TOKEN_C, STAKED_C, C_CALL);
            console2.log("donation A raw", donationA);
            console2.log("donation B raw", donationB);
            console2.log("donation C raw", donationC);
            uint256 wrapValue = vm.envOr("WRAP_ETH_WEI", uint256(12_000_000_000_000_000)); // 0.012 ETH buffer
            require(wrapValue >= 4_600_000_000_000_000, "wrap buffer too low (<0.0046 ETH)");
            require(sender.balance >= wrapValue + 0.003 ether, "sender needs >= wrapValue + 0.003 ETH for gas");

            if (pk != 0) {
                vm.startBroadcast(pk);
                _doSetup(wrapValue, donationA, donationB, donationC);
                vm.stopBroadcast();
            } else {
                vm.deal(sender, 1 ether);
                vm.startPrank(sender);
                _doSetup(wrapValue, donationA, donationB, donationC);
                vm.stopPrank();
            }
            console2.log("SETUP sequence complete. Save StremeFarmer address for PHASE=harvest.");
        } else if (keccak256(bytes(phase)) == keccak256(bytes("harvest"))) {
            address farmerAddr = vm.envAddress("FARMER_ADDRESS");
            require(farmerAddr.code.length > 0, "FARMER_ADDRESS has no code");
            uint256 minOut = vm.envOr("MIN_OUT_WETH_WEI", uint256(0));
            uint256 oA; uint256 oB; uint256 oC;
            if (pk != 0) {
                vm.startBroadcast(pk);
                (oA, oB, oC) = _doHarvest(farmerAddr, minOut);
                vm.stopBroadcast();
            } else {
                address farmOwner = StremeFarmer(payable(farmerAddr)).owner();
                vm.startPrank(farmOwner);
                (oA, oB, oC) = _doHarvest(farmerAddr, minOut);
                vm.stopPrank();
            }
            console2.log("harvest A WETH", oA);
            console2.log("harvest B WETH", oB);
            console2.log("harvest C WETH", oC);
        } else {
            revert("PHASE must be setup or harvest");
        }
    }
}
