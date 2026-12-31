// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Script.sol";
import "forge-std/console2.sol";

interface IERC20S {
    function balanceOf(address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
}
interface IWETHS is IERC20S {
    function deposit() external payable;
    function withdraw(uint256) external;
}
interface ISwapRouterS {
    struct ExactInputSingleParams {
        address tokenIn;
        address tokenOut;
        uint24 fee;
        address recipient;
        uint256 deadline;
        uint256 amountIn;
        uint256 amountOutMinimum;
        uint160 sqrtPriceLimitX96;
    }
    function exactInputSingle(ExactInputSingleParams calldata params) external payable returns (uint256 amountOut);
}
interface IDailyVestingS {
    function stake(uint256) external;
    function claim() external;
    function lockPeriod() external view returns (uint256);
    function APY() external view returns (uint256);
    function isVestingStop() external view returns (bool);
    function totalVesting() external view returns (uint256);
    function getContractInfo(address) external view returns (uint256,uint256,bool,bool,uint256,uint256,uint256,uint256,uint256);
}

/// @notice EX-419 Zero1 Labs DailyVesting v3 carry cycle (Ethereum mainnet, chain id 1).
/// PHASE=dryrun  : local fork simulation of full stake -> warp lockPeriod -> claim -> sell -> unwrap (no key, no broadcast)
/// PHASE=stake   : real broadcast of wrap -> swap ETH->DEAI -> stake into DAILY3
/// PHASE=claim   : real broadcast of claim() -> swap DEAI->WETH -> unwrap WETH -> ETH
contract EX419Cycle is Script {
    address constant DEAI   = 0x1495bc9e44Af1F8BCB62278D2bEC4540cF0C05ea;
    address constant WETH   = 0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2;
    address constant ROUTER = 0xE592427A0AEce92De3Edee1F18E0157C05861564;
    address constant DAILY3 = 0x8DBA1f564458dd46283ca3a4CDf6CA019963aB42;
    uint24 constant POOL_FEE = 3000;
    address constant SIM = address(0xBEEF);

    function run() external {
        uint256 chainId = block.chainid;
        require(chainId == 1, "EX419: wrong chain id");
        string memory phase = vm.envOr("PHASE", string("dryrun"));
        uint256 stakeWei = vm.envOr("STAKE_WEI", uint256(0.3115 ether));

        require(IDailyVestingS(DAILY3).isVestingStop() == false, "EX419: vesting stopped");
        // vault must hold enough DEAI to pay our expected interest (conservative preflight)
        uint256 vaultBal = IERC20S(DEAI).balanceOf(DAILY3);
        require(vaultBal > 200_000e18, "EX419: vault balance too low");

        if (keccak256(bytes(phase)) == keccak256(bytes("dryrun"))) {
            _dryRun(stakeWei);
        } else if (keccak256(bytes(phase)) == keccak256(bytes("stake"))) {
            require(
                keccak256(bytes(vm.envOr("CONFIRM_BROADCAST", string("")))) ==
                    keccak256(bytes("YES_I_UNDERSTAND_EX419")),
                "EX419: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX419"
            );
            uint256 pk = vm.envUint("PRIVATE_KEY");
            address who = vm.addr(pk);
            vm.startBroadcast(pk);
            _stake(stakeWei, who);
            vm.stopBroadcast();
        } else if (keccak256(bytes(phase)) == keccak256(bytes("claim"))) {
            require(
                keccak256(bytes(vm.envOr("CONFIRM_BROADCAST", string("")))) ==
                    keccak256(bytes("YES_I_UNDERSTAND_EX419")),
                "EX419: set CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX419"
            );
            uint256 pk = vm.envUint("PRIVATE_KEY");
            address who = vm.addr(pk);
            vm.startBroadcast(pk);
            _claimAndSell(who);
            vm.stopBroadcast();
        } else {
            revert("EX419: PHASE must be dryrun|stake|claim");
        }
    }

    function _stake(uint256 stakeWei, address who) internal {
        IWETHS(WETH).deposit{value: stakeWei}();
        IERC20S(WETH).approve(ROUTER, type(uint256).max);
        uint256 minDeai = vm.envOr("MIN_DEAI_OUT", uint256(1_050_000e18));
        uint256 deaiOut = ISwapRouterS(ROUTER).exactInputSingle(
            ISwapRouterS.ExactInputSingleParams({
                tokenIn: WETH,
                tokenOut: DEAI,
                fee: POOL_FEE,
                recipient: who,
                deadline: block.timestamp,
                amountIn: stakeWei,
                amountOutMinimum: minDeai,
                sqrtPriceLimitX96: 0
            })
        );
        IERC20S(DEAI).approve(DAILY3, type(uint256).max);
        IDailyVestingS(DAILY3).stake(deaiOut);
        console2.log("stake_eth_wei", stakeWei);
        console2.log("deai_staked", deaiOut);
        console2.log("maturity_timestamp", block.timestamp + IDailyVestingS(DAILY3).lockPeriod());
    }

    function _claimAndSell(address who) internal {
        (uint256 due,,,,,,,,) = IDailyVestingS(DAILY3).getContractInfo(who);
        require(due > 0, "EX419: nothing claimable (lock not elapsed / already claimed)");
        require(IERC20S(DEAI).balanceOf(DAILY3) >= due, "EX419: vault DEAI insufficient for claim");
        uint256 beforeBal = IERC20S(DEAI).balanceOf(who);
        IDailyVestingS(DAILY3).claim();
        uint256 deaiOut = IERC20S(DEAI).balanceOf(who) - beforeBal;
        require(deaiOut > 0, "EX419: nothing claimed (lock not elapsed / already claimed)");
        IERC20S(DEAI).approve(ROUTER, type(uint256).max);
        uint256 minWeth = vm.envOr("MIN_WETH_OUT", uint256(0.33 ether));
        uint256 wethOut = ISwapRouterS(ROUTER).exactInputSingle(
            ISwapRouterS.ExactInputSingleParams({
                tokenIn: DEAI,
                tokenOut: WETH,
                fee: POOL_FEE,
                recipient: who,
                deadline: block.timestamp,
                amountIn: deaiOut,
                amountOutMinimum: minWeth,
                sqrtPriceLimitX96: 0
            })
        );
        IWETHS(WETH).withdraw(wethOut);
        console2.log("deai_claimed", deaiOut);
        console2.log("weth_received", wethOut);
    }

    function _dryRun(uint256 stakeWei) internal {
        vm.deal(SIM, stakeWei);
        vm.startPrank(SIM);
        IWETHS(WETH).deposit{value: stakeWei}();
        IERC20S(WETH).approve(ROUTER, type(uint256).max);
        uint256 deaiOut = ISwapRouterS(ROUTER).exactInputSingle(
            ISwapRouterS.ExactInputSingleParams({
                tokenIn: WETH,
                tokenOut: DEAI,
                fee: POOL_FEE,
                recipient: SIM,
                deadline: block.timestamp,
                amountIn: stakeWei,
                amountOutMinimum: 0,
                sqrtPriceLimitX96: 0
            })
        );
        IERC20S(DEAI).approve(DAILY3, type(uint256).max);
        IDailyVestingS(DAILY3).stake(deaiOut);
        uint256 lock = IDailyVestingS(DAILY3).lockPeriod();
        vm.warp(block.timestamp + lock + 1);
        uint256 beforeBal = IERC20S(DEAI).balanceOf(SIM);
        IDailyVestingS(DAILY3).claim();
        uint256 deaiClaimed = IERC20S(DEAI).balanceOf(SIM) - beforeBal;
        IERC20S(DEAI).approve(ROUTER, type(uint256).max);
        uint256 wethOut = ISwapRouterS(ROUTER).exactInputSingle(
            ISwapRouterS.ExactInputSingleParams({
                tokenIn: DEAI,
                tokenOut: WETH,
                fee: POOL_FEE,
                recipient: SIM,
                deadline: block.timestamp,
                amountIn: deaiClaimed,
                amountOutMinimum: 0,
                sqrtPriceLimitX96: 0
            })
        );
        IWETHS(WETH).withdraw(wethOut);
        vm.stopPrank();
        uint256 ethOut = SIM.balance;
        uint256 grossGain = ethOut > stakeWei ? ethOut - stakeWei : 0;
        console2.log("dryrun_stake_eth_wei", stakeWei);
        console2.log("dryrun_deai_bought", deaiOut);
        console2.log("dryrun_lock_seconds", lock);
        console2.log("dryrun_deai_claimed", deaiClaimed);
        console2.log("dryrun_eth_out_wei", ethOut);
        console2.log("dryrun_gross_gain_wei", grossGain);
        console2.log("dryrun_gas_price_wei", tx.gasprice);
        require(ethOut > stakeWei + 0.03 ether, "EX419 dryrun: expected net < 0.03 ETH");
    }
}
