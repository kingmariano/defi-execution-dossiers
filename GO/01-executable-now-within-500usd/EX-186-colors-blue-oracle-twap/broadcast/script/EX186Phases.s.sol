// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "../src/EX186ShadowSwapper.sol";

interface Vm186 {
    function envOr(string calldata name, uint256 defaultValue) external view returns (uint256);
    function envOr(string calldata name, address defaultValue) external view returns (address);
    function envOr(string calldata name, string calldata defaultValue) external view returns (string memory);
    function envString(string calldata name) external view returns (string memory);
    function startBroadcast(uint256 privateKey) external;
    function stopBroadcast() external;
    function toString(uint256 value) external pure returns (string memory);
}

interface ITreasury186 {
    function allocateSeigniorage() external;
    function epoch() external view returns (uint256);
    function nextEpochPoint() external view returns (uint256);
    function getPegTokenPrice(address) external view returns (uint256);
}

interface IOracle186 {
    function update() external;
    function nextEpochPoint() external view returns (uint256);
}

interface IERC20186 {
    function approve(address, uint256) external returns (bool);
    function balanceOf(address) external view returns (uint256);
}

interface IBoardroom186 {
    function stake(uint256) external;
    function claimReward() external;
    function claimRewardWithOption(uint256) external payable;
    function requestWithdraw(uint256) external;
    function finalizeWithdraw() external;
    function balanceOf(address) external view returns (uint256);
}

/// @notice EX-186 per-phase Foundry broadcast script (Sonic chain 146).
///         Full multi-block orchestration (boundary timing, 172 backlog calls, exits) is in
///         driver.py and run.sh. This script provides auditable, guarded single-phase
///         transactions and deploys the stateless swapper helper.
/// Env: PRIVATE_KEY (broadcast only), RPC_URL, DRY_RUN=1 default, PHASE=plan|anchor|stake|
///      manipulate|allocate|claim|claimVesting|requestWithdraw|finalizeWithdraw|deploySwapper|
///      approveBoardroom, OLD_SPEND_WEI, NEW_SPEND_WEI, MIN_OUT, USE_SWAPPER.
contract EX186Phases {
    Vm186 constant vm = Vm186(address(uint160(uint256(keccak256("hevm cheat code")))));

    address constant ORACLE = 0x06666C289c6166Dc2EedAA8dB42C4451aCe78238;
    address constant TREASURY = 0xd8C33f436f3f14E424b3c61043c73c3365De20c2;
    address constant BOARDROOM = 0x065442DD421D7bC6a1F6a193872882C61d159947;
    address constant BLUE = 0x11adA83cDD4771D280457bEeA4Fd130F67F6ECC7;
    address constant RED = 0xc52A41B03d1E5C68E9873EfFd29fDf71799C5eA0;
    address constant WS = 0x039e2fB66102314Ce7b64Ce5Ce3E5183bc94aD38;
    address constant BLUE_PAIR = 0x962408C1758a9Ec73d421e13A5a2B88FE4dAB02e;
    address constant OLD_BLUE_PAIR = 0x1c474DA2D8642FD606043e38C11Ed4D172333a52;
    address constant RED_PAIR = 0xB98eAa3f57C9C1671c4d7Fa9CBe846bd39dFF71A;

    event Phase(uint256 indexed step, address target, uint256 value, string label);

    function run() external {
        bool dryRun = vm.envOr("DRY_RUN", uint256(1)) != 0;
        string memory phase = vm.envOr("PHASE", string("plan"));
        string memory rpc = vm.envString("RPC_URL");
        emit Phase(0, address(0), block.chainid, rpc);
        uint256 pk = vm.envOr("PRIVATE_KEY", uint256(0));
        address swapper = vm.envOr("SWAPPER_ADDRESS", address(0));
        uint256 oldSpend = vm.envOr("OLD_SPEND_WEI", uint256(1980565482683416182784));
        uint256 newSpend = vm.envOr("NEW_SPEND_WEI", uint256(4211363418021636000000));
        uint256 minOut = vm.envOr("MIN_OUT", uint256(0));

        if (dryRun || _eq(phase, "plan")) {
            emit Phase(1, TREASURY, ITreasury186(TREASURY).epoch(), "treasury_epoch");
            emit Phase(2, TREASURY, ITreasury186(TREASURY).nextEpochPoint(), "treasury_nextEpochPoint");
            emit Phase(3, ORACLE, IOracle186(ORACLE).nextEpochPoint(), "oracle_nextEpochPoint");
            emit Phase(4, TREASURY, ITreasury186(TREASURY).getPegTokenPrice(BLUE), "blue_price");
            require(dryRun, "plan is dry-run only");
            return;
        }
        require(pk != 0, "PRIVATE_KEY required for broadcast");

        vm.startBroadcast(pk);
        if (_eq(phase, "deploySwapper")) {
            new EX186ShadowSwapper();
        } else if (_eq(phase, "anchor")) {
            IOracle186(ORACLE).update();
        } else if (_eq(phase, "approveBoardroom")) {
            IERC20186(RED).approve(BOARDROOM, type(uint256).max);
        } else if (_eq(phase, "stake")) {
            // stakes caller's RED balance in Boardroom; does not swap
            uint256 bal = IERC20186(RED).balanceOf(msg.sender);
            IBoardroom186(BOARDROOM).stake(bal);
        } else if (_eq(phase, "manipulate")) {
            require(swapper != address(0), "SWAPPER_ADDRESS required");
            require(IERC20186(WS).balanceOf(msg.sender) >= oldSpend + newSpend, "wS balance");
            IERC20186(WS).approve(swapper, type(uint256).max);
            if (oldSpend > 0) {
                EX186ShadowSwapper(swapper).swapV2(OLD_BLUE_PAIR, WS, oldSpend, 50, 0);
            }
            EX186ShadowSwapper(swapper).swapV2(BLUE_PAIR, WS, newSpend, 30, minOut);
        } else if (_eq(phase, "allocate")) {
            ITreasury186(TREASURY).allocateSeigniorage();
        } else if (_eq(phase, "claim")) {
            IBoardroom186(BOARDROOM).claimReward();
        } else if (_eq(phase, "claimVesting")) {
            IBoardroom186(BOARDROOM).claimRewardWithOption(2);
        } else if (_eq(phase, "requestWithdraw")) {
            IBoardroom186(BOARDROOM).requestWithdraw(IBoardroom186(BOARDROOM).balanceOf(msg.sender));
        } else if (_eq(phase, "finalizeWithdraw")) {
            IBoardroom186(BOARDROOM).finalizeWithdraw();
        } else {
            revert("unknown PHASE");
        }
        vm.stopBroadcast();
    }

    function _eq(string memory a, string memory b) internal pure returns (bool) {
        return keccak256(bytes(a)) == keccak256(bytes(b));
    }
}
