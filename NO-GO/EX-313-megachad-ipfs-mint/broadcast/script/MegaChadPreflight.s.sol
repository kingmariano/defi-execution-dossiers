// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IERC20 {
    function balanceOf(address) external view returns (uint256);
    function totalSupply() external view returns (uint256);
}
interface INFT {
    function owner() external view returns (address);
}
interface IPair {
    function reserveA() external view returns (uint256);
    function reserveB() external view returns (uint256);
}

/// EX-313 MegaChad read-only preflight. NO-GO: free NFT mint is real (subject to UNVERIFIED
/// valid-POST response) but has no realizable exit; max MG exit is capped by the 840 MC / 42 MG
/// MegaChadLP (~$0.00125). This script never signs or broadcasts.
contract MegaChadPreflight {
    address constant NFT = 0x1f1eFd3476b95091B9332b2d36a24bDE12CC6296;
    address constant MC = 0x374A17bd16B5cD76aaeFC9EAF76aE07e9aF3d888;
    address constant MG = 0x11d819Dbd6e9aF0b13A54e88EA411155764e3F46;
    address constant PAIR = 0x437a433534FF6e7712D7e0A03Fa6CE577EeA1fef;
    address constant KUMBAYA = 0x1C08A462E50532640441B4fC64385E610BA3a78D;
    address constant OWNER = 0x85bf9272DEA7dff1781F71473187b96c6f2f370C;
    bytes32 constant H_NFT = 0x12b3b1616722cb1fbe6275e580e07dca3263561fdd83f4e8320972dad4075d6a;
    bytes32 constant H_MC = 0x128f79b7b250e007e8762364aa0c0486bc140571198ba4b8fa47fd14132540b5;
    bytes32 constant H_PAIR = 0x3758e302ef5a3fe07e25f8b1dbe32fff02b3276187f18b75be1273e269b5c524;

    event Preflight(
        uint256 chainId,
        address nftOwner,
        uint256 pairReserveA_MC,
        uint256 pairReserveB_MG,
        uint256 pairMCBalance,
        uint256 pairMGBalance,
        uint256 kumbayaWETHBalance,
        uint256 kumbayaMCBalance,
        uint256 megachadTotalSupply
    );

    function run() external {
        require(block.chainid == 4326, "EX-313: chain id must be 4326 (MegaETH)");
        require(keccak256(NFT.code) == H_NFT, "EX-313: NFT codehash changed");
        require(keccak256(MC.code) == H_MC, "EX-313: MEGACHAD codehash changed");
        require(keccak256(PAIR.code) == H_PAIR, "EX-313: LP codehash changed");
        require(INFT(NFT).owner() == OWNER, "EX-313: NFT owner changed");
        emit Preflight(
            block.chainid,
            INFT(NFT).owner(),
            IPair(PAIR).reserveA(),
            IPair(PAIR).reserveB(),
            IERC20(MC).balanceOf(PAIR),
            IERC20(MG).balanceOf(PAIR),
            IERC20(0x4200000000000000000000000000000000000006).balanceOf(KUMBAYA),
            IERC20(MC).balanceOf(KUMBAYA),
            IERC20(MC).totalSupply()
        );
    }
}
