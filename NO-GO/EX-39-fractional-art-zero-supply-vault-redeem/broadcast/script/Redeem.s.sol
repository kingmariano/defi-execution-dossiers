// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {FractionalRedeemer} from "../src/FractionalRedeemer.sol";

interface Vm39 {
    function startBroadcast(uint256 privateKey) external;
    function startBroadcast(address account) external;
    function stopBroadcast() external;
    function envUint(string calldata name) external view returns (uint256);
    function envOr(string calldata name, bool defaultValue) external view returns (bool);
    function addr(uint256 privateKey) external view returns (address);
    function deal(address who, uint256 newBalance) external;
}

interface IVaultCheck {
    function auctionState() external view returns (uint8);
    function token() external view returns (address);
    function id() external view returns (uint256);
    function fractions() external view returns (address);
    function fractionsID() external view returns (uint256);
    function winning() external view returns (address);
}
interface IFERCCheck { function totalSupply(uint256) external view returns (uint256); }
interface IBasketCheck { function ownerOf(uint256) external view returns (address); }
interface IERC1155Check { function balanceOf(address,uint256) external view returns (uint256); }

/// @notice Dry-run default. Set DRY_RUN=false + PRIVATE_KEY env and pass --broadcast to send.
contract RedeemScript {
    Vm39 private constant vm = Vm39(address(uint160(uint256(keccak256("hevm cheat code")))));

    address constant VAULT = 0xC20DeE172C6f08EA552558f7D6DEbc1732b858Be;
    address constant FERC = 0xb2469a7dd9E154c97b99b33E88196f7024F2979e;
    address constant BASKET = 0x3A6BDFded31a3988cD89Dd46C48333Aae2B188b0;
    address constant OS = 0x495f947276749Ce646f68AC8c248420045cb7b5e;

    function run() external {
        require(block.chainid == 1, "EX39: wrong chain id (expected 1)");
        require(VAULT.code.length > 0 && FERC.code.length > 0 && BASKET.code.length > 0 && OS.code.length > 0, "EX39: missing code");

        // Live preflight (works both on the fork pin and on the real chain right before broadcast).
        require(IVaultCheck(VAULT).auctionState() == 0, "EX39: state changed");
        require(IVaultCheck(VAULT).fractions() == FERC, "EX39: fractions changed");
        require(IVaultCheck(VAULT).fractionsID() == 28, "EX39: fractionsID changed");
        require(IVaultCheck(VAULT).token() == BASKET, "EX39: token changed");
        require(IVaultCheck(VAULT).id() == 0, "EX39: underlying id changed");
        require(IVaultCheck(VAULT).winning() == address(0), "EX39: already won/redeemed");
        require(IFERCCheck(FERC).totalSupply(28) == 0, "EX39: supply no longer 0");

        bool dryRun = vm.envOr("DRY_RUN", true);
        address sender;
        if (dryRun) {
            // Simulation-only sender; no key needed, no transaction can be sent in this branch.
            sender = address(uint160(0xE3939));
            vm.deal(sender, 1 ether);
            vm.startBroadcast(sender);
        } else {
            uint256 pk = vm.envUint("PRIVATE_KEY");
            sender = vm.addr(pk);
            vm.startBroadcast(pk);
        }

        FractionalRedeemer redeemer = new FractionalRedeemer();

        vm.stopBroadcast();

        require(address(redeemer) != address(0), "EX39: deploy failed");
        require(IBasketCheck(BASKET).ownerOf(0) == sender, "EX39: sender does not own basket");
        emit Redeemed(address(redeemer), sender, dryRun);
    }

    event Redeemed(address redeemer, address sender, bool dryRun);
}
