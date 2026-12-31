// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

interface IERC20X {
    function approve(address spender, uint256 amount) external returns (bool);
    function transfer(address to, uint256 amount) external returns (bool);
    function balanceOf(address who) external view returns (uint256);
}

interface IRainPoolX {
    function closePool(uint256 proposedWinner) external;
    function enterOption(uint256 option, uint256 amount) external;
    function claim() external;
    function baseToken() external view returns (address);
}

/// @notice Guarded batch executor for the Rain closePool(uint256) finding (EX-70).
/// NO-GO: extraction requires every pool owner/voter not to dispute within DISPUTE_WINDOW.
contract RainExecutor {
    address payable public immutable beneficiary;

    constructor() { beneficiary = payable(msg.sender); }

    receive() external payable {}

    function closeInvalid(address[] calldata pools) external {
        require(msg.sender == beneficiary, "only beneficiary");
        for (uint256 i = 0; i < pools.length; i++) {
            address token = IRainPoolX(pools[i]).baseToken();
            IERC20X(token).approve(pools[i], type(uint256).max);
            IRainPoolX(pools[i]).closePool(999);
        }
    }

    function closeLive(address pool, uint256 option, uint256 voteAmount) external {
        require(msg.sender == beneficiary, "only beneficiary");
        address token = IRainPoolX(pool).baseToken();
        IERC20X(token).approve(pool, type(uint256).max);
        IRainPoolX(pool).enterOption(option, voteAmount);
        IRainPoolX(pool).closePool(option);
    }

    function claimAll(address[] calldata pools) external {
        require(msg.sender == beneficiary, "only beneficiary");
        for (uint256 i = 0; i < pools.length; i++) {
            IRainPoolX(pools[i]).claim();
        }
    }

    function sweep(address[] calldata tokens) external {
        require(msg.sender == beneficiary, "only beneficiary");
        for (uint256 i = 0; i < tokens.length; i++) {
            uint256 bal = IERC20X(tokens[i]).balanceOf(address(this));
            if (bal > 0) IERC20X(tokens[i]).transfer(beneficiary, bal);
        }
        (bool ok,) = beneficiary.call{value: address(this).balance}("");
        require(ok, "eth sweep");
    }
}
