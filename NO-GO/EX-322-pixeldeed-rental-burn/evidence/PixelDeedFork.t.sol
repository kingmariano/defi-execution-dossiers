// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {Test, console2} from "forge-std/Test.sol";

interface IPixel {
    function ownerOf(uint256) external view returns (address);
    function positionOf(uint256) external view returns (uint16, uint16, uint16, uint16, address);
    function currentPhase() external view returns (uint8);
    function nextTokenId() external view returns (uint256);
    function paused() external view returns (bool);
    function isRectangleFree(uint16, uint16, uint16, uint16) external view returns (bool);
    function mintPublic(uint16, uint16, uint16, uint16) external returns (uint256);
    function burnForMerge(uint256) external;
    function updateMetadataViaRental(uint256, bytes calldata, address) external;
    function hasRole(bytes32, address) external view returns (bool);
}
struct Meta { string title; string linkURI; string imageBlobId; string description; string twitter; string telegram; string discord; uint40 updatedAt; bool verified; }
interface IRental {
    function listingOf(uint256) external view returns (uint256, uint32, uint32, bool);
    function rentalOf(uint256) external view returns (address, uint64);
    function userOf(uint256) external view returns (address);
    function listForRent(uint256, uint256, uint32, uint32) external;
    function rent(uint256, uint32) external payable;
    function editAdAsRenter(uint256, Meta calldata) external;
}
interface IMerge {
    function rentalManager() external view returns (address);
    function paused() external view returns (bool);
}

contract PixelDeedFreshForkTest is Test {
    IPixel constant NFT = IPixel(0x36211456E0bAbB51D4Fb5359d0ad71fC79F9C810);
    IRental constant RENTAL = IRental(0xF26Be69a711953bD2bee19B95Fd24aEA0C5603f7);
    IMerge constant MERGE = IMerge(0xDa22790487177788F2e221618415bb91fCcA69c3);
    address constant MARKET = 0xfCb0Db509dBBF995F692f7B84Ab8423542270DeF;
    address constant TREASURY = 0x56e6c7A1Ed5b9Be41785C89e1ccC2297D470eeF8;
    address constant DEPLOYER = 0x99eAA018Ca518D79be021C62A9919DC0c1013C29;
    address constant RENTER = address(0xCAFE);
    address constant REMINTER = address(0xA11CE);
    uint256 constant PIN = 149470150;

    function setUp() public {
        vm.createSelectFork(vm.envString("RH_RPC"), PIN);
    }

    function test_fresh_pin_state() public view {
        assertEq(NFT.currentPhase(), 4);
        assertEq(NFT.nextTokenId(), 1631);
        assertFalse(NFT.paused());
        assertFalse(MERGE.paused());
        assertEq(MERGE.rentalManager(), address(RENTAL));
        assertTrue(NFT.hasRole(bytes32(0), DEPLOYER)); // DEFAULT_ADMIN_ROLE
        assertEq(address(NFT).balance, 0);
        assertEq(MARKET.balance, 0);
        assertEq(address(RENTAL).balance, 0);
        assertEq(address(MERGE).balance, 0);
        // all 10,000 cells occupied at fresh pin
        (uint16 x, uint16 y, uint16 w, uint16 h,) = NFT.positionOf(1);
        assertEq(uint256(w) * uint256(h), 400);
        assertFalse(NFT.isRectangleFree(x, y, w, h));
        // active rental record none for token 1 (and no Rented events ever at pin)
        assertEq(RENTAL.userOf(1), address(0));
    }

    function test_bug_still_live_rent_burn_remint() public {
        address owner = NFT.ownerOf(1);
        (uint16 x, uint16 y, uint16 w, uint16 h,) = NFT.positionOf(1);
        uint256 price = 0.01 ether;

        vm.prank(owner);
        RENTAL.listForRent(1, price, 1, 1);

        vm.deal(RENTER, price);
        uint256 ownerBefore = owner.balance;
        vm.prank(RENTER);
        RENTAL.rent{value: price}(1, 1);
        assertEq(owner.balance - ownerBefore, price - (price * 250) / 10000); // 0.00975
        assertEq(RENTER.balance, 0);
        assertEq(RENTAL.userOf(1), RENTER);

        // BUG: owner burns an actively rented token; no rental guard in burnForMerge
        vm.prank(owner);
        NFT.burnForMerge(1);
        vm.expectRevert();
        NFT.ownerOf(1);
        assertEq(RENTAL.userOf(1), RENTER); // orphaned record
        assertTrue(NFT.isRectangleFree(x, y, w, h));

        // renter can still "edit" metadata for a burned token (writes to deleted storage)
        vm.prank(RENTER);
        RENTAL.editAdAsRenter(1, Meta("","","","","","","",0,false)); // succeeds, no ownerOf check
        assertEq(address(RENTAL).balance, 0); // no refund path

        // owner recovers same land through fresh PublicPhase minter
        vm.prank(REMINTER);
        uint256 newId = NFT.mintPublic(x, y, w, h);
        assertEq(NFT.ownerOf(newId), REMINTER);
        assertEq(newId, 1632);
        assertFalse(NFT.isRectangleFree(x, y, w, h));
    }

    function test_self_rental_is_net_loss() public {
        address owner = NFT.ownerOf(1);
        uint256 price = 0.01 ether;
        vm.prank(owner);
        RENTAL.listForRent(1, price, 1, 1);
        vm.deal(owner, price);
        uint256 before_ = owner.balance;
        vm.prank(owner);
        RENTAL.rent{value: price}(1, 1);
        // owner receives 97.5% back, pays 2.5% protocol fee -> -0.00025 ETH
        assertEq(before_ - owner.balance, 250_000_000_000_000); // 0.00025 ETH loss
        assertEq(address(RENTAL).balance, 0);
    }

    function test_no_third_party_can_be_forced_to_rent() public {
        address owner = NFT.ownerOf(1);
        vm.prank(owner);
        RENTAL.listForRent(1, 0.01 ether, 1, 1);
        // renter without payment cannot rent; contract has no pull/escrow/deposit path
        vm.prank(RENTER);
        vm.expectRevert();
        RENTAL.rent(1, 1);
        assertEq(RENTAL.userOf(1), address(0));
    }

    function test_negative_merge_and_split_are_guarded() public {
        address owner = NFT.ownerOf(1);
        vm.prank(owner);
        RENTAL.listForRent(1, 0.01 ether, 1, 1);
        vm.deal(RENTER, 0.01 ether);
        vm.prank(RENTER);
        RENTAL.rent{value: 0.01 ether}(1, 1);
        // MergeController blocks split of rented token (guard present there)
        address mergeAddr = address(MERGE);
        (bool ok,) = mergeAddr.call(abi.encodeWithSignature("split(uint256,(uint16,uint16,uint16,uint16)[])", 1, new bytes(0)));
        assertFalse(ok);
        // burnForMerge lacks the same guard (positive)
        vm.prank(owner);
        NFT.burnForMerge(1);
    }
}
