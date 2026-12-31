// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {AxiaResidualExecutor} from "../src/AxiaResidualExecutor.sol";

interface Vm {
    function envOr(string calldata name, string calldata defaultValue) external view returns (string memory);
    function envOr(string calldata name, uint256 defaultValue) external view returns (uint256);
    function envOr(string calldata name, address defaultValue) external view returns (address);
    function envString(string calldata name) external view returns (string memory);
    function envUint(string calldata name) external view returns (uint256);
    function addr(uint256 privateKey) external view returns (address);
    function deal(address who, uint256 newBalance) external;
    function prank(address msgSender) external;
    function startPrank(address msgSender) external;
    function stopPrank() external;
    function startBroadcast(uint256 privateKey) external;
    function stopBroadcast() external;
    function createSelectFork(string calldata urlOrAlias, uint256 blockNumber) external returns (uint256);
    function warp(uint256 newTimestamp) external;
}

interface IERC20s {
    function balanceOf(address) external view returns (uint256);
    function transfer(address, uint256) external returns (bool);
}
interface IAxiaS is IERC20s { function nextDayTime() external view returns (uint256); }
interface ILonePoolS {
    function totalFrozen() external view returns (uint256);
    function frozenOf(address) external view returns (uint256);
    function dividendsOf(address) external view returns (uint256);
    function MIN_DIVIDENDS_DUR() external view returns (uint256);
    function MINIMUM_STAKE() external view returns (uint256);
    function stakingEnabled() external view returns (bool);
}
interface IUniV2PairS {
    function token0() external view returns (address);
    function token1() external view returns (address);
    function getReserves() external view returns (uint112, uint112, uint32);
}

