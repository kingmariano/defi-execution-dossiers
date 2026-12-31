// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.23;

import "forge-std/Script.sol";

interface IERC20L {
    function balanceOf(address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
}
interface IVaultL {
    function underlying() external view returns (address);
    function deposit(uint256) external returns (uint256);
    function withdraw(uint256) external returns (uint256);
    function reinvest() external;
    function totalBalance() external view returns (uint256);
    function exchangeRate() external view returns (uint256);
    function WITHDRAW_FEE() external view returns (uint256);
    function pendingReward() external view returns (uint256);
}
interface IGaugeL { function earned(address) external view returns (uint256); }

/// @notice Guarded EOA sequence for Flock Manager JIT reward capture.
/// Reads PRIVATE_KEY, RPC_URL (forge --rpc-url) and AMOUNT from env.
/// Runs as three EOA txs (approve+deposit, reinvest, withdraw) because reinvest()
/// requires msg.sender == tx.origin. Dry-run by default in run.sh; submission needs CONFIRM_BROADCAST=YES.
contract ReinvestScript is Script {
    event log_named_uint(string key, uint256 val);
    event log_named_address(string key, address val);
    address constant UP_WETH = 0x46a22e09662b952f952B4896281C6f1d28349c8D;
    address constant WETH_RVH = 0xE599C891839804292Ed2776cCB7a6335F91bc459;
    address constant UP_USDG = 0x3Ba2E57660eF84C8431b374D3684d2510F897AC0;
    address constant GIGA_VAULT = 0x8f3EA5D1333971F38026E04747D985748385F645;
    address constant GIGA_CHEF = 0xCA4E6055811264C185c7b3851f775Aa0933CD8d9;
    address constant UP_GAUGE = 0x57101f7d45B6Acf5F9f01380110a54155a469E98;
    address constant RVH_GAUGE = 0xF0A1cD33e5245b4F894D9C2F5dA9C84baBDaB0dd;
    address constant USDG_GAUGE = 0xD36E2005469581C698b94140191FeB62a200FC76;

    function run() external {
        require(block.chainid == 4663, "WRONG_CHAIN: expected Robinhood Chain 4663");
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address sender = vm.addr(pk);
        address vault = vm.envOr("VAULT", UP_WETH);
        uint256 amount = vm.envUint("AMOUNT");

        require(amount > 0, "AMOUNT must be > 0");
        require(vault.code.length > 0, "VAULT has no code");
        require(vault == UP_WETH || vault == WETH_RVH || vault == UP_USDG || vault == GIGA_VAULT, "UNSUPPORTED_VAULT");
        require(vault.codehash == 0x64b0af8e09b84dfde37f989c39ce687a3dc8b54d34791d737e8c67548f68671a || vault.codehash == 0x39170a5a084abf8e676ef189242bc8b2f22f7207d7e529ac4fb901f434ed3be1, "VAULT_CODE_MISMATCH");
        require(IVaultL(vault).WITHDRAW_FEE() == 0, "ABORT: WITHDRAW_FEE != 0");
        address lp = IVaultL(vault).underlying();
        require(IERC20L(lp).balanceOf(sender) >= amount, "ABORT: insufficient LP balance for AMOUNT");

        uint256 pending;
        if (vault == GIGA_VAULT) {
            pending = IVaultL(vault).pendingReward();
        } else {
            address gauge = vault == UP_WETH ? UP_GAUGE : vault == WETH_RVH ? RVH_GAUGE : USDG_GAUGE;
            pending = IGaugeL(gauge).earned(vault);
        }
        require(pending > 0, "ABORT: no pending rewards");

        emit log_named_uint("chainid", block.chainid);
        emit log_named_address("sender", sender);
        emit log_named_address("vault", vault);
        emit log_named_uint("amount_lp", amount);
        emit log_named_uint("pending_raw", pending);
        emit log_named_uint("vault_totalBalance", IVaultL(vault).totalBalance());
        emit log_named_uint("vault_exchangeRate", IVaultL(vault).exchangeRate());

        vm.startBroadcast(pk);
        IERC20L(lp).approve(vault, type(uint256).max);
        uint256 shares = IVaultL(vault).deposit(amount);
        IVaultL(vault).reinvest();
        uint256 out = IVaultL(vault).withdraw(shares);
        vm.stopBroadcast();

        emit log_named_uint("shares_minted", shares);
        emit log_named_uint("withdrawn_lp", out);
        emit log_named_uint("lp_balance_after", IERC20L(lp).balanceOf(sender));
    }
}
