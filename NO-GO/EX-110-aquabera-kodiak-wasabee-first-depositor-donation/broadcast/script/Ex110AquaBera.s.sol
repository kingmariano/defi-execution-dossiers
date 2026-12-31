// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "forge-std/console2.sol";

interface IERC20S {
    function balanceOf(address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
    function transfer(address, uint256) external returns (bool);
}
interface IVaultS is IERC20S {
    function totalSupply() external view returns (uint256);
    function deposit(uint256 deposit0, uint256 deposit1, address to) external returns (uint256 shares);
    function withdraw(uint256 shares, address to) external returns (uint256 amount0, uint256 amount1);
    function token0() external view returns (address);
    function token1() external view returns (address);
    function allowToken0() external view returns (bool);
    function allowToken1() external view returns (bool);
    function getTotalAmounts() external view returns (uint256, uint256);
}
interface IFactoryS {
    function createICHIVault(address, bool, address, bool, uint24) external returns (address);
    function allVaults(uint256) external view returns (address);
}

/// @notice Guarded reference execution package for EX-110 (AquaBera Kodiak/Wasabee
/// first-depositor donation). LIVE STATE IS NO-GO: all 24 Kodiak and 8 Wasabee vaults have
/// nonzero totalSupply; no victim orderflow exists. This script aborts unless target vault is
/// empty (totalSupply==0) and a separate victim deposit is expected. Never broadcasts without
/// CONFIRM_BROADCAST=YES_BROADCAST_EX110 (enforced in run.sh/submit.sh).
contract Ex110AquaBera is Script {
    address constant WBERA = 0x6969696969696969696969696969696969696969;

    function run() external {
        uint256 chainId = block.chainid;
        require(chainId == 80094, "EX110: chain-id must be 80094 (Berachain)");
        address vaultAddr = vm.envOr("EX110_VAULT", address(0));
        string memory stage = vm.envOr("EX110_STAGE", string("seed"));
        require(vaultAddr != address(0), "EX110 ABORT: EX110_VAULT not set (no empty Kodiak/Wasabee vault exists live)");
        IVaultS v = IVaultS(vaultAddr);
        bool preflightOnly = vm.envOr("EX110_PREFLIGHT_ONLY", false);
        _preflight(v, vaultAddr, stage);
        if (preflightOnly) {
            _logState(v, vaultAddr);
            console2.log("EX110 preflight-only OK (no transaction signed or sent)");
            return;
        }
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address sender = vm.addr(pk);
        bool side1 = vm.envOr("EX110_SIDE1", true);
        vm.startBroadcast(pk);
        if (keccak256(bytes(stage)) == keccak256(bytes("seed"))) {
            _seed(v, sender, side1);
        } else {
            _sweep(v, vaultAddr, sender, side1);
        }
        vm.stopBroadcast();
    }

    function _preflight(IVaultS v, address vaultAddr, string memory stage) internal view {
        require(vaultAddr.code.length > 0, "EX110: vault has no code");
        require(v.token0() != address(0) && v.token1() != address(0), "EX110: bad tokens");
        if (keccak256(bytes(stage)) == keccak256(bytes("seed"))) {
            require(v.totalSupply() == 0, "EX110 ABORT: target vault totalSupply != 0; first-depositor donation requires an empty vault");
            bool side1 = vm.envOr("EX110_SIDE1", true);
            require(side1 ? v.allowToken1() : v.allowToken0(), "EX110: selected token side not allowed");
            require(vm.envOr("EX110_DEPOSIT", uint256(1)) > 0, "EX110: deposit must be >0");
            require(vm.envOr("EX110_DONATION", uint256(0)) > 0, "EX110: donation must be >0");
        } else {
            require(vm.envOr("EX110_DONATION", uint256(0)) > 0, "EX110: use stage seed|sweep");
        }
    }

    function _logState(IVaultS v, address vaultAddr) internal view {
        (uint256 p0, uint256 p1) = v.getTotalAmounts();
        console2.log("block.chainid", block.chainid);
        console2.log("block.number", block.number);
        console2.log("vault", vaultAddr);
        console2.log("totalSupply", v.totalSupply());
        console2.log("token0", v.token0());
        console2.log("token1", v.token1());
        console2.log("allowToken0", v.allowToken0());
        console2.log("allowToken1", v.allowToken1());
        console2.log("amount0", p0);
        console2.log("amount1", p1);
    }

    function _seed(IVaultS v, address sender, bool side1) internal {
        address token = side1 ? v.token1() : v.token0();
        uint256 dep = vm.envUint("EX110_DEPOSIT");
        uint256 donation = vm.envUint("EX110_DONATION");
        require(IERC20S(token).balanceOf(sender) >= dep + donation, "EX110: sender lacks deposit+donation");
        IERC20S(token).approve(address(v), type(uint256).max);
        uint256 shares = side1 ? v.deposit(0, dep, sender) : v.deposit(dep, 0, sender);
        require(shares > 0, "EX110: zero first shares");
        IERC20S(token).transfer(address(v), donation);
        console2.log("seeded shares", shares);
        console2.log("donation", donation);
    }

    function _sweep(IVaultS v, address vaultAddr, address sender, bool side1) internal {
        uint256 shares = v.balanceOf(sender);
        require(shares > 0, "EX110: sender has no shares");
        (uint256 o0, uint256 o1) = v.withdraw(shares, sender);
        console2.log("withdraw0", o0);
        console2.log("withdraw1", o1);
        require(side1 || o0 > 0, "EX110: expected token0 proceeds");
    }
}
