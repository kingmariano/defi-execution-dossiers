// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {Script, console2} from "forge-std/Script.sol";

interface IERC20Like {
    function balanceOf(address) external view returns (uint256);
}

interface INftLike {
    function ownerOf(uint256) external view returns (address);
}

interface IPumpBoxCheckout {
    struct BuybackRequest {
        address authorizedSeller;
        uint256 tokenId;
        uint256 buybackPrice;
        uint256 expirationTimestamp;
        uint256 nonce;
    }

    function oracleSigner() external view returns (address);
    function buybackFundBalance() external view returns (uint256);
    function buybackUsedNonces(uint256) external view returns (bool);
    function buyback(BuybackRequest calldata req, bytes calldata signature) external;
}

/// @notice Guarded replay script for EX-324. Defaults to DRY-RUN. Broadcast only when
///         CONFIRM_BROADCAST=YES and PRIVATE_KEY is supplied via the environment.
///         Historical defaults target the on-chain historical Base signature on RH.
///         Override REQ_* env vars with a fresh oracle quote; SELLER must be the broadcaster.
contract Replay is Script {
    address constant RH_CHECKOUT = 0x641c14BB5DeBE0a5e22546f48292c388e42459db;
    address constant RH_NFT = 0x43fC8ac2D05a116dcAD5D57Be98F8E06b3d7f882;
    address constant RH_USDG = 0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168;
    address constant DEFAULT_SELLER = 0x3dAFc6c6214B6eC116842a9146C334D85464cD9E;
    bytes constant DEFAULT_SIG =
        hex"47ff4bb13cd0abc555a4d0b322f186463c41bacce23e58edc3d36e88948941ca5b50f64f4397c9ba0662b96827f61693c5413ca294c0e63db818108a221b921e1b";

    function run() external {
        bool doBroadcast = keccak256(bytes(vm.envOr("CONFIRM_BROADCAST", string("NO")))) == keccak256(bytes("YES"));
        address seller = vm.envOr("SELLER", DEFAULT_SELLER);
        IPumpBoxCheckout.BuybackRequest memory req = IPumpBoxCheckout.BuybackRequest({
            authorizedSeller: seller,
            tokenId: vm.envOr("REQ_TOKEN_ID", uint256(36286)),
            buybackPrice: vm.envOr("REQ_PRICE", uint256(1580000)),
            expirationTimestamp: vm.envOr("REQ_EXP", uint256(1798913683)),
            nonce: vm.envOr("REQ_NONCE", uint256(1798308883891184838))
        });
        string memory sigStr = vm.envOr(
            "REQ_SIGNATURE",
            string(
                "0x47ff4bb13cd0abc555a4d0b322f186463c41bacce23e58edc3d36e88948941ca5b50f64f4397c9ba0662b96827f61693c5413ca294c0e63db818108a221b921e1b"
            )
        );
        bytes memory sig = vm.parseBytes(sigStr);

        require(block.chainid == 4663, "wrong chain: must be Robinhood Chain 4663");
        IPumpBoxCheckout checkout = IPumpBoxCheckout(RH_CHECKOUT);

        if (doBroadcast) {
            uint256 pk = vm.envUint("PRIVATE_KEY");
            vm.startBroadcast(pk);
        } else {
            vm.startBroadcast(seller);
        }

        // Preflight state reads and abort conditions.
        uint256 fund = checkout.buybackFundBalance();
        bool used = checkout.buybackUsedNonces(req.nonce);
        bool expired = block.timestamp > req.expirationTimestamp;
        bool sellerMatches = req.authorizedSeller == seller;
        bool tokenOwned;
        address owner;
        try INftLike(RH_NFT).ownerOf(req.tokenId) returns (address o) {
            owner = o;
            tokenOwned = (o == seller);
        } catch {
            tokenOwned = false;
            owner = address(0);
        }
        uint256 usdgBal = IERC20Like(RH_USDG).balanceOf(seller);
        console2.log("chainId", block.chainid);
        console2.log("checkout", RH_CHECKOUT);
        console2.log("oracleSigner", checkout.oracleSigner());
        console2.log("seller", seller);
        console2.log("authorizedSeller matches", sellerMatches);
        console2.log("tokenId", req.tokenId);
        console2.log("token owner", owner);
        console2.log("tokenOwned", tokenOwned);
        console2.log("buybackPrice (6dp)", req.buybackPrice);
        console2.log("buybackFundBalance", fund);
        console2.log("nonce used", used);
        console2.log("expired", expired);
        console2.log("seller USDG balance", usdgBal);

        bool ok = sellerMatches && !used && !expired && fund >= req.buybackPrice && tokenOwned;
        if (!ok) {
            console2.log("PREFLIGHT_FAILED: aborting without sending buyback()");
            vm.stopBroadcast();
            require(!doBroadcast, "preflight failed in broadcast mode");
            return;
        }

        if (!doBroadcast) {
            console2.log("DRY_RUN: preflight passed; would call buyback(req, signature)");
            console2.log("Set CONFIRM_BROADCAST=YES and PRIVATE_KEY to broadcast.");
            vm.stopBroadcast();
            return;
        }

        checkout.buyback(req, sig);
        vm.stopBroadcast();
        console2.log("BROADCAST_SENT buyback()");
    }
}
