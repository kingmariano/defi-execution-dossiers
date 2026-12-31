// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "forge-std/console2.sol";

interface IERC20Y {
    function balanceOf(address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
}
interface IRouterY {
    function swapExactAVAXForTokens(uint amountOutMin, address[] calldata path, address to, uint deadline) external payable returns (uint[] memory amounts);
    function getAmountsOut(uint amountIn, address[] calldata path) external view returns (uint[] memory amounts);
}
interface IsFUSDY {
    function mint(address, uint256) external;
    function burnToRedeem(uint256, address) external;
    function claim(address) external;
    function claimDelay() external view returns (uint256);
    function redemptionFee() external view returns (uint256);
    function owner() external view returns (address);
    function claimTimestamps(address) external view returns (uint256);
    function claims(address, address) external view returns (uint256);
}

/// @title EX-422 guarded execution package (Fortress sFUSD residual, Avalanche C-Chain 43114)
/// @notice DEFAULT IS DRY-RUN / PREFLIGHT ONLY. Broadcast requires CONFIRM_BROADCAST=YES_BROADCAST_EX422
///         AND PRIVATE_KEY from env AND run.sh --broadcast. NO-GO finding: max gross $0.10117; 30-day lock.
contract Ex422ResidualRedeem is Script {
    address constant ROUTER = 0x60aE616a2155Ee3d9A68541Ba4544862310933d4;
    address constant WAVAX  = 0xB31f66AA3C1e785363F0875A1B74E27b85FD66c7;
    address constant MIM    = 0x130966628846BFd36ff31a822705796e8cb8C18D;
    address constant FUSD   = 0xc6636e205460bE6073b65094422910161d767ef2;
    address constant sFUSD  = 0x85a0A3A7A475A76c7116B30e85Af01E58a20f41D;
    address constant USDCe  = 0xA7D7079b0FEaD91F3e65f86E8915Cb59c1a4C664;
    address constant OWNER_EXPECTED = 0x57E04786E231Af3343562C062E0d058F25daCE9E;

    bytes32 constant SFUSD_HASH = 0xf8d25c25025b1bef96087102b7f326cec73fe66c61202638034d92052ed097b6;
    uint256 constant PIN_BLOCK = 104491104;
    uint256 constant MIN_BURN = 101_295_295_295_295_296; // burns -> claim 101,194 raw USDC.e
    uint256 constant MAX_CLAIM = 101_194;
    uint256 constant CLAIM_DELAY = 2_592_000; // 30 days

    function _path() internal pure returns (address[] memory p) {
        p = new address[](3); p[0]=WAVAX; p[1]=MIM; p[2]=FUSD;
    }

    function _preflight(address sender, string memory stage) internal view {
        require(block.chainid == 43114, "EX422: chainId must be 43114 (Avalanche C-Chain)");
        require(keccak256(sFUSD.code) == SFUSD_HASH, "EX422: sFUSD codehash changed");
        require(IsFUSDY(sFUSD).claimDelay() == CLAIM_DELAY, "EX422: claimDelay changed");
        require(IsFUSDY(sFUSD).redemptionFee() == 10, "EX422: redemptionFee changed");
        require(IsFUSDY(sFUSD).owner() == OWNER_EXPECTED, "EX422: owner changed");
        require(MIN_BURN * 9990 * 1e6 / 1e22 == MAX_CLAIM, "EX422: claim math mismatch");
        if (keccak256(bytes(stage)) == keccak256(bytes("burn"))) {
            require(IERC20Y(USDCe).balanceOf(sFUSD) == MAX_CLAIM, "EX422: sFUSD USDC.e balance != 101194");
            uint256 avaxIn = vm.envOr("EX422_AVAX_IN", uint256(1_040_093_555_581));
            uint256[] memory q = IRouterY(ROUTER).getAmountsOut(avaxIn, _path());
            require(q[2] >= MIN_BURN, "EX422: quote < min burn FUSD; raise EX422_AVAX_IN");
            require(IsFUSDY(sFUSD).claimTimestamps(sender) == 0, "EX422: sender already has claim timestamp; use claim stage");
        } else if (keccak256(bytes(stage)) == keccak256(bytes("claim"))) {
            uint256 ts = IsFUSDY(sFUSD).claimTimestamps(sender);
            require(ts > 0, "EX422: no burn record for sender");
            require(block.timestamp >= ts + CLAIM_DELAY, "EX422: claimDelay not reached");
            require(IERC20Y(USDCe).balanceOf(sFUSD) >= MAX_CLAIM, "EX422: residual USDC.e already claimed/owner withdrew");
            require(IsFUSDY(sFUSD).claims(sender, USDCe) > 0, "EX422: no claim recorded");
        } else {
            revert("EX422: stage must be burn or claim");
        }
    }

    function run() external {
        string memory stage = vm.envOr("EX422_STAGE", string("burn"));
        uint256 pk = vm.envOr("PRIVATE_KEY", uint256(0));
        address sender = pk != 0 ? vm.addr(pk) : vm.envOr("SENDER", address(0xBEEF));
        _preflight(sender, stage);
        bool preflightOnly = vm.envOr("EX422_PREFLIGHT_ONLY", false);
        console2.log("EX422 chainId", block.chainid);
        console2.log("EX422 block", block.number, "pin", PIN_BLOCK);
        console2.log("EX422 stage", stage);
        console2.log("EX422 sender", sender);
        console2.log("EX422 sFUSD USDCe balance", IERC20Y(USDCe).balanceOf(sFUSD));
        uint256 ts = IsFUSDY(sFUSD).claimTimestamps(sender);
        console2.log("EX422 claimTimestamp", ts);
        if (ts > 0) console2.log("EX422 earliestClaim", ts + CLAIM_DELAY);
        if (preflightOnly) {
            console2.log("EX422 preflight-only OK (no tx signed or sent)");
            return;
        }
        require(pk != 0, "EX422: PRIVATE_KEY required for simulation/broadcast");
        require(vm.addr(pk) == sender, "EX422: sender mismatch");
        uint256 avaxIn = vm.envOr("EX422_AVAX_IN", uint256(1_040_093_555_581));
        if (keccak256(bytes(stage)) == keccak256(bytes("burn"))) {
            uint256 balBefore = IERC20Y(USDCe).balanceOf(sender);
            vm.startBroadcast(pk);
            uint256[] memory amounts = IRouterY(ROUTER).swapExactAVAXForTokens{value: avaxIn}(MIN_BURN, _path(), sender, block.timestamp + 300);
            require(amounts[2] >= MIN_BURN, "EX422: swap out < min burn");
            IERC20Y(FUSD).approve(sFUSD, type(uint256).max);
            IsFUSDY(sFUSD).mint(sender, MIN_BURN);
            IsFUSDY(sFUSD).burnToRedeem(MIN_BURN, USDCe);
            vm.stopBroadcast();
            console2.log("EX422 burn recorded; FUSD out", amounts[2]);
            console2.log("EX422 claim recorded raw USDCe", IsFUSDY(sFUSD).claims(sender, USDCe));
            console2.log("EX422 earliestClaim timestamp", IsFUSDY(sFUSD).claimTimestamps(sender) + CLAIM_DELAY);
            require(IsFUSDY(sFUSD).claims(sender, USDCe) == MAX_CLAIM, "EX422: claim recorded != 101194");
            require(IERC20Y(USDCe).balanceOf(sender) == balBefore, "EX422: no USDCe should arrive before delay");
        } else {
            uint256 balBefore = IERC20Y(USDCe).balanceOf(sender);
            vm.startBroadcast(pk);
            IsFUSDY(sFUSD).claim(USDCe);
            vm.stopBroadcast();
            uint256 balAfter = IERC20Y(USDCe).balanceOf(sender);
            console2.log("EX422 claimed USDCe raw", balAfter - balBefore);
            require(balAfter - balBefore == MAX_CLAIM, "EX422: claimed != 101194");
        }
    }
}
