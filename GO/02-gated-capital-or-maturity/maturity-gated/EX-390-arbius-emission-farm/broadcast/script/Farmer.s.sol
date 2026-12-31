// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;
import {Script, console2} from "forge-std/Script.sol";
import {ArbiusFarmer} from "../src/ArbiusFarmer.sol";

interface IERC20Full {
    function balanceOf(address) external view returns(uint256);
    function approve(address, uint256) external returns(bool);
    function transfer(address, uint256) external returns(bool);
    function allowance(address, address) external view returns(uint256);
}
interface IEngineFull {
    function validatorDeposit(address validator_, uint256 amount_) external;
    function getValidatorMinimum() external view returns(uint256);
    function validators(address) external view returns(uint256 staked, uint256 since, address addr);
    function totalHeld() external view returns(uint256);
    function getReward() external view returns(uint256);
}
interface ISwapRouter {
    struct ExactInputSingleParams { address tokenIn; address tokenOut; uint24 fee; address recipient; uint256 deadline; uint256 amountIn; uint256 amountOutMinimum; uint160 sqrtPriceLimitX96; }
    function exactInputSingle(ExactInputSingleParams calldata params) external payable returns (uint256 amountOut);
}
interface IWETH { function withdraw(uint256) external; function balanceOf(address) external view returns(uint256); }

