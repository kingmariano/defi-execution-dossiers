// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import "forge-std/console2.sol";

interface IERC20X {
    function balanceOf(address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
}
interface IManifoldCoreS {
    function owner() external view returns (address);
    function contributedUSD() external view returns (uint256);
    function withdrawnUSD() external view returns (uint256);
    function taxedUSD() external view returns (uint256);
    function perfFeeBps() external view returns (uint16);
    function getDust(uint256 pid, address token) external view returns (uint256);
    function withdrawInKind(uint256 tokenId, address to) external;
    function pullTokens(uint256 pid, address token, uint256 amount, address to) external;
}

/// @notice Guarded reference execution package for EX-111 (Crossbow Finance fee-book double-tax
/// undercharge on in-kind exits paid from dust). LIVE STATE IS NO-GO: all 52 vaults are underwater
/// or closed with zero open profit; the bug only saves 4% of the vault owner's own realised profit
/// on a later outbound transfer and requires a profitable vault exit. Never broadcasts without
/// CONFIRM_BROADCAST=YES_BROADCAST_EX111 (enforced in run.sh/submit.sh).
contract Ex111Crossbow is Script {
    address constant DEFAULT_VAULT = 0xb3a6416e1d673547c8eBBeA4803B39078632cdf1;
    address constant DEFAULT_TOKEN_ID = address(0);
    uint256 constant POS_USDG_CBBTC = 45390070681907544705798634345584236663832922327846428769598871014996647829615;
    address constant CBBTC = 0xCEC185eB182c47d1bA1EFc84e6959e18cd620Be4;

    function run() external {
        require(block.chainid == 4663, "EX111: chain-id must be 4663 (Robinhood Chain)");
        address vaultAddr = vm.envOr("EX111_VAULT", DEFAULT_VAULT);
        IManifoldCoreS v = IManifoldCoreS(vaultAddr);
        uint256 withdrawn = v.withdrawnUSD();
        uint256 contributed = v.contributedUSD();
        uint256 taxed = v.taxedUSD();
        uint256 posValueUsd = vm.envOr("EX111_POSITION_VALUE_USD", uint256(0));
        uint256 lifetime = withdrawn + posValueUsd > contributed ? withdrawn + posValueUsd - contributed : 0;
        uint256 newProfit = lifetime > taxed ? lifetime - taxed : 0;
        uint256 minProfit = vm.envOr("EX111_MIN_PROFIT_USD", uint256(125e18));
        console2.log("block.chainid", block.chainid);
        console2.log("block.number", block.number);
        console2.log("vault", vaultAddr);
        console2.log("owner", v.owner());
        console2.log("contributedUSD", contributed);
        console2.log("withdrawnUSD", withdrawn);
        console2.log("taxedUSD", taxed);
        console2.log("positionValueUsd_env", posValueUsd);
        console2.log("computedNewProfitUsd", newProfit);
        require(newProfit >= minProfit, "EX111 ABORT: live vault underwater / newProfit below $125 (4% r^2 undercharge < $5; victim=own profit, not live)");
        require(v.getDust(0, CBBTC) > 0, "EX111: no dust available for in-kind fee collection");
        if (vm.envOr("EX111_PREFLIGHT_ONLY", false)) {
            console2.log("EX111 preflight-only OK (no transaction signed or sent)");
            return;
        }
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address sender = vm.addr(pk);
        require(v.owner() == sender, "EX111: sender is not vault owner (owner-only surfaces)");
        string memory stage = vm.envOr("EX111_STAGE", string("withdrawInKind"));
        uint256 tokenId = vm.envOr("EX111_TOKEN_ID", POS_USDG_CBBTC);
        vm.startBroadcast(pk);
        if (keccak256(bytes(stage)) == keccak256(bytes("withdrawInKind"))) {
            v.withdrawInKind(tokenId, sender);
            console2.log("withdrawInKind done; charged fee from dust; taxedUSD now", v.taxedUSD());
        } else if (keccak256(bytes(stage)) == keccak256(bytes("pullDust"))) {
            address token = vm.envOr("EX111_TOKEN", CBBTC);
            uint256 amount = vm.envOr("EX111_AMOUNT", v.getDust(0, token));
            v.pullTokens(0, token, amount, sender);
            console2.log("pullTokens done", amount);
        } else {
            revert("EX111_STAGE must be withdrawInKind or pullDust");
        }
        vm.stopBroadcast();
    }
}
