// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;

import "forge-std/Script.sol";
import "forge-std/StdCheats.sol";

interface IERC20 {
    function balanceOf(address) external view returns (uint256);
    function totalSupply() external view returns (uint256);
    function decimals() external view returns (uint8);
    function approve(address, uint256) external returns (bool);
    function transfer(address, uint256) external returns (bool);
    function allowance(address, address) external view returns (uint256);
}

interface IUniV2Pair {
    function token0() external view returns (address);
    function token1() external view returns (address);
    function getReserves() external view returns (uint112, uint112, uint32);
    function swap(uint256 amount0Out, uint256 amount1Out, address to, bytes calldata data) external;
}

interface ILifeRedistribution {
    function RFV() external view returns (uint256);
    function swap(uint256 amount) external;
}

/// @notice Life DAO stale RFV redemption harness (Avalanche C-Chain, chain id 43114).
///         Live permissionless drain of residual 0.195145 USDC.e is real and fork-proven,
///         but NO-GO because net is ~$0.15 (below $5) and cross-chain exit is uneconomic.
///         Default `simulate()` is a no-key fork simulation; `run()` requires explicit
///         CONFIRM_BROADCAST=YES and reads PRIVATE_KEY from the environment only.
contract LifeDaoDrain is Script, StdCheats {
    uint256 internal constant PIN_BLOCK = 104005344;
    IERC20 internal constant MIM = IERC20(0x130966628846BFd36ff31a822705796e8cb8C18D);
    IERC20 internal constant LF = IERC20(0x5684a087C739A2e845F4AaAaBf4FBd261edc2bE8);
    IERC20 internal constant USDC = IERC20(0xA7D7079b0FEaD91F3e65f86E8915Cb59c1a4C664);
    IUniV2Pair internal constant PAIR = IUniV2Pair(0xd7cDC2e47aB29a6b651704e39374Bb9857F02e02);
    ILifeRedistribution internal constant REDIST =
        ILifeRedistribution(0x921E40DbFdA4B3C7339f6F7D197e2C021160eC8b);

    struct Plan {
        uint256 usdcBal;
        uint256 rfv;
        uint256 lfOut;
        uint256 mimIn;
    }

    function _plan() internal view returns (Plan memory p) {
        p.usdcBal = USDC.balanceOf(address(REDIST));
        p.rfv = REDIST.RFV();
        require(p.rfv > 0 && p.usdcBal > 0, "nothing to drain / RFV zero");
        uint256 lfMax = (p.usdcBal * 100000) / p.rfv;
        while ((lfMax + 1) * p.rfv / 100000 <= p.usdcBal) lfMax++;
        while (lfMax * p.rfv / 100000 > p.usdcBal) lfMax--;
        p.lfOut = lfMax;
        (uint112 rMim, uint112 rLf,) = PAIR.getReserves();
        require(uint256(rLf) > p.lfOut, "insufficient LF reserve");
        uint256 num = uint256(rMim) * p.lfOut * 1000;
        uint256 den = (uint256(rLf) - p.lfOut) * 997;
        p.mimIn = (num + den - 1) / den;
    }

    function _execute(Plan memory p, address actor) internal {
        MIM.transfer(address(PAIR), p.mimIn);
        PAIR.swap(0, p.lfOut, actor, "");
        LF.approve(address(REDIST), p.lfOut);
        REDIST.swap(p.lfOut);
    }

    /// @notice Default dry-run: fork simulation with cheat-funded test actor. No key.
    function simulate() external {
        require(block.chainid == 43114, "wrong chain");
        Plan memory p = _plan();
        address actor = address(0xA11CE);
        deal(address(MIM), actor, 1e18);
        uint256 mimBefore = MIM.balanceOf(actor);
        uint256 usdcBefore = USDC.balanceOf(actor);

        vm.startPrank(actor);
        _execute(p, actor);
        vm.stopPrank();

        console.log("usdc_redist_balance_base6", p.usdcBal);
        console.log("rfv", p.rfv);
        console.log("lf_out_base9", p.lfOut);
        console.log("mim_in_wei", p.mimIn);
        console.log("mim_spent_wei", mimBefore - MIM.balanceOf(actor));
        console.log("usdc_received_base6", USDC.balanceOf(actor) - usdcBefore);
        console.log("usdc_redist_remaining", USDC.balanceOf(address(REDIST)));
    }

    /// @notice Guarded real broadcast path. Requires CONFIRM_BROADCAST=YES and
    ///         PRIVATE_KEY from env; sends 4 sequential EOA transactions.
    function run() external {
        require(
            keccak256(bytes(vm.envOr("CONFIRM_BROADCAST", string("NO")))) ==
                keccak256(bytes("YES")),
            "Refusing: set CONFIRM_BROADCAST=YES and run with --broadcast"
        );
        require(block.chainid == 43114, "wrong chain");
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address actor = vm.addr(pk);
        Plan memory p = _plan();
        require(MIM.balanceOf(actor) >= p.mimIn, "actor lacks MIM");
        require(USDC.balanceOf(address(REDIST)) >= p.usdcBal, "state changed");

        console.log("actor_avax_balance_wei", actor.balance);
        console.log("usdc_redist_before", p.usdcBal);
        console.log("rfv", p.rfv);
        console.log("lf_out", p.lfOut);
        console.log("mim_in_wei", p.mimIn);

        vm.startBroadcast(pk);
        _execute(p, actor);
        vm.stopBroadcast();

        require(USDC.balanceOf(address(REDIST)) == 0, "redistribution not emptied");
        console.log("usdc_redist_after", USDC.balanceOf(address(REDIST)));
    }
}
