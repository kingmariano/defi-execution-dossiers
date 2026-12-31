// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface Vm {
    function createSelectFork(string calldata urlOrAlias, uint256 blockNumber) external returns (uint256);
    function prank(address) external;
}
interface IERC20 {
    function balanceOf(address) external view returns (uint256);
}
interface IVault {
    function totalSupply() external view returns (uint256);
    function totalAssets() external view returns (uint256);
    function convertToAssets(uint256) external view returns (uint256);
    function getCurrentEpoch() external view returns (uint256);
    function performanceFee() external view returns (uint256);
    function exitCost() external view returns (uint256);
    function entryCost() external view returns (uint256);
    function feeRecipient() external view returns (address);
    function getKeepers() external view returns (address[] memory);
    function balanceOf(address) external view returns (uint256);
    function getUserPerformanceData(address) external view returns (uint256,uint256,uint256);
    function roundData(uint256) external view returns (uint256,uint256,uint256,uint256,uint256,bool,uint256,uint256,uint256);
    function requestRedeem(uint256 shares, address controller, address owner) external returns (uint256);
    function requestDeposit(uint256 assets, address controller, address owner) external returns (uint256);
    function pendingRedeemRequest(uint256 requestId, address controller) external view returns (uint256);
    function claimableRedeemRequest(uint256 requestId, address controller) external view returns (uint256);
    function onRoundSettled(uint256 epoch) external;
    function getEpochRedeemUsers(uint256) external view returns (address[] memory);
    function getEpochDepositUsers(uint256) external view returns (address[] memory);
    function paused() external view returns (bool);
    function strategy() external view returns (address);
    function baseVolContract() external view returns (address);
}
interface IStrategy {
    function getWithdrawableBaseVolAssets() external view returns (uint256);
    function getMorphoAssets() external view returns (uint256);
    function totalAssetsUnderManagement() external view returns (uint256);
    function withdrawAllStrategyAssetsForSettlement() external;
}
interface IClearingHouse {
    function userBalances(address) external view returns (uint256);
}

