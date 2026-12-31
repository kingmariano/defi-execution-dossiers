// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.16;
import "forge-std/Test.sol";
import {IERC20} from "forge-std/interfaces/IERC20.sol";

interface ISet {
    function asset() external view returns (address);
    function setState() external view returns (uint8);
    function owner() external view returns (address);
    function totalSupply() external view returns (uint256);
    function completeRedeem(uint64 id) external;
    function markets(uint256) external view returns (address ptoken,address trigger,address costModel,address dripDecayModel,uint16 weight,uint16 purchaseFeeReserveFactor,uint16 saleFeeReserveFactor,uint8 state,uint256 activeProtection,uint256 lastDecayRate,uint256 lastDripRate,uint256 purchasesFeePool,uint256 lastDecayTime);
}

interface IUMATrigger {
    function bondAmount() external view returns (uint256);
    function proposalDisputeWindow() external view returns (uint256);
    function state() external view returns (uint8);
}

interface IAavePool {
    function flashLoanSimple(address receiverAddress, address asset, uint256 amount, bytes calldata params, uint16 referralCode) external;
    function FLASHLOAN_PREMIUM_TOTAL() external view returns (uint128);
}

contract AaveBorrower {
    address constant POOL = 0x794a61358D6845594F94dc1DB02A252b5b4814aD;
    function executeOperation(address asset, uint256 amount, uint256 premium, address, bytes calldata) external returns (bool) {
        require(msg.sender == POOL, "only pool");
        IERC20(asset).approve(POOL, amount + premium);
        emit log_named_uint("aave_flashloan_premium_paid", premium);
        return true;
    }
    event log_named_uint(string key, uint256 val);
}

