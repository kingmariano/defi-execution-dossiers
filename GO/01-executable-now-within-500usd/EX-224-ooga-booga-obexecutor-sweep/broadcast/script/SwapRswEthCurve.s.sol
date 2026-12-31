// SPDX-License-Identifier: MIT
pragma solidity 0.8.27;

interface Vm {
    function envOr(string calldata name, uint256 defaultValue) external returns (uint256);
    function envOr(string calldata name, string calldata defaultValue) external returns (string memory);
    function envOr(string calldata name, address defaultValue) external returns (address);
    function addr(uint256 privateKey) external returns (address);
    function startBroadcast(uint256 privateKey) external;
    function stopBroadcast() external;
}

interface IERC20 {
    function balanceOf(address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
}

interface IWETH is IERC20 {
    function withdraw(uint256) external;
}

interface ICurve {
    function get_dy(int128 i, int128 j, uint256 dx) external view returns (uint256);
    function exchange(int128 i, int128 j, uint256 dx, uint256 min_dy, address receiver) external returns (uint256);
}

/// @notice Ethereum-side exit for EX-224: swap received rswETH to WETH on Curve and unwrap.
/// Dry-run by default. Broadcast requires CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX224_BROADCAST
/// and PRIVATE_KEY in env. Run on Ethereum mainnet (chain id 1) AFTER the Berachain OFT packet
/// has been delivered and the recipient holds rswETH.
contract SwapRswEthCurve {
    Vm private constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address private constant LOG = 0x000000000000000000636F6e736F6c652e6c6f67;

    address private constant RSWETH = 0xFAe103DC9cf190eD75350761e95403b7b8aFa6c0;
    address private constant WETH = 0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2;
    address private constant CURVE = 0xeE04382c4cA6c450213923fE0f0daB19b0ff3939;
    bytes32 private constant CONFIRM_HASH = keccak256("YES_I_UNDERSTAND_EX224_BROADCAST");

    function _log(string memory s) internal view {
        (bool ok,) = LOG.staticcall(abi.encodeWithSignature("log(string)", s));
        ok;
    }

    function _logUint(string memory k, uint256 v) internal view {
        (bool ok,) = LOG.staticcall(abi.encodeWithSignature("log(string,uint256)", k, v));
        ok;
    }

    function run() external {
        require(block.chainid == 1, "ABORT: wrong chain id (want Ethereum 1)");
        require(CURVE.code.length > 0, "ABORT: Curve pool has no code");

        string memory confirm = vm.envOr("CONFIRM_BROADCAST", string(""));
        uint256 pk = vm.envOr("PRIVATE_KEY", uint256(0));
        bool armed = keccak256(bytes(confirm)) == CONFIRM_HASH && pk != 0;
        address user = pk != 0 ? vm.addr(pk) : vm.envOr("RECIPIENT", address(0));
        require(user != address(0), "ABORT: set PRIVATE_KEY or RECIPIENT");

        uint256 bal = IERC20(RSWETH).balanceOf(user);
        uint256 quoted = bal > 0 ? ICurve(CURVE).get_dy(1, 0, bal) : 0;
        _log("EX-224 Ethereum exit preflight OK: Curve rswETH/ETH pool");
        _logUint("rswETH balance of user", bal);
        _logUint("quoted WETH out", quoted);

        if (!armed) {
            _log("DRY_RUN: no transaction sent. Run after bridge delivery with CONFIRM_BROADCAST/PRIVATE_KEY.");
            return;
        }
        require(bal > 0, "ABORT: no rswETH at sender; wait for LayerZero delivery");
        require(quoted > 0, "ABORT: zero Curve quote");

        uint256 minOut = (quoted * 999) / 1000;
        vm.startBroadcast(pk);
        IERC20(RSWETH).approve(CURVE, bal);
        ICurve(CURVE).exchange(1, 0, bal, minOut, user);
        // Unwrap the conservative minOut amount; any residual WETH dust remains in the wallet.
        IWETH(WETH).withdraw(minOut);
        vm.stopBroadcast();
        _log("BROADCASTED: rswETH->WETH Curve exchange + WETH unwrap.");
    }
}
