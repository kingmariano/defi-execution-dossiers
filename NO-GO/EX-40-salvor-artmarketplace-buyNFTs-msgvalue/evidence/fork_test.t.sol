// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;
import {Test} from "forge-std/Test.sol";

interface IArtMarketplace40 {
    struct Shareholder { address account; uint96 value; }
    function buyNFT(address _lpAddress, uint256 _tokenId) external payable;
    function buyNFTs(address[] calldata _lpAddresses, uint256[] calldata _tokenIds) external payable;
    function depositNFT(address _lpAddress, uint256 _tokenId, uint256 _price, uint64 _freeIndex, uint64 _previousIndex, Shareholder[] memory _shareholders) external;
    function pools(address) external view returns (uint256,uint256,uint256,uint256,uint256,uint256,uint256,uint256,uint96,uint96,uint64);
    function listedNFTs(address,uint256) external view returns (address,uint256,uint256,uint256,uint96,uint64,uint8,bool);
}
interface IERC72140 {
    function ownerOf(uint256) external view returns (address);
    function approve(address,uint256) external;
    function isApprovedForAddress(address,uint256) external view returns (bool);
    function transferFrom(address,address,uint256) external;
}

contract Seller40 {
    IArtMarketplace40 immutable am;
    address immutable pool;
    uint256 immutable id0;
    uint256 immutable id1;
    uint256 immutable P;
    uint256 immutable f0;
    uint256 immutable f1;
    address immutable controller;
    constructor(address _am,address _pool,uint256 _id0,uint256 _id1,uint256 _P,uint256 _f0,uint256 _f1) {
        am=IArtMarketplace40(_am); pool=_pool; id0=_id0; id1=_id1; P=_P; f0=_f0; f1=_f1; controller=msg.sender;
    }
    function acquireAndDeposit() external payable {
        require(msg.sender == controller, "controller");
        am.buyNFT{value:f0}(pool,id0);
        am.buyNFT{value:f1}(pool,id1);
        IERC72140(pool).approve(address(am), id0);
        IERC72140(pool).approve(address(am), id1);
        IArtMarketplace40.Shareholder[] memory sh = new IArtMarketplace40.Shareholder[](0);
        am.depositNFT(pool,id0,P,0,0,sh);
        am.depositNFT(pool,id1,P,1,0,sh);
    }
    function sweep() external {
        require(msg.sender == controller, "controller");
        payable(controller).transfer(address(this).balance);
    }
    function onERC721Received(address,address,uint256,bytes calldata) external pure returns (bytes4) { return this.onERC721Received.selector; }
    receive() external payable {}
}

contract SalvorExecutor40 {
    constructor(address am,address pool,uint256 id0,uint256 id1,uint256 P,uint256 f0,uint256 f1,address recipient) payable {
        require(msg.value == f0+f1+P, "value");
        Seller40 s = new Seller40(am,pool,id0,id1,P,f0,f1);
        s.acquireAndDeposit{value:f0+f1}();
        address[] memory pools = new address[](2);
        uint256[] memory ids = new uint256[](2);
        pools[0]=pool; pools[1]=pool; ids[0]=id0; ids[1]=id1;
        IArtMarketplace40(am).buyNFTs{value:P}(pools,ids);
        s.sweep();
        IERC72140(pool).transferFrom(address(this), recipient, id0);
        IERC72140(pool).transferFrom(address(this), recipient, id1);
        payable(recipient).transfer(address(this).balance);
    }
    function onERC721Received(address,address,uint256,bytes calldata) external pure returns (bytes4) { return this.onERC721Received.selector; }
    receive() external payable {}
}

