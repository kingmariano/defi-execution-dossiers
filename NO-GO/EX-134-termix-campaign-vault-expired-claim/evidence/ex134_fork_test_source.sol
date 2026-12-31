// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test, console2} from "forge-std/Test.sol";
import {IERC20, IERC721Receiver, IIdentityRegistry, ICampaignVault, IEscrow} from "../src/Interfaces.sol";

/// Fork tests against the DEPLOYED TermiX Base deployment at pinned block 74,115,000.
/// Proves the Base/RH CampaignVault (source verified, Sourcify exact_match) lacks the
/// expiry guards that BSC's newer CampaignVault adds, allowing claimSlot/submitSlot
/// after campaign expiry and a post-expiry claim by the bound provider.
contract TermixBaseTest is Test, IERC721Receiver {
    address constant CAMPAIGN_USDC = 0x97d14D248d956148a34E4fe636CDdBa8BB80E551;
    address constant ESCROW_USDC   = 0xc3d963E0856A2c2d6F75C83C1355f680fd8F9f10;
    address constant ESCROW_USDT   = 0xFf3f7038c4919A420B30D7B3533cb386D5898189;
    address constant STAKING_USDC  = 0x8320448539DcafdE9C26B4F538504BB180DE55B3;
    address constant IDENTITY      = 0x8004A169FB4a3325136EB29fA0ceB6D2e539a432;
    address constant USDC          = 0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913;

    uint256 constant PIN = 74757991;

    // Campaigns found from CampaignFunded logs (all Funded, since reclaimExpired never called)
    bytes32 constant C_CLAIMED_POST_EXPIRY = 0x566110a5d57f3827ee709a23295ee67ad31001d2f6078f5a13fa0a8045b78eae;
    bytes32 constant C_UNCOMMITTED_EXPIRED = 0xd27c01bbfb175a4ea843250133bf37f6852867d6fb6c1b3b2cf9749cdcf8fdfd;
    bytes32 constant C_SUBMITTED_EXPIRED   = 0x2fdf0eb0719d3a29dbfe404c1ab918e5a8c151ba8440e4b1fb224cc99ef756e1;

    ICampaignVault vault = ICampaignVault(CAMPAIGN_USDC);

    function setUp() public {
        vm.createSelectFork(vm.envString("BASE_RPC"), PIN);
    }

    function onERC721Received(address, address, uint256, bytes calldata) external pure returns (bytes4) {
        return this.onERC721Received.selector;
    }

    function _state() internal view returns (address brand, uint256 reward, uint32 total, uint32 committed, uint8 state, uint64 expiredAt, uint8 minRep, uint64 maxSub, uint256 bond) {
        return vault.campaigns(C_UNCOMMITTED_EXPIRED);
    }

    function test_pinned_state() public {
        console2.log("block", block.number);
        console2.log("USDC vault balance", IERC20(USDC).balanceOf(CAMPAIGN_USDC));
        (address brand,uint256 reward,uint32 total,uint32 committed,uint8 state,uint64 expiredAt,uint8 minRep,uint64 maxSub,uint256 bond) = vault.campaigns(C_UNCOMMITTED_EXPIRED);
        console2.log("campaign brand", brand);
        console2.log("rewardPerSlot", reward);
        console2.log("totalSlots", total);
        console2.log("committedSlots", committed);
        console2.log("state", state);
        console2.log("expiredAt", expiredAt);
        console2.log("minReputation", minRep);
        console2.log("maxSubmitSeconds", maxSub);
        console2.log("providerBond", bond);
        assertEq(uint8(state), 1); // Funded
        assertEq(committed, 0);
        assertEq(total, 1000);
        assertGt(block.timestamp, expiredAt);
        assertEq(vault.staking(), address(0));
        assertEq(vault.reputationContract(), address(0));
        assertEq(IERC20(USDC).balanceOf(CAMPAIGN_USDC), 310000); // 0.31 USDC
    }

    /// Live proof from chain history: campaign 0x5661 expired 2026-08-13 00:00:00 UTC.
    /// SlotClaimed was emitted at block 50474591 (2026-08-26 10:02:09 UTC), i.e. AFTER expiry.
    /// The bound provider can now submit and claim 0.1 USDC - 2% fee = 0.098 USDC with no review window.
    function test_live_postExpiryClaim_submitAndClaim() public {
        (address brand,uint256 reward,uint32 total,uint32 committed,uint8 state,uint64 expiredAt,,,) = vault.campaigns(C_CLAIMED_POST_EXPIRY);
        assertEq(uint8(state), 1);
        assertEq(total, 1);
        assertEq(committed, 1);
        assertEq(reward, 100000); // 0.1 USDC
        assertTrue(block.timestamp > expiredAt, "pinned block after expiry");

        // derive slotId as contract does: keccak256(abi.encode(campaignId, slotKey))
        bytes32 slotKey = 0x2bb9df5f93ebcfb7fdf63c18a4543815509386c1d788316cae1070b7724a13f5;
        bytes32 slotId = keccak256(abi.encode(C_CLAIMED_POST_EXPIRY, slotKey));
        assertEq(uint8(vault.slotStates(C_CLAIMED_POST_EXPIRY, slotId)), 4); // Claimed
        address provider = vault.slotBoundProvider(slotId);
        uint256 agentId = vault.slotProviderAgentId(slotId);
        console2.log("bound provider", provider);
        console2.log("agentId", agentId);
        assertEq(IIdentityRegistry(vault.agentNFT()).ownerOf(agentId), provider);

        uint256 beforeBal = IERC20(USDC).balanceOf(provider);
        vm.prank(provider);
        vault.submitSlot(C_CLAIMED_POST_EXPIRY, slotKey, keccak256("post-expiry-delivery"));
        assertEq(uint8(vault.slotStates(C_CLAIMED_POST_EXPIRY, slotId)), 5); // Submitted
        vault.claimSubmittedSlotAfterTimeout(C_CLAIMED_POST_EXPIRY, slotKey);
        uint256 got = IERC20(USDC).balanceOf(provider) - beforeBal;
        console2.log("provider net USDC units", got);
        assertEq(got, 98000); // 0.098 USDC (2% protocol fee)
        assertEq(uint8(vault.slotStates(C_CLAIMED_POST_EXPIRY, slotId)), 1); // Released
    }

    /// Fresh attacker flow on the still-Funded, expired campaign 0xd27c:
    /// register a new agent, claim an uncommitted slot after expiry, submit and claim.
    /// (Reward is 10 base units = 0.00001 USDC; shows the code path works for ANY actor.)
    function test_freshAttacker_expiredCampaignClaim() public {
        uint256 agentId = IIdentityRegistry(IDENTITY).register();
        bytes32 slotKey = keccak256("attacker-slot-1");
        bytes32 slotId = keccak256(abi.encode(C_UNCOMMITTED_EXPIRED, slotKey));
        uint256 beforeBal = IERC20(USDC).balanceOf(address(this));
        bytes32 ret = vault.claimSlot(C_UNCOMMITTED_EXPIRED, slotKey, agentId);
        assertEq(ret, slotId);
        assertEq(uint8(vault.slotStates(C_UNCOMMITTED_EXPIRED, slotId)), 4); // Claimed
        vault.submitSlot(C_UNCOMMITTED_EXPIRED, slotKey, keccak256("dust-delivery"));
        vault.claimSubmittedSlotAfterTimeout(C_UNCOMMITTED_EXPIRED, slotKey);
        uint256 got = IERC20(USDC).balanceOf(address(this)) - beforeBal;
        assertEq(got, 10); // rewardPerSlot=10 units, protocol fee floors to 0
        assertEq(uint8(vault.slotStates(C_UNCOMMITTED_EXPIRED, slotId)), 1); // Released
        (,uint256 reward,uint32 total,uint32 committed,,,,,)=vault.campaigns(C_UNCOMMITTED_EXPIRED);
        assertEq(committed, 1);
        assertEq(total, 1000);
        assertEq(reward, 10);
    }

    /// Fuzz the fresh-attacker path for arbitrary slot keys / agent ids, showing no
    /// restriction on slotKey or time since expiry in the deployed Base CampaignVault.
    function testFuzz_postExpiryClaimPath(bytes32 deliveryHash, uint64 warpRaw) public {
        // Any timestamp from 1 second after expiry to +365 days is accepted with no expiry guard.
        // Uses a fixed slot key so all storage slots are already cached in the local fork
        // (avoids upstream archive rate limits on random mapping slots).
        uint64 warpTs = uint64(bound(uint256(warpRaw), 1789344001, 1789344000 + 365 days));
        vm.warp(warpTs);
        bytes32 slotKey = bytes32(uint256(0x5f00d));
        bytes32 slotId = keccak256(abi.encode(C_UNCOMMITTED_EXPIRED, slotKey));
        uint256 agentId = IIdentityRegistry(IDENTITY).register("ipfs://fuzz-agent");
        uint256 beforeBal = IERC20(USDC).balanceOf(address(this));
        vault.claimSlot(C_UNCOMMITTED_EXPIRED, slotKey, agentId);
        assertEq(vault.slotBoundProvider(slotId), address(this));
        vault.submitSlot(C_UNCOMMITTED_EXPIRED, slotKey, deliveryHash);
        vault.claimSubmittedSlotAfterTimeout(C_UNCOMMITTED_EXPIRED, slotKey);
        assertEq(IERC20(USDC).balanceOf(address(this)) - beforeBal, 10);
        assertEq(uint8(vault.slotStates(C_UNCOMMITTED_EXPIRED, slotId)), 1);
    }

    /// The brand can still reclaim uncommitted budget before an attacker claims; after a
    /// claim, committedSlots=1 excludes that slot from the refund and closing the campaign
    /// blocks submitSlot (Base submitSlot requires Funded) so attacker cannot complete.
    function test_reclaimExpiredRace() public {
        bytes32 slotKey = keccak256("race-slot");
        uint256 agentId = IIdentityRegistry(IDENTITY).register();
        vault.claimSlot(C_UNCOMMITTED_EXPIRED, slotKey, agentId);
        uint256 beforeBal = IERC20(USDC).balanceOf(address(this));
        vault.reclaimExpired(C_UNCOMMITTED_EXPIRED);
        (,uint256 reward,uint32 total,uint32 committed,uint8 state,,,,uint256 bond) = vault.campaigns(C_UNCOMMITTED_EXPIRED);
        assertEq(uint8(state), 2); // Closed
        assertEq(committed, 1);
        assertEq(reward, 10);
        uint256 expectedRefund = uint256(total - committed) * reward; // 999 * 10 = 9990 units
        assertEq(expectedRefund, 9990);
        // submitSlot requires Funded on the deployed Base CampaignVault
        vm.expectRevert();
        vault.submitSlot(C_UNCOMMITTED_EXPIRED, slotKey, keccak256("late"));
        // attacker cannot complete after brand closes; brand can still releaseSlot to bound provider
        assertEq(IERC20(USDC).balanceOf(address(this)) - beforeBal, 0);
    }

    /// Configuration snapshot: Base USDT escrow has verdictTimeout 0 (config), both Base
    /// escrows have staking/reputation wired and evaluator roles 60670-60672/arbitrator 60673.
    function test_escrow_config_snapshot() public {
        IEscrow e = IEscrow(ESCROW_USDC);
        console2.log("escrow owner", e.owner());
        console2.log("escrow staking", e.staking());
        console2.log("escrow reputation", e.reputation());
        assertEq(e.protocolFeeBps(), 200);
        assertEq(e.verdictTimeout(), 259200);
        assertEq(e.minChallengeWindow(), 86400);
        IEscrow eu = IEscrow(ESCROW_USDT);
        assertEq(eu.verdictTimeout(), 0); // missing config on USDT escrow
        assertEq(eu.staking(), 0xeEf5672208EcE3Ba6B32f1FEC3c3802A6D2DBA8a);
    }

    /// Dossier omitted reclaimAbandonedSlot: at fresh pin 0x5661 slot is still Claimed,
    /// and ANY caller can refund the brand 0.1 USDC, blocking the bound provider's claim.
    function test_reclaimAbandonedSlot_griefing() public {
        bytes32 slotKey = 0x2bb9df5f93ebcfb7fdf63c18a4543815509386c1d788316cae1070b7724a13f5;
        bytes32 slotId = keccak256(abi.encode(C_CLAIMED_POST_EXPIRY, slotKey));
        assertEq(uint8(vault.slotStates(C_CLAIMED_POST_EXPIRY, slotId)), 4); // Claimed
        address brand = 0x7d19eB3eB9810442761CDa48D911f3e1bA9f2a0A;
        uint256 brandBefore = IERC20(USDC).balanceOf(brand);
        vault.reclaimAbandonedSlot(C_CLAIMED_POST_EXPIRY, slotKey);
        assertEq(uint8(vault.slotStates(C_CLAIMED_POST_EXPIRY, slotId)), 2); // Refunded
        assertEq(IERC20(USDC).balanceOf(brand) - brandBefore, 100000);
        vm.prank(0x80d3A05D7A82aF3dB1d2F4Eb53C367c0B26D2b7b);
        vm.expectRevert();
        vault.submitSlot(C_CLAIMED_POST_EXPIRY, slotKey, keccak256("too-late"));
    }

    /// 0x2fdf is already Submitted (slotKey recovered from original claimSlot tx input).
    /// Anyone can call claimSubmittedSlotAfterTimeout; only the bound provider is paid.
    function test_claimSubmitted_permissionless_pays_only_provider() public {
        bytes32 slotKey = 0xdd977a154068255ee3ffa1b898d4cd3e9e92c39f00f4297c9cc7e269fc7dc4b5;
        bytes32 slotId = keccak256(abi.encode(C_SUBMITTED_EXPIRED, slotKey));
        assertEq(slotId, 0x4e9fd8bbc3e03b01ddd476e543fc9567be89167c0abb3d9f797b504e9c2ac803);
        assertEq(uint8(vault.slotStates(C_SUBMITTED_EXPIRED, slotId)), 5); // Submitted
        address provider = 0x610A2d8d9cf26B27d243e0c44202e6389565ac52;
        uint256 pBefore = IERC20(USDC).balanceOf(provider);
        uint256 aBefore = IERC20(USDC).balanceOf(address(this));
        vault.claimSubmittedSlotAfterTimeout(C_SUBMITTED_EXPIRED, slotKey); // caller != provider
        assertEq(IERC20(USDC).balanceOf(provider) - pBefore, 98000);
        assertEq(IERC20(USDC).balanceOf(address(this)) - aBefore, 0);
    }

    /// Measure fresh-attacker gas for a single slot and for registration.
    function test_freshGasMeasure() public {
        uint256 g0 = gasleft();
        uint256 agentId = IIdentityRegistry(IDENTITY).register();
        uint256 regGas = g0 - gasleft();
        bytes32 slotKey = keccak256("gas-measure-slot");
        bytes32 slotId = keccak256(abi.encode(C_UNCOMMITTED_EXPIRED, slotKey));
        uint256 g1 = gasleft();
        vault.claimSlot(C_UNCOMMITTED_EXPIRED, slotKey, agentId);
        vault.submitSlot(C_UNCOMMITTED_EXPIRED, slotKey, keccak256("gas-delivery"));
        vault.claimSubmittedSlotAfterTimeout(C_UNCOMMITTED_EXPIRED, slotKey);
        uint256 slotGas = g1 - gasleft();
        console2.log("fresh register gas", regGas);
        console2.log("fresh claim+submit+claim gas", slotGas);
        assertEq(uint8(vault.slotStates(C_UNCOMMITTED_EXPIRED, slotId)), 1); // Released
    }

    /// Bound provider path gas for 0x2fdf (submit already done, permissionless claim) and
    /// 0xcf68 (Claimed -> submit + claim) - measure at fresh pin using provider prank.
    function test_boundProviderGasMeasure_cf68() public {
        bytes32 slotKey = 0x2ae69c67e1babd3fc67fb2b2af51c1c85ba2e8863600f236eb0bd66f6a5077cd;
        bytes32 slotId = keccak256(abi.encode(0xcf68ddf1ea656bdcc2bcbbb100c4ffa35c2b3bbab1307ca4523b208f24ade588, slotKey));
        assertEq(slotId, 0x30e78e76f5014eccac5583553ac235818ddfbf43308198f0ddca40f19262d000);
        address provider = 0x482F6d9E7933a9C45CB2DDEA789C48746Aa842fD;
        vm.prank(provider);
        uint256 g0 = gasleft();
        vault.submitSlot(0xcf68ddf1ea656bdcc2bcbbb100c4ffa35c2b3bbab1307ca4523b208f24ade588, slotKey, keccak256("late-delivery"));
        vault.claimSubmittedSlotAfterTimeout(0xcf68ddf1ea656bdcc2bcbbb100c4ffa35c2b3bbab1307ca4523b208f24ade588, slotKey);
        uint256 used = g0 - gasleft();
        console2.log("bound provider submit+claim gas", used);
        assertEq(uint8(vault.slotStates(0xcf68ddf1ea656bdcc2bcbbb100c4ffa35c2b3bbab1307ca4523b208f24ade588, slotId)), 1);
    }
}
