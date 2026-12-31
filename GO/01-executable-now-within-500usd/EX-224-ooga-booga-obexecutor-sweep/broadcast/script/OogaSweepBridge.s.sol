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
}

struct SendParam {
    uint32 dstEid;
    bytes32 to;
    uint256 amountLD;
    uint256 minAmountLD;
    bytes extraOptions;
    bytes composeMsg;
    bytes oftCmd;
}

struct MessagingFee {
    uint256 nativeFee;
    uint256 lzTokenFee;
}

interface IOFT {
    function peers(uint32 eid) external view returns (bytes32);
    function sharedDecimals() external view returns (uint8);
    function quoteSend(SendParam calldata p, bool payInLzToken) external view returns (MessagingFee memory);
    function send(SendParam calldata p, MessagingFee calldata fee, address refundAddress)
        external
        payable
        returns (bytes32, uint64, MessagingFee memory);
}

/// @notice EX-224 Ooga Booga OBExecutor sweep + rswETH LayerZero OFT bridge.
/// Dry-run is the default: when CONFIRM_BROADCAST is not set (or PRIVATE_KEY is absent) the
/// script only performs live preflight reads and returns without calling startBroadcast.
/// Broadcasting requires CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX224_BROADCAST and PRIVATE_KEY in env.
/// Never commit or echo the private key. No signature is broadcast by this script unless
/// run with --broadcast and both env gates set.
contract OogaSweepBridge {
    Vm private constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address private constant LOG = 0x000000000000000000636F6e736F6c652e6c6f67;

    uint256 private constant CHAINID = 80094;
    address private constant RSWETH = 0x850CDF416668210ED0c36bfFF5d21921C7adA3b8;
    address private constant PUMPBTC = 0x1fCca65fb6Ae3b2758b9b2B394CB227eAE404e1E;
    address private constant MIM = 0x5B82028cfc477C4E7ddA7FF33d59A23FA7Be002a;
    address private constant EUL = 0xEb9b5f4EB023aE754fF59A04c9C038D58606DAC6;
    address private constant LBTC = 0xecAc9C5F704e954931349Da37F60E39f515c11c1;
    address private constant PENDLE = 0xFf9c599D51C407A45D631c6e89cB047Efb88AeF6;
    address private constant AIBERA = 0xCc6A16bcFda7D0ebE168F69Ef7b946e96A90E67F;

    address private constant RSWETH_EXEC = 0x062a2B0eeA575f659a1aaf18c1DF5D93E0528245;
    address private constant PUMPBTC_EXEC_A = 0x12622Dae56eC7A25F6cfeB96DB88651c5BF7861d;
    address private constant PUMPBTC_EXEC_B = 0x8430e3574EEb85b39B053B4022CfA27f951f48c7;
    address private constant CURRENT_EXEC = 0x27F66bA3fDa600239F48526Bb26A1F8D5700ccf7;
    address private constant LBTC_EXEC = 0x415744995e9D35A00189C216c37546E9139F5C2c;

    address private constant ETH_PEER = 0x1486D39646cdee84619bd05997319545A8575079; // EID 30101
    bytes private constant LZ_OPTIONS_200K = hex"00030100110100000000000000000000000000030d40";
    bytes32 private constant CONFIRM_HASH = keccak256("YES_I_UNDERSTAND_EX224_BROADCAST");

    function _log(string memory s) internal view {
        (bool ok,) = LOG.staticcall(abi.encodeWithSignature("log(string)", s));
        ok;
    }

    function _logUint(string memory k, uint256 v) internal view {
        (bool ok,) = LOG.staticcall(abi.encodeWithSignature("log(string,uint256)", k, v));
        ok;
    }

    function _logAddr(string memory k, address v) internal view {
        (bool ok,) = LOG.staticcall(abi.encodeWithSignature("log(string,address)", k, v));
        ok;
    }

    /// @dev The decoder treats a 20-byte path as output token with zero swap commands and sweeps
    ///      the executor's full token balance to msg.sender.
    function _sweep(address executor, address token) internal {
        (bool ok,) = executor.call(abi.encodeWithSelector(bytes4(0x3e9a2161), abi.encodePacked(token)));
        require(ok, "ABORT: executePath sweep failed");
    }

    function run() external {
        require(block.chainid == CHAINID, "ABORT: wrong chain id (want Berachain 80094)");
        require(RSWETH_EXEC.code.length == 15621, "ABORT: rswETH executor code size changed");
        require(PUMPBTC_EXEC_A.code.length == 24260, "ABORT: pumpBTC executor A code size changed");
        require(PUMPBTC_EXEC_B.code.length == 22232, "ABORT: pumpBTC executor B code size changed");
        require(CURRENT_EXEC.code.length == 23292, "ABORT: current executor code size changed");
        require(LBTC_EXEC.code.length == 23938, "ABORT: LBTC executor code size changed");
        require(RSWETH.code.length == 12275, "ABORT: rswETH token code size changed");

        require(
            IOFT(RSWETH).peers(30101) == bytes32(uint256(uint160(ETH_PEER))),
            "ABORT: rswETH LayerZero Ethereum peer changed"
        );
        require(IOFT(RSWETH).sharedDecimals() == 6, "ABORT: sharedDecimals changed");

        uint256 rswethSweep = IERC20(RSWETH).balanceOf(RSWETH_EXEC);
        uint256 pumpA = IERC20(PUMPBTC).balanceOf(PUMPBTC_EXEC_A);
        uint256 pumpB = IERC20(PUMPBTC).balanceOf(PUMPBTC_EXEC_B);
        uint256 mim = IERC20(MIM).balanceOf(CURRENT_EXEC);
        uint256 eul = IERC20(EUL).balanceOf(CURRENT_EXEC);
        uint256 lbtc = IERC20(LBTC).balanceOf(LBTC_EXEC);
        require(rswethSweep >= 25967000000000000, "ABORT: rswETH balance already swept/changed");
        require(pumpA > 0 && pumpB > 0 && mim > 0 && eul > 0 && lbtc > 0, "ABORT: one or more residual balances are zero");

        string memory confirm = vm.envOr("CONFIRM_BROADCAST", string(""));
        uint256 pk = vm.envOr("PRIVATE_KEY", uint256(0));
        bool armed = keccak256(bytes(confirm)) == CONFIRM_HASH && pk != 0;
        address recipient = armed ? vm.envOr("RECIPIENT", vm.addr(pk)) : address(0x1111111111111111111111111111111111111111);

        // OFT removes 18->6 shared-decimal dust; quoteSend uses the pre-sweep amount.
        uint256 sendable = (rswethSweep / 1e12) * 1e12;
        SendParam memory sp = SendParam({
            dstEid: 30101,
            to: bytes32(uint256(uint160(recipient))),
            amountLD: rswethSweep,
            minAmountLD: (sendable * 99) / 100,
            extraOptions: LZ_OPTIONS_200K,
            composeMsg: "",
            oftCmd: ""
        });
        MessagingFee memory fee = IOFT(RSWETH).quoteSend(sp, false);
        require(fee.nativeFee > 0 && fee.lzTokenFee == 0, "ABORT: unexpected LayerZero fee quote");

        _log("EX-224 preflight OK: chain 80094, executor code sizes unchanged, OFT peer verified");
        _logUint("rswETH raw sweep", rswethSweep);
        _logUint("rswETH sendable after dust", sendable);
        _logUint("LayerZero native fee wei BERA", fee.nativeFee);
        _logUint("pumpBTC A/B raw", pumpA + pumpB);
        _logUint("MIM raw", mim);
        _logUint("EUL raw", eul);
        _logUint("LBTC raw", lbtc);

        if (!armed) {
            _log("DRY_RUN: no transaction sent. Set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX224_BROADCAST and PRIVATE_KEY to broadcast.");
            return;
        }

        _logAddr("Broadcast recipient", recipient);
        vm.startBroadcast(pk);
        _sweep(RSWETH_EXEC, RSWETH);
        _sweep(PUMPBTC_EXEC_A, PUMPBTC);
        _sweep(PUMPBTC_EXEC_B, PUMPBTC);
        _sweep(CURRENT_EXEC, MIM);
        _sweep(CURRENT_EXEC, EUL);
        _sweep(LBTC_EXEC, LBTC);
        _sweep(PUMPBTC_EXEC_A, PENDLE);
        _sweep(CURRENT_EXEC, AIBERA);
        IOFT(RSWETH).send{value: fee.nativeFee}(sp, fee, recipient);
        vm.stopBroadcast();
        _log("BROADCASTED: all 8 sweeps + rswETH LayerZero OFT send submitted.");
    }
}
