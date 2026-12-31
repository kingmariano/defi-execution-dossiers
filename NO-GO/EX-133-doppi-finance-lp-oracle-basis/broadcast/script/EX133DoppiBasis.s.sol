// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

/// Minimal no-dependency cheatcode interface (no forge-std vendored).
interface Vm {
    function envOr(string calldata name, uint256 defaultValue) external view returns (uint256);
    function envUint(string calldata name) external view returns (uint256);
    function addr(uint256 privateKey) external view returns (address);
    function prank(address sender) external;
    function startPrank(address sender) external;
    function stopPrank() external;
    function startBroadcast(uint256 privateKey) external;
    function stopBroadcast() external;
}

interface IERC20 {
    function balanceOf(address account) external view returns (uint256);
    function approve(address spender, uint256 amount) external returns (bool);
    function transfer(address to, uint256 amount) external returns (bool);
}

interface IDoppiRouter {
    function deposit(address asset, uint256 amount) external returns (uint256 shares);
    function redeem(uint256 shares) external returns (uint256 assetsA, uint256 assetsB);
    function getWithdrawableAmount(address user) external view returns (uint256 maxWithdrawable);
}

interface IPancakeV3Router {
    struct ExactInputSingleParams {
        address tokenIn;
        address tokenOut;
        uint24 fee;
        address recipient;
        uint256 amountIn;
        uint256 amountOutMinimum;
        uint160 sqrtPriceLimitX96;
    }
    function exactInputSingle(ExactInputSingleParams calldata params) external payable returns (uint256 amountOut);
}

/// EX-133 — Doppi Finance LP oracle-vs-market basis (BSC, chain id 56).
///
/// VERDICT: NO-GO. Live at block 141275895 the LP holds only 0.009937168857874832 BTCB;
/// oracle 48,331.13 vs Pancake V3 effective 48,339.32 => theoretical gross ceiling $0.0814.
/// Fork max observed: D=1M USDT gross $0.06207, gas $0.03062, on-chain net $0.03145.
/// At the $500 budget (D=500) net is -$0.00154. Aave flashloan fee 5 bps ($0.50 per 1k)
/// exceeds the $0.0388 gross. Cross-chain roundtrip fixed fees >$4.2 > ceiling.
///
/// Env: DRY_RUN (default 1), DEPOSIT_USDT (default 1000e18), PRIVATE_KEY (broadcast only),
///      RPC_URL (used by forge script), CONFIRM_BROADCAST / ACKNOWLEDGE_NO_GO (run.sh gates).
/// DRY_RUN=1 simulates on the current fork state using USDT borrowed from the Pancake V3
/// pool solely for local simulation; no key, no broadcast, no state persisted.
contract EX133DoppiBasis {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    address constant USDT = 0x55d398326f99059fF775485246999027B3197955;
    address constant BTCB = 0x7130d2A12B9BCbFAe4f2634d864A1Ee1Ce3Ead9c;
    address constant LP = 0x9CaA7f14aafC28Ab6e3e2b47362211c1862D30C6;
    address constant ROUTER = 0xE3aA45a906e19Ca2cE501eb6932f45832d30fc81;
    address constant PCS_ROUTER = 0x13f4EA83D0bd40E75C8222255bc855a974568Dd4;
    address constant PCS_POOL = 0x46Cf1cF8c69595804ba91dFdd8d6b960c9B0a7C4;

    event BasisRun(
        address indexed actor,
        uint256 depositUSDT,
        uint256 sharesMinted,
        uint256 btcOut,
        uint256 swapOutUSDT,
        uint256 endUSDT,
        uint256 profitUSDT,
        bool dryRun
    );

    receive() external payable {}

    function run() external {
        bool dryRun = vm.envOr("DRY_RUN", uint256(1)) != 0;
        uint256 deposit = vm.envOr("DEPOSIT_USDT", uint256(1_000 ether));
        require(deposit >= 1 ether && deposit <= 10_000_000 ether, "DEPOSIT_USDT out of range");

        address actor;
        if (dryRun) {
            require(vm.envOr("PRIVATE_KEY", uint256(0)) == 0, "DRY_RUN=1: do not set PRIVATE_KEY");
            actor = 0x000000000000000000000000000000000000bEEF;
            // Local fork-only funding: borrow USDT from the live Pancake V3 pool via prank.
            vm.prank(PCS_POOL);
            require(IERC20(USDT).transfer(actor, deposit), "sim funding failed");
            vm.startPrank(actor);
            _run(actor, deposit, true);
            vm.stopPrank();
        } else {
            uint256 pk = vm.envUint("PRIVATE_KEY");
            require(pk != 0, "PRIVATE_KEY required for broadcast");
            actor = vm.addr(pk);
            require(IERC20(USDT).balanceOf(actor) >= deposit, "signer USDT balance < DEPOSIT_USDT");
            vm.startBroadcast(pk);
            _run(actor, deposit, false);
            vm.stopBroadcast();
        }
    }

    function _run(address actor, uint256 deposit, bool dryRun) internal {
        uint256 startBal = IERC20(USDT).balanceOf(actor);
        IERC20(USDT).approve(ROUTER, type(uint256).max);
        IERC20(LP).approve(ROUTER, type(uint256).max);
        IERC20(BTCB).approve(PCS_ROUTER, type(uint256).max);

        uint256 shares = IDoppiRouter(ROUTER).deposit(USDT, deposit);
        uint256 minted = shares;
        uint256 btcOut;
        for (uint256 i = 0; i < 6 && shares > 0; i++) {
            uint256 maxSh = IDoppiRouter(ROUTER).getWithdrawableAmount(actor);
            if (maxSh == 0) break;
            if (maxSh > shares) maxSh = shares;
            (, uint256 bOut) = IDoppiRouter(ROUTER).redeem(maxSh);
            btcOut += bOut;
            shares = IERC20(LP).balanceOf(actor);
        }

        uint256 swapOut;
        uint256 btcBal = IERC20(BTCB).balanceOf(actor);
        if (btcBal > 0) {
            swapOut = IPancakeV3Router(PCS_ROUTER).exactInputSingle(
                IPancakeV3Router.ExactInputSingleParams({
                    tokenIn: BTCB,
                    tokenOut: USDT,
                    fee: 500,
                    recipient: actor,
                    amountIn: btcBal,
                    amountOutMinimum: 0,
                    sqrtPriceLimitX96: 0
                })
            );
        }
        uint256 endBal = IERC20(USDT).balanceOf(actor);
        uint256 profit = endBal > startBal ? endBal - startBal : 0;
        emit BasisRun(actor, deposit, minted, btcOut, swapOut, endBal, profit, dryRun);
    }
}
