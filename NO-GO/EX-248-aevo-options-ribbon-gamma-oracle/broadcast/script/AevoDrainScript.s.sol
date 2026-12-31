// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import {AevoUsdcDrain} from "../src/AevoUsdcDrain.sol";

interface VmE {
    function envOr(string calldata, string calldata) external returns (string memory);
    function envUint(string calldata) external returns (uint256);
    function envAddress(string calldata) external returns (address);
    function startBroadcast(uint256) external;
    function stopBroadcast() external;
}
interface IERC20S { function approve(address,uint256) external returns (bool); }
interface IMarginPoolS { function getStoredBalance(address) external view returns (uint256); }
interface IControllerS { function systemFullyPaused() external view returns (bool); function systemPartiallyPaused() external view returns (bool); }
interface IOracleS { function getPricer(address) external view returns (address); }

/// @notice EX-248 guarded script. DRY-RUN default (EX248_MODE=PREFLIGHT, no key read, no tx).
///         Modes: PREFLIGHT | SETUP | SET_EXPIRY | REDEEM. Broadcast requires CONFIRM_BROADCAST
///         = YES_I_UNDERSTAND_EX248_NO_GO and PRIVATE_KEY from env. SETUP will always revert at
///         current live state because the helper requires stored USDC >= 5,000,000 units ($5).
contract AevoDrainScript {
    VmE constant vm = VmE(address(uint160(uint256(keccak256("hevm cheat code")))));
    event log_named_uint(string key, uint256 val);
    event log_named_string(string key, string val);
    event log_named_address(string key, address val);

    address constant USDC = 0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48;
    address constant MARGIN_POOL = 0x3c212A044760DE5a529B3Ba59363ddeCcc2210bE;
    address constant CONTROLLER = 0x4bec71A4Ac41eE9761440F6921DD17bA1C1213B1;
    address constant ORACLE = 0xb5711dAeC960c9487d95bA327c570a7cCE4982c0;
    address constant WBTC = 0x2260FAC5E5542a773Aa44fBCfeDf7C193bc2C599;

    function run() external {
        require(block.chainid == 1, "chain != 1");
        uint256 stored = IMarginPoolS(MARGIN_POOL).getStoredBalance(USDC);
        bool paused = IControllerS(CONTROLLER).systemFullyPaused() || IControllerS(CONTROLLER).systemPartiallyPaused();
        emit log_named_uint("chainid", block.chainid);
        emit log_named_uint("storedUSDC_units", stored);
        emit log_named_uint("paused", paused ? 1 : 0);
        emit log_named_address("WBTC_pricer", IOracleS(ORACLE).getPricer(WBTC));

        string memory mode = vm.envOr("EX248_MODE", string("PREFLIGHT"));
        if (keccak256(bytes(mode)) == keccak256(bytes("PREFLIGHT"))) {
            emit log_named_uint("max_gross_usd_e6", stored);
            emit log_named_string("note", "EX-248 NO-GO: stored USDC 0.847765 < $5; SETUP guard reverts at current state");
            return;
        }
        string memory confirm = vm.envOr("CONFIRM_BROADCAST", string(""));
        require(keccak256(bytes(confirm)) == keccak256(bytes("YES_I_UNDERSTAND_EX248_NO_GO")), "confirm");
        uint256 pk = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(pk);
        if (keccak256(bytes(mode)) == keccak256(bytes("SETUP"))) {
            require(stored >= 5_000_000, "EX-248 NO-GO: stored USDC < $5");
            AevoUsdcDrain h = new AevoUsdcDrain();
            IERC20S(USDC).approve(address(h), 1);
            h.setup();
            emit log_named_address("helper", address(h));
        } else if (keccak256(bytes(mode)) == keccak256(bytes("SET_EXPIRY"))) {
            AevoUsdcDrain h = AevoUsdcDrain(vm.envAddress("EX248_HELPER"));
            h.setExpiryPrice();
        } else if (keccak256(bytes(mode)) == keccak256(bytes("REDEEM"))) {
            AevoUsdcDrain h = AevoUsdcDrain(vm.envAddress("EX248_HELPER"));
            h.redeem();
        } else {
            revert("unknown EX248_MODE");
        }
        vm.stopBroadcast();
    }
}