contract Ex40FreshForkTest is Test {
    address constant AM = 0x64813357113500b9829Fd47956E6fa58EbB56f66;
    address constant POOL = 0x544995dc5A744cAfC646517F5ae813C61F023873;
    uint256 constant PIN = 103755700;
    address seller = address(0xA11CE);
    address buyer = address(0xB0B);

    function setUp() public {
        vm.createSelectFork(vm.envString("AVAX_RPC_TEST"), PIN);
    }

    function test_positive_buyNFTs_reuse_freshPin() public {
        emit log_named_uint("block", block.number);
        uint256 D = AM.balance;
        emit log_named_uint("am_balance_wei", D);
        assertEq(D, 87540000000000000);
        (uint256 v0,uint256 v1,uint256 v2,uint256 v3,uint256 v4,uint256 v5,uint256 v6,uint256 v7,uint96 inc,uint96 comm,uint64 fidx) = IArtMarketplace40(AM).pools(POOL);
        assertEq(v4, 150000000000000000); // initialFloorPrice
        assertEq(v7, 27); // activeNodeCount
        assertEq(inc, 3000);
        assertEq(comm, 1000);
        // listed 70/184 active at 0.143
        (address s70,,uint256 p70,,uint96 c70,uint64 n70,,bool r70)=IArtMarketplace40(AM).listedNFTs(POOL,70);
        (address s184,,uint256 p184,,uint96 c184,uint64 n184,,bool r184)=IArtMarketplace40(AM).listedNFTs(POOL,184);
        assertTrue(s70!=address(0) && p70==143000000000000000 && c70==1000 && r70);
        assertTrue(s184!=address(0) && p184==143000000000000000 && c184==1000 && r184);
        emit log_named_address("seller70",s70); emit log_named_address("seller184",s184);
        assertEq(n70,2); assertEq(n184,14);
        // live floor node index 59 price 0.143
        vm.deal(seller, 1 ether); vm.deal(buyer, 1 ether);
        vm.startPrank(seller);
        IArtMarketplace40(AM).buyNFT{value:0.143 ether}(POOL,70);
        IArtMarketplace40(AM).buyNFT{value:0.143 ether}(POOL,184);
        IERC72140(POOL).approve(AM,70); IERC72140(POOL).approve(AM,184);
        IArtMarketplace40.Shareholder[] memory sh = new IArtMarketplace40.Shareholder[](0);
        IArtMarketplace40(AM).depositNFT(POOL,70,D,0,0,sh);
        IArtMarketplace40(AM).depositNFT(POOL,184,D,1,0,sh);
        vm.stopPrank();
        uint256 sellerBefore = seller.balance;
        uint256 buyerBefore = buyer.balance;
        address[] memory pools = new address[](2); uint256[] memory ids = new uint256[](2);
        pools[0]=POOL; pools[1]=POOL; ids[0]=70; ids[1]=184;
        vm.prank(buyer);
        IArtMarketplace40(AM).buyNFTs{value:D}(pools,ids);
        uint256 sellerGain = seller.balance - sellerBefore;
        int256 buyerDelta = int256(buyer.balance) - int256(buyerBefore);
        int256 loopProfit = int256(sellerGain) + buyerDelta;
        emit log_named_uint("seller_gain_wei",sellerGain);
        emit log_named_int("buyer_delta_wei",buyerDelta);
        emit log_named_int("loop_profit_wei",loopProfit);
        emit log_named_uint("am_after_wei",AM.balance);
        assertEq(sellerGain, 148818000000000000);
        assertEq(AM.balance, 0);
        assertEq(IERC72140(POOL).ownerOf(70), buyer);
        assertEq(IERC72140(POOL).ownerOf(184), buyer);
        assertEq(uint256(loopProfit), 61278000000000000);
    }

    function test_positive_atomic_executor_freshPin() public {
        emit log_named_uint("block", block.number);
        address recipient = address(0x123456);
        vm.deal(recipient, 0);
        uint256 D = AM.balance;
        uint256 f0 = 143000000000000000;
        uint256 f1 = 143000000000000000;
        uint256 total = f0 + f1 + D;
        uint256 g0 = gasleft();
        new SalvorExecutor40{value:total}(AM, POOL, 70, 184, D, f0, f1, recipient);
        uint256 used = g0 - gasleft();
        emit log_named_uint("executor_deploy_gas_approx", used);
        assertEq(AM.balance, 0);
        assertEq(IERC72140(POOL).ownerOf(70), recipient);
        assertEq(IERC72140(POOL).ownerOf(184), recipient);
        emit log_named_uint("recipient_avax_after", recipient.balance);
        assertEq(recipient.balance, 148818000000000000);
    }

    function test_negative_single_buyNFT_no_drain() public {
        uint256 D = AM.balance;
        vm.deal(seller, 1 ether); vm.deal(buyer, 1 ether);
        vm.startPrank(seller);
        IArtMarketplace40(AM).buyNFT{value:0.143 ether}(POOL,70);
        IERC72140(POOL).approve(AM,70);
        IArtMarketplace40.Shareholder[] memory sh = new IArtMarketplace40.Shareholder[](0);
        IArtMarketplace40(AM).depositNFT(POOL,70,D,0,0,sh);
        vm.stopPrank();
        uint256 sellerBefore = seller.balance;
        uint256 buyerBefore = buyer.balance;
        vm.prank(buyer);
        IArtMarketplace40(AM).buyNFT{value:D}(POOL,70);
        int256 net = int256(seller.balance - sellerBefore) + int256(buyer.balance) - int256(buyerBefore);
        emit log_named_int("single_trade_net_wei", net);
        assertLt(net, 0); // pays 15% commission+royalty
        assertEq(AM.balance, D); // contract balance unchanged: no reuse
    }

    function test_negative_insufficient_msgvalue_reverts() public {
        address[] memory pools = new address[](2); uint256[] memory ids = new uint256[](2);
        pools[0]=POOL; pools[1]=POOL; ids[0]=70; ids[1]=184;
        vm.deal(buyer, 1 ether);
        vm.prank(buyer);
        vm.expectRevert(bytes("Incorrect payment amount"));
        IArtMarketplace40(AM).buyNFTs{value:143000000000000000 - 1}(pools,ids);
    }

    function test_negative_price_above_contract_balance_reverts() public {
        uint256 D = AM.balance;
        uint256 P = 100000000000000000; // 0.10 AVAX <= allowableMaxPrice 0.1859, > D
        vm.deal(seller, 1 ether); vm.deal(buyer, 1 ether);
        vm.startPrank(seller);
        IArtMarketplace40(AM).buyNFT{value:0.143 ether}(POOL,70);
        IArtMarketplace40(AM).buyNFT{value:0.143 ether}(POOL,184);
        IERC72140(POOL).approve(AM,70); IERC72140(POOL).approve(AM,184);
        IArtMarketplace40.Shareholder[] memory sh = new IArtMarketplace40.Shareholder[](0);
        IArtMarketplace40(AM).depositNFT(POOL,70,P,0,0,sh);
        IArtMarketplace40(AM).depositNFT(POOL,184,P,1,0,sh);
        vm.stopPrank();
        address[] memory pools = new address[](2); uint256[] memory ids = new uint256[](2);
        pools[0]=POOL; pools[1]=POOL; ids[0]=70; ids[1]=184;
        vm.prank(buyer);
        vm.expectRevert();
        IArtMarketplace40(AM).buyNFTs{value:P}(pools,ids);
        assertEq(AM.balance, D); // untouched after revert
    }
}