contract CozyFreshPinTest is Test {
    address constant ATTACKER = address(0xA11CE);
    address constant USDC = 0x7F5c764cBc14f9669B88837ca1490cCa17c31607;
    address constant STATA = 0x41B75372F734ee9b7792ca5576a40E008C91A098;
    address constant ROUTER = 0x562460D8cFB40Ada3eA91d8Cf98eAF25D53d53D8;
    address constant CONNECTOR = 0xEABD74ee7399b38d63069039BbD9F1c2fcC8EB88;
    address constant AAVE_POOL = 0x794a61358D6845594F94dc1DB02A252b5b4814aD;
    address constant BALANCER_VAULT = 0xBA12222222228d8Ba445958a75a0704d566BF2C8;
    address constant UNI_V3_500_POOL = 0x85149247691df622eaF1a8Bd0CaFd40BC45154a9;
    address constant AAVE_USDCE_ATOKEN = 0x625E7708f30cA75bfd92586e17077590C60eb4cD;
    address constant UMA_TRIGGER = 0xeB6613FAC35fED17c276e3FE45D67Da67685f1eF;

    address[12] sets = [
        0xC1B6eC68CB40459Ae1521b403d6f546f0a37914c,
        0xBf3Ca4418370e3a3E2C6960e7e7297f500ac3E41,
        0x09947441e3F379Ed98cDEdE84c6E38D77Bb73c84,
        0x4dA7b2d5c4F8533E2d246A613490A4726860aDeC,
        0xBBf3a80c2ec900d877c13302f4407df08AeFfd28,
        0xFE5a43AFa45EE3E56542635712d7f09cf62Da278,
        0xEaf064dD483f878249F893c2F0Cdc590ef8d19d8,
        0x426713c9E9522Bd840b8506BC14a3fE761A5fBd8,
        0xfB8b6E5b35b70324701adE10dafbdEFb8D0EB276,
        0xCd1889f7DeB404D489678fB9C243B41Ca1321d40,
        0x1a684C688AcA00944B22B9380219c7bBbC3B7fB9,
        0x17705474203F7ff7ba8a940c433AB43D1F58E249
    ];

    function setUp() public {
        vm.createSelectFork(vm.envString("OP_RPC"), 161275521);
        vm.label(ATTACKER, "Attacker");
    }

    function test_freshPin_allSetsPausedAndNoConnectorRedemption() public {
        uint256 paused;
        uint256 pendingCount;
        uint256 connectorCount;
        for (uint i = 0; i < 12; i++) {
            ISet s = ISet(sets[i]);
            if (s.setState() == 1) paused++;
            // deposit/purchase must revert with SetPaused selector 0xbaf3f0f7
            (bool ok1, bytes memory ret1) = sets[i].call(abi.encodeWithSignature("deposit(uint256,address)", uint256(1e6), ATTACKER));
            assertFalse(ok1, "deposit must revert while paused");
            bytes4 sel1;
            assembly { sel1 := mload(add(ret1, 32)) }
            assertEq(sel1, bytes4(0xbaf3f0f7), "deposit revert selector");
            (bool ok2, bytes memory ret2) = sets[i].call(abi.encodeWithSignature("purchase(uint16,uint256,address)", uint16(0), uint256(1e6), ATTACKER));
            assertFalse(ok2, "purchase must revert while paused");
            bytes4 sel2;
            assembly { sel2 := mload(add(ret2, 32)) }
            assertEq(sel2, bytes4(0xbaf3f0f7), "purchase revert selector");
        }
        // Pending redemption scan via corrected getter redemptions(uint256) returning a static 8-word struct.
        // Full 12-set x 400-id scan is in evidence/pending_redemptions_pin.json; here scan main set only.
        for (uint64 id = 0; id < 120; id++) {
            (bool ok, bytes memory ret) = sets[11].staticcall(abi.encodeWithSignature("redemptions(uint256)", id));
            if (!ok || ret.length < 8 * 32) continue;
            // Deployed getter returns a static 8-word struct (not ABI dynamic bytes): word[0]=timestamp, word[3]=owner, word[4]=receiver.
            uint256 firstWord;
            assembly { firstWord := mload(add(ret, 32)) }
            if (firstWord == 0) continue;
            pendingCount++;
            uint256 receiverWord;
            assembly { receiverWord := mload(add(ret, add(32, mul(4, 32)))) }
            if (address(uint160(receiverWord)) == CONNECTOR) connectorCount++;
        }
        emit log_named_uint("sets_paused", paused);
        emit log_named_uint("pending_redemptions_main_set_ids_0_119", pendingCount);
        emit log_named_uint("connector_receiver_pending", connectorCount);
        assertEq(paused, 12, "all 12 sets must be PAUSED");
        assertEq(connectorCount, 0, "no pending redemption may have receiver==connector");
    }

    function test_freshPin_completeRedeemPaysOwnerAndRouterPaysAttackerZero() public {
        ISet mainSet = ISet(sets[11]);
        address victim = 0x321e3397b783ac9fE5326aB5f05F3070497D831F; // pending id 11 owner==receiver EOA
        uint256 attackerBefore = IERC20(USDC).balanceOf(ATTACKER);
        uint256 victimBefore = IERC20(USDC).balanceOf(victim);
        vm.prank(ATTACKER);
        mainSet.completeRedeem(11);
        emit log_named_uint("victim USDC delta", IERC20(USDC).balanceOf(victim) - victimBefore);
        emit log_named_uint("attacker USDC delta direct", IERC20(USDC).balanceOf(ATTACKER) - attackerBefore);
        assertGt(IERC20(USDC).balanceOf(victim) - victimBefore, 0, "stored owner receives payout");
        assertEq(IERC20(USDC).balanceOf(ATTACKER), attackerBefore, "caller receives zero");
        // Router path on id 18 (owner==receiver EOA, not connector) must pay attacker 0
        bytes[] memory calls = new bytes[](2);
        calls[0] = abi.encodeWithSignature("completeWithdraw(address,uint64)", address(mainSet), uint64(18));
        calls[1] = abi.encodeWithSignature("unwrapWrappedAssetViaConnectorForWithdraw(address,address)", CONNECTOR, ATTACKER);
        vm.prank(ATTACKER);
        (bool ok, bytes memory ret) = ROUTER.call(abi.encodeWithSignature("aggregate(bytes[])", calls));
        emit log_named_string("router aggregate ok?", ok ? "YES" : "NO");
        if (!ok) emit log_named_bytes("router revert", ret);
        emit log_named_uint("attacker USDC delta after router", IERC20(USDC).balanceOf(ATTACKER) - attackerBefore);
        assertEq(IERC20(USDC).balanceOf(ATTACKER), attackerBefore, "router path pays attacker zero");
    }

    function test_freshPin_flashloanProvidersAndAaveFlashloanWorks() public {
        uint256 aaveLiq = IERC20(USDC).balanceOf(AAVE_USDCE_ATOKEN);
        uint256 balLiq = IERC20(USDC).balanceOf(BALANCER_VAULT);
        uint256 uniLiq = IERC20(USDC).balanceOf(UNI_V3_500_POOL);
        emit log_named_uint("aave_usdce_available", aaveLiq);
        emit log_named_uint("balancer_usdce", balLiq);
        emit log_named_uint("uniswap_v3_500_usdce", uniLiq);
        assertGt(aaveLiq, 500_000e6, "Aave V3 USDC.e liquidity");
        assertGt(balLiq, 4_000e6, "Balancer Vault USDC.e liquidity");
        assertGt(uniLiq, 30_000e6, "Uniswap V3 0.05% pool USDC.e liquidity");
        // Minimal atomic flashloan proof: borrow 1,000 USDC.e, pay 0.05% (0.5 USDC) premium, repay in same tx.
        AaveBorrower borrower = new AaveBorrower();
        deal(USDC, address(borrower), 1e6); // 1 USDC pre-funded fee dust
        uint256 beforeBal = IERC20(USDC).balanceOf(address(borrower));
        IAavePool(AAVE_POOL).flashLoanSimple(address(borrower), USDC, 1_000e6, "", 0);
        uint256 afterBal = IERC20(USDC).balanceOf(address(borrower));
        emit log_named_uint("borrower balance before", beforeBal);
        emit log_named_uint("borrower balance after repay", afterBal);
        assertLt(afterBal, beforeBal, "premium paid from seed");
        assertGt(beforeBal - afterBal, 0, "premium charged");
        emit log_named_uint("flashloan_premium_bps", IAavePool(AAVE_POOL).FLASHLOAN_PREMIUM_TOTAL());
        // UMA path is non-atomic: 5-day dispute window and 500 USDC bond per proposal.
        emit log_named_uint("uma_bond_usdc6", IUMATrigger(UMA_TRIGGER).bondAmount());
        emit log_named_uint("uma_proposal_dispute_window_s", IUMATrigger(UMA_TRIGGER).proposalDisputeWindow());
        assertEq(IUMATrigger(UMA_TRIGGER).proposalDisputeWindow(), 432000, "5-day liveness");
        assertEq(IUMATrigger(UMA_TRIGGER).bondAmount(), 500e6, "500 USDC bond");
    }
}
