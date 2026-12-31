// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {FactorLoop} from "../src/FactorLoop.sol";

interface IVaultPreflight {
    function totalSupply() external view returns (uint256);
    function underlyingAssetsBalance() external view returns (uint256[] memory);
    function vaultStarted() external view returns (bool);
    function paused() external view returns (bool);
    function whitelistEnabled() external view returns (bool);
}
interface IERC20Preflight {
    function balanceOf(address) external view returns (uint256);
}

/// @notice EX-169 guarded launcher for Factor V1 VaultGenesis (Arbitrum One, chain id 42161).
/// @dev Dry-run is default: deploys FactorLoop in simulation and runs attack(), printing profit.
///      Live broadcast requires CONFIRM_BROADCAST=YES in env and forge script --broadcast.
///      Reads PRIVATE_KEY only from env in broadcast mode; no keys or secrets are stored here.
contract Execute is Script {
    address constant VAULT = 0xe5cD0D83AFDdF3e3696861dF9DeBBb417C7378b4;
    address constant IMPL_EXPECTED = 0x707457F90a8582e0a9C15C4557CBB399aD3A993B;
    address constant OPENOCEAN_PROXY = 0x6352a56caadC4F1E25CD6c75970Fa768A3304e64;
    bytes32 constant VAULT_PROXY_CODEHASH = 0x6bec2bf64f7e824109f6ed55f77dd7665801d6195e461666ad6a5342a9f6daf5;
    bytes32 constant OPENOCEAN_PROXY_CODEHASH = 0xa297a4542b496fa39192ac67b678743a1a2fd816c1a4d89c014cefe1a119fb05;
    bytes32 constant IMPL_SLOT = 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;

    address constant BALANCER = 0xBA12222222228d8Ba445958a75a0704d566BF2C8;
    address constant GNS_POOL = 0xC91B7b39BBB2c733f0e7459348FD0c80259c8471;
    address constant VELA_POOL = 0x0cE541eAC2aDf14C8EEeB36D588A5DB21Df9e6C6;
    address constant GMX = 0xfc5A1A6EB076a2C7aD06eD22C90d7E710E35ad0a;
    address constant DPX = 0x6C2C06790b3E3E3c38e12Ee22F8183b37a13EE55;
    address constant VELA = 0x088cd8f5eF3652623c22D48b1605DCfE860Cd704;
    address constant GNS = 0x18c11FD286C5EC11c3b683Caa813B77f5163A122;
    address constant WETH = 0x82aF49447D8a07e3bd95BD0d56f35241523fBab1;
    address constant USDCe = 0xFF970A61A04b1cA14834A43f5dE4533eBDDB5CC8;

    uint256 constant EXPECTED_SUPPLY = 2184905050771079651372;
    uint256 constant B0 = 1036699294848924444;
    uint256 constant B1 = 41947753274872697043;
    uint256 constant B2 = 37336525957532661520;
    uint256 constant B3 = 1107837571750582263;

    receive() external payable {}

    function _preflight() internal view {
        require(block.chainid == 42161, "ABORT: wrong chain id (expected 42161)");
        require(VAULT.codehash == VAULT_PROXY_CODEHASH, "ABORT: vault proxy codehash changed");
        require(OPENOCEAN_PROXY.codehash == OPENOCEAN_PROXY_CODEHASH, "ABORT: OpenOcean proxy codehash changed");
        require(address(uint160(uint256(vm.load(VAULT, IMPL_SLOT)))) == IMPL_EXPECTED, "ABORT: vault implementation changed");
        require(IVaultPreflight(VAULT).vaultStarted(), "ABORT: vault not started");
        require(!IVaultPreflight(VAULT).paused(), "ABORT: vault paused");
        require(!IVaultPreflight(VAULT).whitelistEnabled(), "ABORT: whitelist enabled");
        require(IVaultPreflight(VAULT).totalSupply() == EXPECTED_SUPPLY, "ABORT: vault totalSupply changed");
        uint256[] memory b = IVaultPreflight(VAULT).underlyingAssetsBalance();
        require(b.length == 4, "ABORT: asset count changed");
        require(b[0] == B0 && b[1] == B1 && b[2] == B2 && b[3] == B3, "ABORT: vault balances changed");
        require(IERC20Preflight(GMX).balanceOf(BALANCER) >= 36_087_600_000_000_000_000, "ABORT: Balancer GMX liquidity");
        require(IERC20Preflight(DPX).balanceOf(BALANCER) >= 260_000_000_000_000_000_000_000, "ABORT: Balancer DPX liquidity");
        require(IERC20Preflight(USDCe).balanceOf(BALANCER) >= 10_001_000_000, "ABORT: Balancer USDCe liquidity");
        require(IERC20Preflight(WETH).balanceOf(BALANCER) >= 5_000_000_000_000_000, "ABORT: Balancer WETH liquidity");
        require(IERC20Preflight(GNS).balanceOf(GNS_POOL) >= 240_928_000_000_000_000_000, "ABORT: UniV3 GNS pool liquidity");
        require(IERC20Preflight(VELA).balanceOf(VELA_POOL) >= 20_704_000_000_000_000_000_000, "ABORT: UniV3 VELA pool liquidity");
    }

    function run() external {
        _preflight();
        string memory confirm = vm.envOr("CONFIRM_BROADCAST", string("NO"));
        if (keccak256(bytes(confirm)) == keccak256(bytes("YES"))) {
            require(vm.envBytes("PRIVATE_KEY").length > 0, "ABORT: PRIVATE_KEY env required for broadcast");
            uint256 pk = vm.envUint("PRIVATE_KEY");
            vm.startBroadcast(pk);
            FactorLoop loop = new FactorLoop();
            loop.attack();
            vm.stopBroadcast();
            console2.log("BROADCAST_SUBMITTED_FACTORLOOP", address(loop));
        } else {
            uint256 before = address(this).balance;
            FactorLoop loop = new FactorLoop();
            loop.attack();
            console2.log("DRYRUN_FACTORLOOP", address(loop));
            console2.log("DRYRUN_ETH_PROFIT_WEI", address(this).balance - before);
        }
    }
}