contract FarmerScript is Script {
    address constant ENGINE = 0x9b51Ef044d3486A1fB0A2D55A6e0CeeAdd323E66;
    address constant AIUS = 0x4a24B101728e07A52053c13FB4dB2BcF490CAbc3;
    address constant WETH = 0x82aF49447D8a07e3bd95BD0d56f35241523fBab1;
    address constant SWAP_ROUTER = 0xE592427A0AEce92De3Edee1F18E0157C05861564;
    uint256 constant DEPOSIT = 800e18;
    uint256 constant FEE_PER_TASK = 3500000000000000;

    function run() external {
        string memory phase = vm.envOr("PHASE", string("status"));
        uint256 pk = vm.envOr("PRIVATE_KEY", uint256(1));
        bool hasKey = vm.envOr("PRIVATE_KEY", uint256(0)) != 0;
        address farmerAddr = vm.envOr("FARMER", address(0));
        uint256 chunkSize = vm.envOr("CHUNK_SIZE", uint256(50));
        uint256 totalTasks = vm.envOr("TOTAL_TASKS", uint256(1700));
        uint256 totalChunks = totalTasks / chunkSize;
        uint256 startChunk = vm.envOr("CHUNK_START", uint256(0));
        uint256 endChunk = vm.envOr("CHUNK_END", totalChunks);
        if (endChunk > totalChunks) endChunk = totalChunks;
        address sender = vm.addr(pk);
        if (!hasKey) console2.log("DRY_RUN_SIMULATION_NO_PRIVATE_KEY_ENV");
        vm.startBroadcast(pk);
        if (keccak256(bytes(phase)) == keccak256(bytes("deploy"))) {
            ArbiusFarmer f = new ArbiusFarmer();
            console2.log("FARMER_DEPLOYED", address(f));
        } else if (keccak256(bytes(phase)) == keccak256(bytes("stake"))) {
            require(farmerAddr != address(0), "ABORT: set FARMER");
            uint256 feeTotal = FEE_PER_TASK * totalTasks;
            require(IERC20Full(AIUS).balanceOf(sender) >= DEPOSIT + feeTotal, "ABORT: insufficient AIUS for 800 stake + task fees");
            IERC20Full(AIUS).approve(ENGINE, type(uint256).max);
            IEngineFull(ENGINE).validatorDeposit(farmerAddr, DEPOSIT);
            ArbiusFarmer(farmerAddr).approveEngine();
            require(IERC20Full(AIUS).transfer(farmerAddr, feeTotal), "fee transfer failed");
            console2.log("STAKED_OK", DEPOSIT);
            console2.log("FUNDED_TASK_FEES", feeTotal);
        } else if (keccak256(bytes(phase)) == keccak256(bytes("submit"))) {
            require(farmerAddr != address(0), "ABORT: set FARMER");
            ArbiusFarmer f = ArbiusFarmer(farmerAddr);
            uint256 have = f.chunkLength();
            if (startChunk < have) startChunk = have;
            for (uint256 i = startChunk; i < endChunk; i++) {
                f.submitChunk(chunkSize);
                console2.log("SUBMITTED_CHUNK", i);
            }
        } else if (keccak256(bytes(phase)) == keccak256(bytes("solve"))) {
            require(farmerAddr != address(0), "ABORT: set FARMER");
            ArbiusFarmer f = ArbiusFarmer(farmerAddr);
            require(f.chunkLength() >= totalChunks, "ABORT: submit phase incomplete");
            for (uint256 i = startChunk; i < endChunk; i++) {
                f.solveChunk(i);
                console2.log("SOLVED_CHUNK", i);
            }
        } else if (keccak256(bytes(phase)) == keccak256(bytes("claim"))) {
            require(farmerAddr != address(0), "ABORT: set FARMER");
            ArbiusFarmer f = ArbiusFarmer(farmerAddr);
            for (uint256 i = startChunk; i < endChunk; i++) {
                f.claimChunk(i);
                console2.log("CLAIMED_CHUNK", i);
            }
        } else if (keccak256(bytes(phase)) == keccak256(bytes("withdraw-init"))) {
            require(farmerAddr != address(0), "ABORT: set FARMER");
            ArbiusFarmer f = ArbiusFarmer(farmerAddr);
            (uint256 staked,,) = IEngineFull(ENGINE).validators(farmerAddr);
            uint256 held = IEngineFull(ENGINE).totalHeld();
            uint256 amount = staked < held ? staked : held;
            require(amount > 0, "ABORT: amount 0");
            uint256 count = f.initiateWithdraw(amount);
            console2.log("WITHDRAW_INITIATED count", count);
            console2.log("AMOUNT", amount);
        } else if (keccak256(bytes(phase)) == keccak256(bytes("withdraw"))) {
            require(farmerAddr != address(0), "ABORT: set FARMER");
            ArbiusFarmer f = ArbiusFarmer(farmerAddr);
            uint256 count = vm.envOr("WITHDRAW_COUNT", f.lastWithdrawCount());
            f.withdraw(count);
            console2.log("WITHDREW_TO_OWNER", count);
        } else if (keccak256(bytes(phase)) == keccak256(bytes("sell"))) {
            uint256 bal = IERC20Full(AIUS).balanceOf(sender);
            require(bal > 0, "ABORT: no AIUS to sell");
            uint256 minOut = vm.envOr("MIN_WETH_OUT", uint256(0));
            IERC20Full(AIUS).approve(SWAP_ROUTER, bal);
            ISwapRouter(SWAP_ROUTER).exactInputSingle(ISwapRouter.ExactInputSingleParams({
                tokenIn: AIUS, tokenOut: WETH, fee: 10000, recipient: sender,
                deadline: block.timestamp, amountIn: bal, amountOutMinimum: minOut, sqrtPriceLimitX96: 0
            }));
            uint256 wb = IWETH(WETH).balanceOf(sender);
            IWETH(WETH).withdraw(wb);
            console2.log("SOLD_AIUS", bal);
            console2.log("UNWRAPPED_ETH", wb);
        } else {
            require(farmerAddr != address(0) || keccak256(bytes(phase)) == keccak256(bytes("status")), "ABORT: set FARMER");
            console2.log("STATUS phase", phase);
            console2.log("ENGINE_REWARD", IEngineFull(ENGINE).getReward());
            console2.log("ENGINE_MIN_STAKE", IEngineFull(ENGINE).getValidatorMinimum());
            console2.log("ENGINE_TOTAL_HELD", IEngineFull(ENGINE).totalHeld());
            if (farmerAddr != address(0)) {
                ArbiusFarmer f = ArbiusFarmer(farmerAddr);
                (uint256 staked,,) = IEngineFull(ENGINE).validators(farmerAddr);
                console2.log("FARMER_CHUNKS", f.chunkLength());
                console2.log("FARMER_STAKED", staked);
                console2.log("FARMER_AIUS_BAL", IERC20Full(AIUS).balanceOf(farmerAddr));
            }
        }
        vm.stopBroadcast();
    }
}
