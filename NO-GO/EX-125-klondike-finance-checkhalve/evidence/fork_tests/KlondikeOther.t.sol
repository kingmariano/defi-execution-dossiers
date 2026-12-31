// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
import "forge-std/Test.sol";

interface IERC20 {
    function balanceOf(address) external view returns (uint256);
    function totalSupply() external view returns (uint256);
    function transfer(address,uint256) external returns (bool);
    function approve(address,uint256) external returns (bool);
}
interface IOwned { function owner() external view returns (address); function operator() external view returns (address); }
interface IStabFund { function allAllowedTraders() external view returns (address[] memory); function allAllowedTokens() external view returns (address[] memory); function allAllowedVaults() external view returns (address[] memory); function swapExactTokensForTokens(uint256,uint256,address[] calldata,uint256) external; function approve(address,uint256) external returns (bool); }
interface IDevFund { function withdraw(address,uint256,address,string calldata) external; }
interface IStakingRewards { function stake(uint256) external; function withdraw(uint256) external; function getReward() external; function earned(address) external view returns (uint256); function totalSupply() external view returns (uint256); function recoverERC20(address,uint256) external; function notifyRewardAmount(uint256) external; }
interface IOldPool { function stake(uint256) external; function withdraw(uint256) external; function getReward() external; function earned(address) external view returns (uint256); function totalSupply() external view returns (uint256); }
interface INewBoardroom { function stake(address,uint256) external; function withdraw(address,uint256) external; function claimRewards(address) external; function updateAccruals(address) external; function stakingTokenBalances(address) external view returns (uint256); function stakingTokenSupply() external view returns (uint256); }
interface IOldBoardroom { function stake(uint256) external; function withdraw(uint256) external; function claimReward() external; function earned(address) external view returns (uint256); function balanceOf(address) external view returns (uint256); function totalSupply() external view returns (uint256); }
interface IBondManager { function buyBonds(address,uint256,uint256) external; function sellBonds(address,uint256,uint256) external; function pauseBuyBonds() external view returns (bool); }
interface IEmissions { function makePositiveRebase() external; function positiveRebaseAmount(address) external view returns (uint256); function isInitialized() external view returns (bool); }
interface IMultiSig { function required() external view returns (uint256); function getOwners() external view returns (address[] memory); function transactionCount() external view returns (uint256); }

