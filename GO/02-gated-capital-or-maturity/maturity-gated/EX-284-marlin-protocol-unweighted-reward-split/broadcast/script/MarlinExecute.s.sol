// SPDX-License-Identifier: MIT
pragma solidity 0.8.19;

import "forge-std/Script.sol";
import "forge-std/console2.sol";

interface IERC20X {
    function balanceOf(address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
    function transfer(address, uint256) external returns (bool);
    function allowance(address, address) external view returns (uint256);
}
interface IWETHX is IERC20X { function deposit() external payable; function withdraw(uint256) external; }
interface IUniV2Router {
    function swapExactTokensForTokens(uint amountIn, uint amountOutMin, address[] calldata path, address to, uint deadline) external returns (uint[] memory amounts);
}
interface IUniV3Router {
    struct ExactInputSingleParams { address tokenIn; address tokenOut; uint24 fee; address recipient; uint256 deadline; uint256 amountIn; uint256 amountOutMinimum; uint160 sqrtPriceLimitX96; }
    function exactInputSingle(ExactInputSingleParams calldata params) external payable returns (uint256 amountOut);
}
interface IL1GatewayRouter {
    function getGateway(address) external view returns (address);
    function outboundTransfer(address _token, address _to, uint256 _amount, uint256 _maxGas, uint256 _gasPriceBid, bytes calldata _data) external payable returns (bytes memory);
}
interface IInbox {
    function calculateRetryableSubmissionFee(uint256 dataLength, uint256 baseFee) external view returns (uint256);
}
interface IL2GatewayRouter {
    function getGateway(address) external view returns (address);
    function outboundTransfer(address _l1Token, address _to, uint256 _amount, bytes calldata _data) external payable returns (bytes memory);
}
interface IReceiverStakingX is IERC20X {
    function getCurrentEpoch() external view returns (uint256);
    function depositAndSetSigner(uint256 amount, address signer) external;
    function withdraw(uint256 amount) external;
    function balanceOfAt(address, uint256) external view returns (uint256);
}
interface IStakeManagerX {
    function createStashAndDelegate(bytes32[] calldata tokens, uint256[] calldata amounts, address delegatedCluster) external;
}
interface IRewardDelegatorsX {
    function getClusterDelegation(address cluster, bytes32 tokenId) external view returns (uint256);
    function getDelegation(address cluster, address delegator, bytes32 tokenId) external view returns (uint256);
    function withdrawRewards(address delegator, address cluster) external returns (uint256);
}
interface IClusterSelectorX {
    function getCurrentEpoch() external view returns (uint256);
    function getClusters(uint256 epoch) external view returns (address[] memory);
}
interface IClusterRewardsX {
    function issueTickets(bytes32 networkId, uint24 epoch, uint16[] calldata tickets) external;
}
interface IClusterRegistryX {
    function getCommission(address cluster) external view returns (uint256);
    function isClusterValid(address cluster) external view returns (bool);
}

/// @notice Guarded execution script for EX-284 Marlin Protocol unweighted RewardDelegators split.
/// Run only via run.sh/submit.sh; broadcast requires explicit CONFIRM_BROADCAST=YES_EX284_ARB.
/// All keys are read from env inside Foundry; never stored in files.
contract MarlinExecute is Script {
    // Ethereum mainnet
    address constant POND_L1 = 0x57B946008913B82E4dF85f501cbAeD910e58D26C;
    address constant USDC_L1 = 0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48;
    address constant WETH_L1 = 0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2;
    address constant UNIV2_ROUTER_L1 = 0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D;
    address constant UNIV3_ROUTER_L1 = 0xE592427A0AEce92De3Edee1F18E0157C05861564;
    address constant L1_ROUTER = 0x72Ce9c846789fdB6fC1f34aC4AD25Dd9ef7031ef;
    address constant L1_CUSTOM_GW = 0xcEe284F754E854890e311e3280b767F80797180d;
    address constant L1_INBOX = 0x4Dbd4fc535Ac27206064B68FfCf827b0A60BAB3f;

    // Arbitrum One
    address constant POND_L2 = 0xdA0a57B710768ae17941a9Fa33f8B720c8bD9ddD;
    address constant STAKE_MANAGER = 0xf90490186F370f324DEF2871F077668455f65253;
    address constant RECEIVER_STAKING = 0x298222e9f54396e70EE1EB2FB58aad4e7Da1f878;
    address constant REWARD_DELEGATORS = 0xfB1F3fFa0d9819Da45D4E91967D46fAF025aa1c3;
    address constant CLUSTER_REWARDS = 0xc2033B3Ea8C226461ac7408BA948806F09148788;
    address constant CLUSTER_SELECTOR = 0xf1E4c2d4B2996C7c34b5a6136861D7385Cb0E843;
    address constant CLUSTER_REGISTRY = 0x1f3Fe1E2a752cF6732C8be849a424482639EffC9;
    address constant L2_ROUTER = 0x5288c571Fd7aD117beA99bF60FE0846C4E84F933;
    address constant L2_CUSTOM_GW = 0x096760F208390250649E3e8763348E783AEF5562;

    bytes32 constant POND_ID = 0x5802Add45f8Ec0A524470683E7295faaCc853f97cf4a8d3ffbaaf25ce0fd87c4;
    bytes32 constant ETH_ID = keccak256("ETH");
    // Zero-POND clusters with 10% commission observed in live 221-epoch scan.
    address constant T0 = 0x1Ae5bB4447fB609faeFcbe73ec9345d40445643E;
    address constant T1 = 0x98dE2a163628CF30402956499F98D8DB4bFf6530;
    address constant T2 = 0xbA21C226a076f1Edd85c8FD40AdDb66E9705f612;

    function _targets() internal pure returns (address[3] memory) { return [T0, T1, T2]; }

    function _requireCodeHash(address a, bytes32 expected) internal view {
        require(keccak256(a.code) == expected, "codehash changed");
    }
    function _preflightArb() internal view {
        require(block.chainid == 42161, "chain != 42161");
        require(POND_L2.code.length > 0 && RECEIVER_STAKING.code.length > 0 && REWARD_DELEGATORS.code.length > 0, "missing code");
        require(IL2GatewayRouter(L2_ROUTER).getGateway(POND_L1) == L2_CUSTOM_GW, "gateway mismatch");
        require(IL1GatewayRouter(L1_ROUTER).getGateway(POND_L1) == L1_CUSTOM_GW, "l1 gateway mismatch");
    }
    function _pk() internal view returns (uint256 pk, address owner) {
        pk = vm.envUint("PRIVATE_KEY");
        owner = vm.addr(pk);
    }

    // Stage 1 (Ethereum mainnet): ETH -> USDC (UniV3 0.05%) -> POND (UniV2) -> bridge POND to Arbitrum via canonical custom gateway.
    function runL1BuyBridge() external {
        require(block.chainid == 1, "chain != 1");
        (uint256 pk, address owner) = _pk();
        uint256 ethIn = vm.envUint("ETH_TO_SPEND");
        require(ethIn > 0, "ETH_TO_SPEND=0");
        require(owner.balance >= ethIn, "insufficient ETH");
        require(IL1GatewayRouter(L1_ROUTER).getGateway(POND_L1) == L1_CUSTOM_GW, "L1 gateway mismatch");
        uint256 minUsdc = vm.envOr("MIN_USDC_OUT", uint256(0));
        uint256 minPond = vm.envOr("MIN_POND_OUT", uint256(0));
        uint256 deadline = block.timestamp + vm.envOr("TX_DEADLINE_SEC", uint256(600));
        vm.startBroadcast(pk);
        IWETHX(WETH_L1).deposit{value: ethIn}();
        IWETHX(WETH_L1).approve(UNIV3_ROUTER_L1, ethIn);
        IUniV3Router(UNIV3_ROUTER_L1).exactInputSingle(
            IUniV3Router.ExactInputSingleParams({
                tokenIn: WETH_L1, tokenOut: USDC_L1, fee: 500, recipient: owner,
                deadline: deadline, amountIn: ethIn, amountOutMinimum: minUsdc, sqrtPriceLimitX96: 0
            })
        );
        uint256 usdcBal = IERC20X(USDC_L1).balanceOf(owner);
        IERC20X(USDC_L1).approve(UNIV2_ROUTER_L1, usdcBal);
        address[] memory path = new address[](2); path[0] = USDC_L1; path[1] = POND_L1;
        IUniV2Router(UNIV2_ROUTER_L1).swapExactTokensForTokens(usdcBal, minPond, path, owner, deadline);
        uint256 pondBal = IERC20X(POND_L1).balanceOf(owner);
        require(pondBal > 0, "no POND bought");
        IERC20X(POND_L1).approve(L1_CUSTOM_GW, pondBal);
        uint256 maxSubmissionCost = vm.envOr("MAX_SUBMISSION_COST", IInbox(L1_INBOX).calculateRetryableSubmissionFee(0, block.basefee));
        uint256 maxGas = vm.envOr("MAX_GAS", uint256(200000));
        uint256 gasPriceBid = vm.envOr("GAS_PRICE_BID", uint256(100000000));
        uint256 depositValue = maxSubmissionCost + maxGas * gasPriceBid;
        bytes memory data = abi.encode(maxSubmissionCost, bytes(""));
        IL1GatewayRouter(L1_ROUTER).outboundTransfer{value: depositValue}(POND_L1, owner, pondBal, maxGas, gasPriceBid, data);
        vm.stopBroadcast();
        console2.log("L1_POND_BOUGHT", pondBal);
        console2.log("L1_BRIDGE_VALUE_WEI", depositValue);
    }

    // Stage 2 (Arbitrum): deposit POND into ReceiverStaking and put 1 wei POND delegation on each zero-POND target cluster.
    function runL2Setup() external {
        _preflightArb();
        (uint256 pk, address owner) = _pk();
        uint256 bal = IERC20X(POND_L2).balanceOf(owner);
        uint256 amount = vm.envOr("POND_STAKE", uint256(0));
        if (amount == 0) { require(bal > 3, "POND balance too low"); amount = bal - 3; }
        require(bal >= amount, "insufficient POND");
        require(IReceiverStakingX(RECEIVER_STAKING).balanceOfAt(owner, IReceiverStakingX(RECEIVER_STAKING).getCurrentEpoch()) == 0, "already snapshotted/this script assumes fresh account");
        vm.startBroadcast(pk);
        IERC20X(POND_L2).approve(RECEIVER_STAKING, amount);
        IReceiverStakingX(RECEIVER_STAKING).depositAndSetSigner(amount, owner);
        IERC20X(POND_L2).approve(STAKE_MANAGER, type(uint256).max);
        bytes32[] memory ids = new bytes32[](1); ids[0] = POND_ID;
        uint256[] memory amts = new uint256[](1); amts[0] = 1;
        address[3] memory ts = _targets();
        for (uint256 i = 0; i < ts.length; i++) {
            IStakeManagerX(STAKE_MANAGER).createStashAndDelegate(ids, amts, ts[i]);
        }
        vm.stopBroadcast();
        console2.log("RECEIVER_STAKE", amount);
        console2.log("SNAPSHOT_NEXT_EPOCH_PENDING");
    }

    // Stage 3 (Arbitrum): issue receiver tickets for completed epochs whose selection contains one of our 1-wei targets, then withdraw POND rewards.
    function runL2Claim() external {
        _preflightArb();
        (uint256 pk, address owner) = _pk();
        uint256 from = vm.envUint("FROM_EPOCH");
        uint256 to = vm.envUint("TO_EPOCH");
        uint256 maxPages = vm.envOr("MAX_EPOCHS", uint256(192));
        require(to >= from, "range");
        if (to - from + 1 > maxPages) to = from + maxPages - 1;
        uint256 current = IClusterSelectorX(CLUSTER_SELECTOR).getCurrentEpoch();
        require(to < current, "TO_EPOCH not completed");
        address[3] memory ts = _targets();
        vm.startBroadcast(pk);
        for (uint256 ep = from; ep <= to; ep++) {
            address[] memory sel = IClusterSelectorX(CLUSTER_SELECTOR).getClusters(ep);
            address chosen = address(0);
            uint256 chosenIdx = 0;
            uint256 bestComm = type(uint256).max;
            for (uint256 j = 0; j < sel.length; j++) {
                for (uint256 k = 0; k < ts.length; k++) {
                    if (sel[j] == ts[k]) {
                        uint256 comm = IClusterRegistryX(CLUSTER_REGISTRY).getCommission(ts[k]);
                        uint256 totalPond = IRewardDelegatorsX(REWARD_DELEGATORS).getClusterDelegation(ts[k], POND_ID);
                        uint256 myPond = IRewardDelegatorsX(REWARD_DELEGATORS).getDelegation(ts[k], owner, POND_ID);
                        if (comm < 100 && totalPond == 1 && myPond == 1 && comm < bestComm && IClusterRegistryX(CLUSTER_REGISTRY).isClusterValid(ts[k])) {
                            bestComm = comm; chosen = ts[k]; chosenIdx = j;
                        }
                    }
                }
            }
            if (chosen != address(0)) {
                uint16[] memory tickets = new uint16[](sel.length - 1);
                if (chosenIdx + 1 < sel.length) tickets[chosenIdx] = 65535;
                IClusterRewardsX(CLUSTER_REWARDS).issueTickets(ETH_ID, uint24(ep), tickets);
                IRewardDelegatorsX(REWARD_DELEGATORS).withdrawRewards(owner, chosen);
                console2.log("CLAIMED_EPOCH", ep);
                console2.log("TARGET", chosen);
            }
        }
        vm.stopBroadcast();
    }

    // Stage 4 (Arbitrum): withdraw all ReceiverStaking POND and start canonical L2->L1 withdrawal (6.4d challenge).
    function runL2WithdrawBridge() external {
        _preflightArb();
        (uint256 pk, address owner) = _pk();
        uint256 amt = IERC20X(RECEIVER_STAKING).balanceOf(owner);
        require(amt > 0, "no ReceiverStaking balance");
        vm.startBroadcast(pk);
        IReceiverStakingX(RECEIVER_STAKING).withdraw(amt);
        uint256 pondBal = IERC20X(POND_L2).balanceOf(owner);
        IERC20X(POND_L2).approve(L2_CUSTOM_GW, pondBal);
        IL2GatewayRouter(L2_ROUTER).outboundTransfer(POND_L1, owner, pondBal, "");
        vm.stopBroadcast();
        console2.log("L2_BRIDGE_INITIATED_POND", pondBal);
    }

    // Stage 5 (Ethereum mainnet, after Outbox finalize): sell POND -> USDC (UniV2) -> WETH (UniV3) -> native ETH.
    function runL1Sell() external {
        require(block.chainid == 1, "chain != 1");
        (uint256 pk, address owner) = _pk();
        uint256 pondBal = IERC20X(POND_L1).balanceOf(owner);
        require(pondBal > 0, "no L1 POND (withdraw not finalized?)");
        uint256 minUsdc = vm.envOr("MIN_USDC_OUT", uint256(0));
        uint256 minWeth = vm.envOr("MIN_WETH_OUT", uint256(0));
        uint256 deadline = block.timestamp + vm.envOr("TX_DEADLINE_SEC", uint256(600));
        vm.startBroadcast(pk);
        IERC20X(POND_L1).approve(UNIV2_ROUTER_L1, pondBal);
        address[] memory path = new address[](2); path[0] = POND_L1; path[1] = USDC_L1;
        IUniV2Router(UNIV2_ROUTER_L1).swapExactTokensForTokens(pondBal, minUsdc, path, owner, deadline);
        uint256 usdcBal = IERC20X(USDC_L1).balanceOf(owner);
        IERC20X(USDC_L1).approve(UNIV3_ROUTER_L1, usdcBal);
        IUniV3Router(UNIV3_ROUTER_L1).exactInputSingle(
            IUniV3Router.ExactInputSingleParams({
                tokenIn: USDC_L1, tokenOut: WETH_L1, fee: 500, recipient: owner,
                deadline: deadline, amountIn: usdcBal, amountOutMinimum: minWeth, sqrtPriceLimitX96: 0
            })
        );
        uint256 wethBal = IERC20X(WETH_L1).balanceOf(owner);
        IWETHX(WETH_L1).withdraw(wethBal);
        vm.stopBroadcast();
        console2.log("L1_ETH_RECEIVED_WEI", owner.balance);
    }
}
