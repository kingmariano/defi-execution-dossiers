// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {BunniFirstDepositorExecutor} from "../src/BunniFirstDepositorExecutor.sol";

interface Vm {
    function envUint(string calldata) external view returns (uint256);
    function envAddress(string calldata) external view returns (address);
    function envString(string calldata) external view returns (string memory);
    function addr(uint256) external returns (address);
    function startBroadcast(uint256) external;
    function stopBroadcast() external;
}
interface IERC20 {
    function approve(address, uint256) external returns (bool);
}
interface IBunniHub {
    struct BunniKey { address pool; int24 tickLower; int24 tickUpper; }
    function owner() external view returns (address);
    function getBunniToken(BunniKey calldata key) external view returns (address);
}

/// @notice Guarded Foundry script for the NO-GO Bunni v1 conditional package.
/// STAGE=arm deploys a fresh helper and arms a brand-new BunniToken (deploy token,
/// deposit > MIN_INITIAL_SHARES, withdraw to 1 share, donate liquidity).
/// STAGE=harvest calls harvest(key) on EXECUTOR after a victim deposit.
/// The victim deposit cannot be manufactured permissionlessly; run.sh/submit.sh
/// enforce CONFIRM_BROADCAST=YES and CONFIRM_NO_GO_OVERRIDE=YES plus an interactive
/// prompt. Read PRIVATE_KEY from env; RPC_URL is supplied on the forge command line.
contract BunniFirstDepositorScript {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    IBunniHub constant HUB = IBunniHub(0xb5087F95643A9a4069471A28d32C569D9bd57fE4);
    IERC20 constant USDC = IERC20(0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48);
    IERC20 constant WETH = IERC20(0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2);
    address constant POOL = 0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640;
    address constant SAFE = 0x9a8FEe232DCF73060Af348a1B62Cdb0a19852d13;
    bytes32 constant HUB_HASH = 0xdbdf3c2cae70d920fdc1bfc5a216666531effacc69dbf986cc7097bbf9749c7e;

    event ArmPreflight(address hub, address safe, uint256 protocolFee, uint256 donationLiq, uint256 fund0, uint256 fund1);
    event HarvestPreflight(address executor, address token);

    function run() external {
        require(block.chainid == 1, "CHAIN_ID");
        require(address(HUB).code.length == 22781, "HUB_SIZE");
        require(keccak256(address(HUB).code) == HUB_HASH, "HUB_HASH");
        require(HUB.owner() == SAFE, "OWNER");

        string memory stage = vm.envString("STAGE");
        IBunniHub.BunniKey memory key = IBunniHub.BunniKey({pool: POOL, tickLower: -887200, tickUpper: 887200});
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address owner = vm.addr(pk);
        if (_eq(stage, "arm")) {
            require(HUB.getBunniToken(key) == address(0), "KEY_EXISTS");
            uint256 fund0 = vm.envUint("FUND_USDC");
            uint256 fund1 = vm.envUint("FUND_WETH");
            uint256 seed0 = vm.envUint("SEED_USDC");
            uint256 seed1 = vm.envUint("SEED_WETH");
            uint256 donationLiq = vm.envUint("DONATION_LIQUIDITY");
            require(fund0 >= seed0 && fund1 >= seed1 && donationLiq > 0, "PARAMS");
            emit ArmPreflight(address(HUB), SAFE, 1e17, donationLiq, fund0, fund1);
            vm.startBroadcast(pk);
            BunniFirstDepositorExecutor exec = new BunniFirstDepositorExecutor(owner);
            USDC.approve(address(exec), type(uint256).max);
            WETH.approve(address(exec), type(uint256).max);
            exec.arm(POOL, -887200, 887200, seed0, seed1, uint128(donationLiq), fund0, fund1);
            vm.stopBroadcast();
        } else if (_eq(stage, "harvest")) {
            address exec = vm.envAddress("EXECUTOR");
            require(exec != address(0), "EXECUTOR");
            require(HUB.getBunniToken(key) != address(0), "NO_TOKEN");
            emit HarvestPreflight(exec, HUB.getBunniToken(key));
            vm.startBroadcast(pk);
            BunniFirstDepositorExecutor(payable(exec)).harvest(POOL, -887200, 887200);
            vm.stopBroadcast();
        } else {
            revert("STAGE arm|harvest");
        }
    }

    function _eq(string memory a, string memory b) internal pure returns (bool) {
        return keccak256(bytes(a)) == keccak256(bytes(b));
    }
}