contract BaseVolLiveTest {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    uint256 constant PIN = 73544000;
    address constant VAULT = 0x82b394c5d4eaC1b9755Eb33bF70AD6D08B2d59f4;
    address constant USDC = 0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913;
    address constant HOLDER = 0x2Dd22Fe17994341a2021442B293CF3bEc2b7C12a;
    address constant LARGEST = 0xfc48F475E7296c9e645311B85F8F2bcb64BD8fbd;
    address constant FRESH = 0xF2e5c0De00000000000000000000000000000001;
    address constant KEEPER = 0x38B3Ed1018AEf0590D0fBf54a2fe3C2c78F99e5a;
    address constant FEE = 0x842Bc448bE0B6846D9bFC90b91Be22630eD545F0;
    address constant STRATEGY = 0x0033AC4970eE02a5085Cfe4801cB28438b9F8735;
    address constant CH = 0xa57c9bD31d58b487A2934A4b74C00BA7Ae89646C;
    address constant BVM = 0xe912575a6d93ed0cEc00f8966B6F8366e603CdB8;

    event log_named_uint(string key, uint256 val);
    event log_named_address(string key, address val);
    event log_named_string(string key, string val);

    function setUp() public {
        vm.createSelectFork("https://base-rpc.publicnode.com", PIN);
    }

    function test_live_pinned_state() public {
        require(block.number == PIN, "block mismatch");
        require(VAULT.codehash == 0x8de949b3e3ec176202b419bb2191e5a49c7f6267725c1a55dd8381681fe7a0ad, "vault codehash");
        require(IVault(VAULT).getCurrentEpoch() == 538, "epoch");
        require(IVault(VAULT).totalSupply() == 16_754_000_892, "supply");
        require(IVault(VAULT).totalAssets() == 18_819_760_401, "assets");
        require(IVault(VAULT).convertToAssets(1_000_000) == 1_123_299, "price");
        require(IVault(VAULT).performanceFee() == 0.2e18, "perfFee");
        require(IVault(VAULT).exitCost() == 1_000_000, "exitCost");
        require(IVault(VAULT).paused() == false, "paused");
        (,,,,uint256 sp, bool isSet538,,,) = IVault(VAULT).roundData(538);
        require(sp == 0 && !isSet538, "epoch 538 unexpectedly settled");
        (,,,,, bool settled359, uint256 ts359,,) = IVault(VAULT).roundData(359);
        require(settled359 == true && ts359 == 1_782_460_873, "epoch 359 state");
        emit log_named_uint("block", block.number);
        emit log_named_uint("epoch", IVault(VAULT).getCurrentEpoch());
        emit log_named_uint("totalSupply", IVault(VAULT).totalSupply());
        emit log_named_uint("totalAssets", IVault(VAULT).totalAssets());
        emit log_named_uint("convertToAssets_1e6", IVault(VAULT).convertToAssets(1_000_000));
        emit log_named_uint("last_settled_epoch", 359);
        emit log_named_uint("last_settled_timestamp", ts359);
        emit log_named_uint("roundData538_sharePrice", sp);
        emit log_named_uint("roundData538_isSettled", isSet538 ? 1 : 0);
        emit log_named_uint("holder_shares", IVault(VAULT).balanceOf(HOLDER));
        (uint256 hwaep,,) = IVault(VAULT).getUserPerformanceData(HOLDER);
        emit log_named_uint("holder_waep", hwaep);
        emit log_named_uint("largest_shares", IVault(VAULT).balanceOf(LARGEST));
        (uint256 lwaep,,) = IVault(VAULT).getUserPerformanceData(LARGEST);
        emit log_named_uint("largest_waep", lwaep);
        emit log_named_uint("ch_usdc_balance", IERC20(USDC).balanceOf(CH));
        emit log_named_uint("strategy_withdrawable_basevol", IStrategy(STRATEGY).getWithdrawableBaseVolAssets());
        emit log_named_uint("ch_userBalance_bvm", IClearingHouse(CH).userBalances(BVM));
        emit log_named_uint("strategy_morpho_assets", IStrategy(STRATEGY).getMorphoAssets());
        emit log_named_uint("vault_usdc_idle", IERC20(USDC).balanceOf(VAULT));
    }

    function test_requestRedeem_fresh_controller_stuck() public {
        require(IVault(VAULT).balanceOf(HOLDER) == 1_000_000_000, "holder shares");
        vm.prank(HOLDER);
        uint256 reqId = IVault(VAULT).requestRedeem(1_000_000_000, FRESH, HOLDER);
        require(reqId == 538, "request epoch");
        require(IVault(VAULT).balanceOf(HOLDER) == 0, "shares not burned");
        require(IVault(VAULT).pendingRedeemRequest(538, FRESH) == 1_000_000_000, "pending fresh");
        require(IVault(VAULT).claimableRedeemRequest(538, FRESH) == 0, "claimable fresh should be 0 (unsettled)");
        (uint256 waep, uint256 totShares,) = IVault(VAULT).getUserPerformanceData(FRESH);
        require(waep == 0 && totShares == 0, "fresh perf unchanged");
        (,,uint256 reqShares,,,,,,) = IVault(VAULT).roundData(538);
        require(reqShares == 1_000_000_000, "round redeem shares");
        address[] memory users = IVault(VAULT).getEpochRedeemUsers(538);
        require(users.length == 1 && users[0] == FRESH, "epoch redeem user");
        emit log_named_uint("request_id_epoch", reqId);
        emit log_named_uint("pending_fresh_shares", IVault(VAULT).pendingRedeemRequest(538, FRESH));
        emit log_named_uint("claimable_fresh_assets", IVault(VAULT).claimableRedeemRequest(538, FRESH));
        emit log_named_uint("fresh_waep", waep);
        emit log_named_uint("fresh_usdc_balance", IERC20(USDC).balanceOf(FRESH));
        emit log_named_uint("fee_recipient_usdc", IERC20(USDC).balanceOf(FEE));
    }

    function test_negative_controls_settlement_frozen() public {
        require(IVault(VAULT).getEpochRedeemUsers(538).length == 0, "precondition");
        // Control 1: non-keeper cannot settle
        (bool ok1, bytes memory ret1) = VAULT.call(abi.encodeWithSelector(IVault.onRoundSettled.selector, 538));
        require(!ok1, "non-keeper settlement succeeded");
        emit log_named_string("non_keeper_settle_revert", _reason(ret1));
        // Control 2: even the authorized keeper cannot settle; strategy withdrawal fails
        vm.prank(KEEPER);
        (bool ok2, bytes memory ret2) = VAULT.call(abi.encodeWithSelector(IVault.onRoundSettled.selector, 538));
        require(!ok2, "keeper settlement unexpectedly succeeded");
        emit log_named_string("keeper_settle_revert", _reason(ret2));
        // Control 3: direct strategy settlement call from vault also fails
        vm.prank(VAULT);
        (bool ok3, bytes memory ret3) = STRATEGY.call(abi.encodeWithSelector(IStrategy.withdrawAllStrategyAssetsForSettlement.selector));
        require(!ok3, "strategy settlement unexpectedly succeeded");
        emit log_named_string("strategy_withdraw_revert", _reason(ret3));
        // Solvency check: ClearingHouse holds less USDC than strategy's recorded claim
        uint256 chBal = IERC20(USDC).balanceOf(CH);
        uint256 claim = IClearingHouse(CH).userBalances(BVM);
        require(chBal < claim, "CH appears solvent");
        emit log_named_uint("ch_usdc_balance", chBal);
        emit log_named_uint("ch_bvm_claim", claim);
        emit log_named_uint("shortfall_usdc_units", claim - chBal);
    }

    function _reason(bytes memory data) internal pure returns (string memory) {
        if (data.length < 68) return "raw-revert";
        bytes memory sliced = new bytes(data.length - 4);
        for (uint256 i = 4; i < data.length; i++) sliced[i - 4] = data[i];
        return abi.decode(sliced, (string));
    }
}
