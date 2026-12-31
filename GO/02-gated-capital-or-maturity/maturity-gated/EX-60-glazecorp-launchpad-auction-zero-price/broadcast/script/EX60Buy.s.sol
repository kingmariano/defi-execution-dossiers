// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface Vm {
    function envOr(string calldata name, uint256 defaultValue) external view returns (uint256);
    function envOr(string calldata name, address defaultValue) external view returns (address);
    function startBroadcast(uint256 privateKey) external;
    function stopBroadcast() external;
    function prank(address sender) external;
    function warp(uint256 newTimestamp) external;
    function addr(uint256 privateKey) external view returns (address);
}

interface IERC20 {
    function balanceOf(address) external view returns (uint256);
}

interface IAuction {
    function buy(address revenueReceiver, uint256 expectedEpochId, uint256 deadline, uint256 maximumPayment) external returns (uint256);
    function epochId() external view returns (uint256);
    function currentPrice() external view returns (uint256);
    function epochStartedAt() external view returns (uint256);
    function epochDuration() external view returns (uint256);
    function resonance() external view returns (address);
}

interface IResonance {
    function earnedRevenue(address strategy) external view returns (uint256);
}

/// EX-60 GlazeCorp Launchpad zero-price Dutch auction buy (Robinhood Chain, chain id 4663).
///
/// At block.timestamp >= epochStartedAt + epochDuration, Auction.currentPrice() == 0.
/// Auction.buy(receiver, epochId, deadline, 0) calls resonance.distributeRevenue(auction),
/// takes the auction's entire USDG balance, skips payment when price == 0, and transfers
/// all accrued USDG to revenueReceiver. Zero payment token / zero principal required.
///
/// Env: AUCTION (default highest-value target 0x07ce...), RECEIVER (default from PRIVATE_KEY),
///      PRIVATE_KEY (broadcast only), DRY_RUN (default 1).
/// In DRY_RUN the script warps the local fork to zeroAt if needed and simulates the buy.
/// In broadcast mode it refuses to run before zeroAt and requires live currentPrice()==0.
contract EX60Buy {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    address constant USDG = 0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168;
    address constant DEFAULT_AUCTION = 0x07ce0B01318135464CFcAeb109770eBC056098Ff;

    event BuyPlan(address indexed auction, address indexed receiver, uint256 epochId, uint256 zeroAt, uint256 deadline, uint256 expectedUsdg);
    event BuySimulated(address indexed auction, address indexed receiver, uint256 paid, uint256 usdgReceived);

    function run() external {
        bool dryRun = vm.envOr("DRY_RUN", uint256(1)) != 0;
        uint256 pk = vm.envOr("PRIVATE_KEY", uint256(0));
        address auction = vm.envOr("AUCTION", DEFAULT_AUCTION);
        address receiver = vm.envOr("RECEIVER", address(0));
        if (receiver == address(0) && pk != 0) receiver = vm.addr(pk);
        require(receiver != address(0), "RECEIVER or PRIVATE_KEY required");
        require(auction.code.length > 0, "AUCTION has no code on this chain");

        IAuction a = IAuction(auction);
        uint256 eid = a.epochId();
        uint256 started = a.epochStartedAt();
        uint256 dur = a.epochDuration();
        require(dur > 0, "bad epochDuration");
        uint256 zeroAt = started + dur;
        uint256 deadline = zeroAt + 3600;

        if (dryRun) {
            require(pk == 0, "DRY_RUN=1: do not supply PRIVATE_KEY");
            if (block.timestamp < zeroAt) vm.warp(zeroAt);
            require(a.currentPrice() == 0, "dry-run price not zero at zeroAt");
            uint256 beforeBal = IERC20(USDG).balanceOf(receiver);
            uint256 expected = IERC20(USDG).balanceOf(auction) + IResonance(a.resonance()).earnedRevenue(auction);
            emit BuyPlan(auction, receiver, eid, zeroAt, deadline, expected);
            vm.prank(receiver);
            uint256 paid = a.buy(receiver, eid, block.timestamp + 600, 0);
            uint256 got = IERC20(USDG).balanceOf(receiver) - beforeBal;
            emit BuySimulated(auction, receiver, paid, got);
            require(paid == 0, "dry-run paid non-zero");
            require(got > 0, "dry-run received 0 USDG");
        } else {
            require(pk != 0, "PRIVATE_KEY required for broadcast");
            require(block.timestamp >= zeroAt, "zero-price timestamp not reached");
            require(a.currentPrice() == 0, "currentPrice is not zero");
            uint256 expected = IERC20(USDG).balanceOf(auction) + IResonance(a.resonance()).earnedRevenue(auction);
            require(expected > 0, "no USDG to extract");
            emit BuyPlan(auction, receiver, eid, zeroAt, block.timestamp + 600, expected);
            vm.startBroadcast(pk);
            a.buy(receiver, eid, block.timestamp + 600, 0);
            vm.stopBroadcast();
        }
    }
}
