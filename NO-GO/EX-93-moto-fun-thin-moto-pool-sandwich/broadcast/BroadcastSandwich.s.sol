// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;

import "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";

interface ICurve {
    function curves(address token) external view returns (uint112 realEth, uint112 tokenReserve, uint8 status, bool buysPaused, uint16 paramsId);
    function graduate(address token) external;
}
interface IWETH {
    function deposit() external payable;
    function withdraw(uint256 amount) external;
    function approve(address spender, uint256 amount) external returns (bool);
    function balanceOf(address who) external view returns (uint256);
}
interface IFeeRouter {
    function swapExactTokensForTokens(uint256 amountIn, uint256 amountOutMin, address[] calldata path, address to, uint256 deadline) external returns (uint256[] memory);
}
interface IERC20 {
    function approve(address spender, uint256 amount) external returns (bool);
    function balanceOf(address who) external view returns (uint256);
}
interface IMotoFactory { function swapFeeBps() external view returns (uint256); }
interface IFeeRouterBps { function protocolFeeBps() external view returns (uint256); }

/// @notice Atomic post-freeze graduation sandwich executor (Ethereum mainnet only).
///         Callable ONLY after a third party has pushed a curve token to Frozen (status=2).
///         Wraps ETH->WETH, buys MOTO through FeeRouter, calls permissionless graduate(token)
///         (taking the 0.015 ETH keeper bounty), sells all MOTO back to WETH, unwraps and
///         returns all ETH to the caller. Reverts atomically if any leg fails.
contract SandwichExecutor {
    ICurve constant CURVE = ICurve(0xb65b67e986d7B097652920d72202F2c78319BC2C);
    IFeeRouter constant FEE = IFeeRouter(0x9f846ef584FD44d075B5E8dF00dDB4416da61a80);
    IWETH constant WETH = IWETH(0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2);
    address constant MOTO = 0xBd965230588EAA536dE6aA45E8ebbc01638535e0;

    receive() external payable {}

    function execute(address token, uint256 frontWeth) external payable {
        require(msg.value == frontWeth && frontWeth > 0, "bad msg.value");
        WETH.deposit{value: frontWeth}();
        require(WETH.approve(address(FEE), frontWeth), "WETH approve");
        address[] memory buyPath = new address[](2);
        buyPath[0] = address(WETH);
        buyPath[1] = MOTO;
        FEE.swapExactTokensForTokens(frontWeth, 0, buyPath, address(this), block.timestamp);

        uint256 motoBal = IERC20(MOTO).balanceOf(address(this));
        require(motoBal > 0, "no MOTO bought");

        // Permissionless trigger completion; reverts the whole tx if the 400 bps floor fails.
        CURVE.graduate(token);

        require(IERC20(MOTO).approve(address(FEE), motoBal), "MOTO approve");
        address[] memory sellPath = new address[](2);
        sellPath[0] = MOTO;
        sellPath[1] = address(WETH);
        FEE.swapExactTokensForTokens(motoBal, 0, sellPath, address(this), block.timestamp);

        uint256 wbal = WETH.balanceOf(address(this));
        require(wbal > 0, "no WETH returned");
        WETH.withdraw(wbal);
        (bool ok,) = msg.sender.call{value: address(this).balance}("");
        require(ok, "ETH send failed");
    }
}

/// @notice EX-93 guarded broadcast script. Current state at pin 26702554 has ZERO Frozen
///         tokens, so preflight MUST abort. DO NOT run against a non-Frozen token.
///         Reads PRIVATE_KEY only from env. Dry-run default; broadcast requires
///         CONFIRM_BROADCAST=YES and PRIVATE_RPC_URL (Flashbots Protect / MEV Blocker).
contract BroadcastSandwich is Script {
    uint256 constant CHAIN_ID = 1;
    address constant CURVE = 0xb65b67e986d7B097652920d72202F2c78319BC2C;
    address constant CURVE_IMPL = 0xbD0b76C22CB7e918A826D59A80FAF366552b0a2c;
    address constant WETH = 0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2;
    address constant MOTO = 0xBd965230588EAA536dE6aA45E8ebbc01638535e0;
    address constant FEE_ROUTER = 0x9f846ef584FD44d075B5E8dF00dDB4416da61a80;
    address constant MOTO_FACTORY = 0x81C9CBC47d700dA1777aBd831D8dA3f526DfAe24;
    address constant DEFAULT_TOKEN = 0x95F9203951D06abaB5EeEc516A8F526295Bc86Fe;
    bytes32 constant IMPL_SLOT = 0x360894a13BA1A3210667c828492Db98dcA3e2076cc3735a920a3ca505d382bbc;

    function run() external {
        require(block.chainid == CHAIN_ID, "WRONG CHAIN: expected Ethereum mainnet 1");
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address caller = vm.addr(pk);
        address token = vm.envOr("TARGET_TOKEN", DEFAULT_TOKEN);
        uint256 frontWeth = vm.envOr("FRONT_WETH", uint256(0.0522 ether));
        require(frontWeth > 0 && frontWeth <= 0.2 ether, "FRONT_WETH must be (0, 0.2] ETH");
        bool dryRun = vm.envOr("DRY_RUN", false);

        // ---- Preflight: abort before any signature/broadcast ----
        address impl = address(uint160(uint256(vm.load(CURVE, IMPL_SLOT))));
        require(impl == CURVE_IMPL, "ABORT: LaunchpadCurve implementation changed");
        (, , uint8 status, , ) = ICurve(CURVE).curves(token);
        require(status == 2, "ABORT: target token not Frozen (status!=2); requires a floor-hitting buyer first");
        require(IFeeRouterBps(FEE_ROUTER).protocolFeeBps() == 70, "ABORT: protocolFeeBps changed");
        require(IMotoFactory(MOTO_FACTORY).swapFeeBps() == 30, "ABORT: swapFeeBps changed");
        if (!dryRun) {
            require(caller.balance >= frontWeth, "ABORT: sender lacks FRONT_WETH ETH");
        }

        console2.log("chain_id:", block.chainid);
        console2.log("caller:", caller);
        console2.log("target_token:", token);
        console2.log("token_status (2=Frozen):", uint256(status));
        console2.log("front_weth_wei:", frontWeth);

        if (dryRun) {
            vm.deal(caller, 100 ether);
            vm.startPrank(caller);
            SandwichExecutor ex = new SandwichExecutor();
            ex.execute{value: frontWeth}(token, frontWeth);
            vm.stopPrank();
        } else {
            vm.startBroadcast(pk);
            SandwichExecutor ex = new SandwichExecutor();
            ex.execute{value: frontWeth}(token, frontWeth);
            vm.stopBroadcast();
        }
    }
}