/// @notice EX-274 Axia Protocol Polygon residual LonePool drain - phased runner.
///   PHASE=stake  : deploy AxiaResidualExecutor, transfer WETH, buy exact X AXIA and stake into LonePool.
///   PHASE=claim  : call executor.claimAndSell() once (atomic trigger + unstake + sell).
///   PHASE=simulate (dry-run only): fork, fund WETH float, stage, warp to emission, claim, report profit.
/// Dry-run by default. Broadcast requires CONFIRM_BROADCAST=YES and PRIVATE_KEY in env; keys are never printed.
contract AxiaResidualDrain {
    Vm private constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    IERC20s private constant WETH = IERC20s(0x7ceB23fD6bC0adD59E62ac25578270cFf1b9f619);
    IAxiaS private constant AXIA = IAxiaS(0x49690541E3f6E933A9aa3cFFEe6010a7BB5B72d7);
    ILonePoolS private constant LONE = ILonePoolS(0x6c43CD84F2199eeF1e7FcF169357b6c7948EfE03);
    IUniV2PairS private constant PAIR = IUniV2PairS(0xFa447eeC17206c4948cba28a229346AF925C2B07);
    IUniV2PairS private constant QPAIR = IUniV2PairS(0xadbF1854e5883eB8aa7BAf50705338739e558E5b);

    uint256 private constant LONE_EMISSION_SHARE = 188984342752180664062500;
    address private constant DRY_SENDER = address(0xBEEF);
    uint256 private constant DRY_WETH_FLOAT = 0.02 ether;
    uint256 private constant WETH_BUFFER = 0.00005 ether;

    event Preflight(string key, uint256 value);
    event Result(string key, uint256 value);

    function run() external {
        string memory phase = vm.envString("PHASE");
        string memory confirm = vm.envOr("CONFIRM_BROADCAST", string("NO"));
        bool live = keccak256(bytes(confirm)) == keccak256(bytes("YES"));

        address sender;
        uint256 pk;
        if (live) {
            require(block.chainid == 137, "EX-274: wrong chain (need Polygon 137)");
            pk = vm.envUint("PRIVATE_KEY");
            sender = vm.addr(pk);
            require(address(AXIA).code.length > 0 && address(LONE).code.length > 0, "EX-274: missing code");
            vm.startBroadcast(pk);
        } else {
            string memory rpc = vm.envString("RPC_URL");
            uint256 forkBlock = vm.envOr("FORK_BLOCK", uint256(99926000));
            vm.createSelectFork(rpc, forkBlock);
            sender = DRY_SENDER;
            vm.deal(sender, 10 ether);
            vm.startPrank(sender);
            vm.stopPrank();
            vm.prank(address(QPAIR));
            require(WETH.transfer(sender, DRY_WETH_FLOAT), "dry WETH funding failed");
            vm.startPrank(sender);
        }

        require(LONE.stakingEnabled(), "EX-274: staking disabled");
        bytes32 phaseHash = keccak256(bytes(phase));
        if (phaseHash == keccak256(bytes("stake"))) {
            _stakeLiveOrDry(sender);
        } else if (phaseHash == keccak256(bytes("claim"))) {
            require(live, "claim mode is for broadcast; use PHASE=simulate for dry-run");
            _claimLive(sender);
        } else if (phaseHash == keccak256(bytes("simulate"))) {
            require(!live, "simulate is dry-run only");
            uint256 weth0 = WETH.balanceOf(sender);
            address exec = _stakeLiveOrDry(sender);
            uint256 gate = AXIA.nextDayTime();
            uint256 minMature = block.timestamp + LONE.MIN_DIVIDENDS_DUR();
            vm.warp((gate > minMature ? gate : minMature) + 1);
            AxiaResidualExecutor(exec).claimAndSell();
            uint256 weth1 = WETH.balanceOf(sender);
            emit Result("sim_initial_weth", weth0);
            emit Result("sim_final_weth", weth1);
            emit Result("sim_profit_weth", weth1 > weth0 ? weth1 - weth0 : 0);
        } else {
            revert("PHASE must be stake, claim, or simulate");
        }

        if (live) {
            vm.stopBroadcast();
        } else {
            vm.stopPrank();
        }
    }

    function _calcOptimalX() internal view returns (uint256 x, uint256 poolBal, uint256 frozen) {
        poolBal = AXIA.balanceOf(address(LONE));
        frozen = LONE.totalFrozen();
        require(poolBal > 0 && frozen > 0, "EX-274: empty pool");
        require(LONE_EMISSION_SHARE > poolBal, "EX-274: pool balance >= emission share; re-size");
        uint256 raw = (poolBal * frozen) / (LONE_EMISSION_SHARE - poolBal);
        x = (raw * 999) / 1000;
        require(x >= LONE.MINIMUM_STAKE(), "EX-274: below min stake");
    }

    function _stakeLiveOrDry(address sender) internal returns (address exec) {
        (uint256 x,,) = _calcOptimalX();
        require(PAIR.token0() == address(AXIA) && PAIR.token1() == address(WETH), "EX-274: pair order");
        (uint112 rAxia, uint112 rWeth,) = PAIR.getReserves();
        uint256 wethIn = (uint256(rWeth) * x * 1000) / ((uint256(rAxia) - x) * 997) + 1;
        emit Preflight("stake_axia", x);
        emit Preflight("weth_in", wethIn);
        require(WETH.balanceOf(sender) >= wethIn + WETH_BUFFER, "EX-274: insufficient WETH (bridge first)");
        AxiaResidualExecutor executor = new AxiaResidualExecutor();
        exec = address(executor);
        require(WETH.transfer(exec, wethIn + WETH_BUFFER), "WETH transfer to executor failed");
        executor.stage();
        uint256 actual = executor.stakedAmount();
        emit Result("executor", uint256(uint160(exec)));
        emit Result("staked_axia", actual);
        emit Result("weth_spent", executor.wethSpent());
    }

    function _claimLive(address sender) internal {
        address exec = vm.envOr("EXECUTOR", address(0));
        require(exec != address(0) && exec.code.length > 0, "EX-274: set EXECUTOR to staged executor contract");
        uint256 beforeWeth = WETH.balanceOf(sender);
        AxiaResidualExecutor(exec).claimAndSell();
        emit Result("weth_returned", WETH.balanceOf(sender) - beforeWeth);
    }
}