contract KlondikeOther is Test {
    address constant STABFUND = 0x58285B88951DE1C9a5255DDfdE28A68b30EE7559;
    address constant DEVFUND = 0x3BE908C22D21ab32C5A04CFCa3a9A70d4FEfc098;
    address constant KLONX = 0xbf15797BB5E47F6fB094A4abDB2cfC43F77179Ef;
    address constant KLON = 0xB97D5cF2864FB0D08b34a484FF48d5492B2324A0;
    address constant KBTC = 0xE6C3502997f97F9BDe34CB165fBce191065E068f;
    address constant KBOND = 0xA8c2af8c403704a31F32F0aa70a43e63aFcd54d0;
    address constant KXUSD = 0x43244C686a014C49D3D5B8c4b20b4e3faB0cbDA7;
    address constant WBTC = 0x2260FAC5E5542a773Aa44fBCfeDf7C193bc2C599;
    address constant RENBTC = 0xEB4C2781e4ebA804CE9a9803C67d0893436bB27D;
    address constant DAI = 0x6B175474E89094C44Da98b954EedeAC495271d0F;
    address constant LP_KXUSD_DAI = 0x672C973155c46Fc264c077a41218Ddc397bB7532;
    address constant LP_KLONX_WBTC = 0x69Cda6eDa9986f7fCa8A5dBa06c819B535F4Fc50;
    address constant RPOOL_KXUSD = 0xE301F632E573A3F8bd06fe623E4440560ab08692;
    address constant RPOOL_OLD_REN = 0x4110D9A6b9aB2e388d572237284e74768342E0DA;
    address constant RPOOL_OLD_WBTC = 0xa705C6cD257320cBAEFDB781FB78A50868785De3;
    address constant RPOOL_OLD_KLON = 0xC3503F004aa2cd689803A0D4E6ed07E8949525Fd;
    address constant LIQUID_BOARDROOM = 0xAcbdB82f07B2653137d3A08A22637121422ae747;
    address constant OLD_BOARDROOM = 0x869345629f8393780ac8421DF411ccEa38A5C851;
    address constant BOND_MANAGER = 0xBD75121570B0fa650eE706D53A16B8BD996B103f;
    address constant TOKEN_MANAGER = 0xA8081b99550fA2e6BAba05b806553cB894d51FD8;
    address constant EMISSIONS = 0xcc1269909DE6A0F470B8796497fe071Ee2FBC040;
    address constant MULTISIG = 0x901f9da0bc4B6327a18322717D0f29A34dffECC0;
    address constant TIMELOCK = 0x2C5bA02bB750a24af83105beD28734e0e22933DF;
    address constant WL_LP_KXUSD = 0x8e2c60b7cB25B6eDfDc1cD49A4467565AB88AD88;
    address constant WL_RENBTC = 0xdD417C450B0B85D3420479a04511b74F1958718b;
    address constant WL_WBTC = 0x5Ee5bf7ae06D1Be5997A1A72006FE6C607eC6DE8;
    address constant ATK = address(0xA77AC);
    address constant ACT = address(0xBEEF1);

    function _reverts(address target, bytes memory data) internal {
        (bool ok,) = target.call(data);
        require(!ok, "expected revert");
    }
    function _fund(address token, address whale, address to, uint256 amount) internal {
        vm.prank(whale);
        require(IERC20(token).transfer(to, amount), "fund");
    }

    function test_authority_and_balances() public {
        emit log_named_bytes32("codehash_stabfund", keccak256(STABFUND.code));
        emit log_named_bytes32("codehash_liquid_boardroom", keccak256(LIQUID_BOARDROOM.code));
        emit log_named_bytes32("codehash_rewardpool", keccak256(RPOOL_KXUSD.code));
        emit log_named_bytes32("codehash_bondmgr", keccak256(BOND_MANAGER.code));
        emit log_named_uint("stabfund_traders", IStabFund(STABFUND).allAllowedTraders().length);
        emit log_named_uint("stabfund_tokens", IStabFund(STABFUND).allAllowedTokens().length);
        emit log_named_uint("stabfund_vaults", IStabFund(STABFUND).allAllowedVaults().length);
        assertEq(IOwned(STABFUND).owner(), TIMELOCK);
        assertEq(IOwned(STABFUND).operator(), MULTISIG);
        assertEq(IOwned(LIQUID_BOARDROOM).owner(), TIMELOCK);
        assertEq(IOwned(LIQUID_BOARDROOM).operator(), MULTISIG);
        assertEq(IOwned(RPOOL_KXUSD).owner(), MULTISIG);
        emit log_named_uint("multisig_required", IMultiSig(MULTISIG).required());
        emit log_named_uint("multisig_owners", IMultiSig(MULTISIG).getOwners().length);
        // attacker cannot drive trader/operator/owner functions
        address[] memory path = new address[](2); path[0]=WBTC; path[1]=WBTC;
        _reverts(STABFUND, abi.encodeWithSelector(IStabFund.swapExactTokensForTokens.selector, 1, 0, path, block.timestamp));
        _reverts(STABFUND, abi.encodeWithSelector(IStabFund.approve.selector, WBTC, 1));
        _reverts(DEVFUND, abi.encodeWithSelector(IDevFund.withdraw.selector, WBTC, 1, ATK, "x"));
        _reverts(RPOOL_KXUSD, abi.encodeWithSelector(IStakingRewards.recoverERC20.selector, DAI, 1));
        _reverts(RPOOL_KXUSD, abi.encodeWithSelector(IStakingRewards.notifyRewardAmount.selector, 1));
        _reverts(0xAbD6341fc597031Ba698c481ABEDbA3C9a1aB587, abi.encodeWithSignature("swap(uint256)", 1)); // expired SwapPool
        assertFalse(IBondManager(BOND_MANAGER).pauseBuyBonds());
    }

    function test_old_pools_no_retroactive_reward() public {
        // RenBTC pool: fresh staker after expiry gets zero reward and exact principal back
        address actor = address(0xC0FFEE);
        uint256 amt = 1000; // 1000 sat RenBTC
        _fund(RENBTC, RPOOL_OLD_REN, actor, amt);
        vm.startPrank(actor);
        IERC20(RENBTC).approve(RPOOL_OLD_REN, type(uint256).max);
        uint256 k0 = IERC20(KBTC).balanceOf(actor);
        IOldPool(RPOOL_OLD_REN).stake(amt);
        assertEq(IOldPool(RPOOL_OLD_REN).earned(actor), 0, "fresh staker earned zero");
        IOldPool(RPOOL_OLD_REN).getReward();
        assertEq(IERC20(KBTC).balanceOf(actor), k0, "no retro reward");
        IOldPool(RPOOL_OLD_REN).withdraw(amt);
        vm.stopPrank();
        assertEq(IERC20(RENBTC).balanceOf(actor), amt, "principal returned");

        // WBTC pool
        actor = address(0xC0FFEE2);
        amt = 1000; // sats
        _fund(WBTC, RPOOL_OLD_WBTC, actor, amt);
        vm.startPrank(actor);
        IERC20(WBTC).approve(RPOOL_OLD_WBTC, type(uint256).max);
        k0 = IERC20(KBTC).balanceOf(actor);
        IOldPool(RPOOL_OLD_WBTC).stake(amt);
        assertEq(IOldPool(RPOOL_OLD_WBTC).earned(actor), 0, "fresh WBTC staker earned zero");
        IOldPool(RPOOL_OLD_WBTC).getReward();
        assertEq(IERC20(KBTC).balanceOf(actor), k0, "no WBTC pool retro reward");
        IOldPool(RPOOL_OLD_WBTC).withdraw(amt);
        vm.stopPrank();
        assertEq(IERC20(WBTC).balanceOf(actor), amt, "WBTC principal returned");
    }

    function testFuzz_new_reward_pool_roundtrip(uint256 amount) public {
        amount = bound(amount, 1e12, 1e18);
        address actor = address(0xC0FFEE3);
        _fund(LP_KXUSD_DAI, RPOOL_KXUSD, actor, amount);
        vm.startPrank(actor);
        IERC20(LP_KXUSD_DAI).approve(RPOOL_KXUSD, type(uint256).max);
        uint256 klonx0 = IERC20(KLONX).balanceOf(actor);
        uint256 dai0 = IERC20(DAI).balanceOf(actor);
        IStakingRewards(RPOOL_KXUSD).stake(amount);
        IStakingRewards(RPOOL_KXUSD).getReward();
        IStakingRewards(RPOOL_KXUSD).withdraw(amount);
        vm.stopPrank();
        assertEq(IERC20(LP_KXUSD_DAI).balanceOf(actor), amount, "LP returned");
        assertEq(IERC20(KLONX).balanceOf(actor), klonx0, "no retro KLONX");
        assertEq(IERC20(DAI).balanceOf(actor), dai0, "no DAI gain");
    }

    function test_boardroom_stake_claim_withdraw_no_gain() public {
        address actor = address(0xBEEF1);
        uint256 amt = 1e18;
        _fund(KLONX, MULTISIG, actor, amt);
        vm.startPrank(actor);
        IERC20(KLONX).approve(LIQUID_BOARDROOM, type(uint256).max);
        uint256 kx0 = IERC20(KXUSD).balanceOf(actor);
        uint256 kbtc0 = IERC20(KBTC).balanceOf(actor);
        INewBoardroom(LIQUID_BOARDROOM).stake(actor, amt);
        INewBoardroom(LIQUID_BOARDROOM).claimRewards(actor);
        assertEq(IERC20(KXUSD).balanceOf(actor), kx0, "no KXUSD reward gained");
        assertEq(IERC20(KBTC).balanceOf(actor), kbtc0, "no KBTC reward gained");
        INewBoardroom(LIQUID_BOARDROOM).withdraw(actor, amt);
        vm.stopPrank();
        assertEq(IERC20(KLONX).balanceOf(actor), amt, "KLONX principal returned");
    }

    function test_old_boardroom_no_retro_reward() public {
        address actor = address(0xBEEF2);
        uint256 amt = 1e18;
        // fund KLON from old WBTC-KLON LP staking pool (holds 195k KLON reward tokens)
        _fund(KLON, RPOOL_OLD_KLON, actor, amt);
        vm.startPrank(actor);
        IERC20(KLON).approve(OLD_BOARDROOM, type(uint256).max);
        uint256 kbtc0 = IERC20(KBTC).balanceOf(actor);
        IOldBoardroom(OLD_BOARDROOM).stake(amt);
        vm.roll(block.number + 1); vm.warp(block.timestamp + 12);
        IOldBoardroom(OLD_BOARDROOM).claimReward();
        vm.roll(block.number + 1); vm.warp(block.timestamp + 12);
        assertEq(IERC20(KBTC).balanceOf(actor), kbtc0, "fresh old-boardroom staker no KBTC");
        IOldBoardroom(OLD_BOARDROOM).withdraw(amt);
        vm.roll(block.number + 1);
        vm.stopPrank();
        assertEq(IERC20(KLON).balanceOf(actor), amt, "old boardroom principal returned");
    }

    function testFuzz_bond_manager_no_profit(uint256 amt) public {
        amt = bound(amt, 1e6, 1e15);
        address actor = address(0xBEEF3);
        // fund KBTC from old WBTC/KBTC pool contract's KBTC reward balance via prank (test fixture)
        _fund(KBTC, RPOOL_OLD_WBTC, actor, amt);
        vm.startPrank(actor);
        IERC20(KBTC).approve(TOKEN_MANAGER, type(uint256).max);
        uint256 k0 = IERC20(KBTC).balanceOf(actor);
        uint256 b0 = IERC20(KBOND).balanceOf(actor);
        IBondManager(BOND_MANAGER).buyBonds(KBTC, amt, 0);
        uint256 bonds = IERC20(KBOND).balanceOf(actor) - b0;
        assertGt(bonds, 0, "bonds minted");
        IBondManager(BOND_MANAGER).sellBonds(KBTC, bonds, 0);
        vm.stopPrank();
        assertEq(IERC20(KBTC).balanceOf(actor), k0 - amt, "no KBTC returned; bond manager has zero synthetic");
        assertEq(IERC20(KBTC).balanceOf(BOND_MANAGER), 0, "bond manager synthetic zero");
    }

    function test_emission_public_call_no_mint() public {
        uint256 s0k = IERC20(KBTC).totalSupply();
        uint256 s0x = IERC20(KXUSD).totalSupply();
        emit log_named_uint("preRebaseKBTC", IEmissions(EMISSIONS).positiveRebaseAmount(KBTC));
        emit log_named_uint("preRebaseKXUSD", IEmissions(EMISSIONS).positiveRebaseAmount(KXUSD));
        assertTrue(IEmissions(EMISSIONS).isInitialized());
        vm.prank(ATK);
        (bool ok,) = EMISSIONS.call(abi.encodeWithSelector(IEmissions.makePositiveRebase.selector));
        emit log_named_string("makePositiveRebase_call", ok ? "success" : "reverted");
        // No positive rebase eligibility at pinned block: if call succeeds, supply must not change.
        if (ok) {
            assertEq(IERC20(KBTC).totalSupply(), s0k, "no KBTC minted");
            assertEq(IERC20(KXUSD).totalSupply(), s0x, "no KXUSD minted");
        }
    }
}
