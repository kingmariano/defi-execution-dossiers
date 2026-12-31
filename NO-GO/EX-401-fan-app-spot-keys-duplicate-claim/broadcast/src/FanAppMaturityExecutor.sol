// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

interface IKeysExec {
    function buyKeys(address creator, uint256 amount) external payable;
    function claim(address creator, address[] calldata subscribers) external;
    function getBuyPriceAfterFee(address creator, uint256 amount) external view returns (uint256, uint256);
}

/// @title FanAppMaturityExecutor
/// @notice Atomic buy-1-key + duplicate-entry claim executor for the shared fan.fun
///         Keys contract 0x1Ce2521E11D1FF489BE872a4091fE423F4E4eA44 on HyperEVM (999).
///         Execute one creator per transaction from the deployed executor; the
///         buyKeys + claim pair is atomic inside executeCreator so no sequencer/copycat
///         can interleave a claim between the key purchase and the claim. Proceeds are
///         forwarded to msg.sender. Copies must keep the transaction below the 3,000,000
///         HyperEVM block gas limit (see preflight.py / evidence plan_day62.json).
contract FanAppMaturityExecutor {
    IKeysExec public constant KEYS = IKeysExec(0x1Ce2521E11D1FF489BE872a4091fE423F4E4eA44);

    event Executed(address indexed caller, address indexed creator, uint256 buyCost, uint256 copies, uint256 feeReceived);

    function executeCreator(address creator, address[] calldata decayedSubscribers, uint256 copies) external payable {
        require(block.chainid == 999, "CHAIN");
        require(copies >= 1 && copies <= 160, "COPIES");
        require(decayedSubscribers.length >= 1, "SUBS");
        (uint256 basePrice, uint256 protocolFee) = KEYS.getBuyPriceAfterFee(creator, 1);
        uint256 cost = basePrice + protocolFee;
        require(msg.value >= cost, "VALUE");

        // Buy exactly one fresh key for this executor; fresh keys do not decay in this tx.
        KEYS.buyKeys{value: cost}(creator, 1);

        uint256 n = decayedSubscribers.length;
        address[] memory subscribers = new address[](n + copies);
        for (uint256 i = 0; i < n; i++) subscribers[i] = decayedSubscribers[i];
        for (uint256 i = 0; i < copies; i++) subscribers[n + i] = address(this);

        uint256 beforeBal = address(this).balance;
        KEYS.claim(creator, subscribers);
        uint256 feeReceived = address(this).balance - beforeBal;
        uint256 refund = msg.value - cost;
        uint256 sent = feeReceived + refund;
        (bool ok,) = msg.sender.call{value: sent}("");
        require(ok, "SEND");
        emit Executed(msg.sender, creator, cost, copies, feeReceived);
    }

    receive() external payable {}
}
