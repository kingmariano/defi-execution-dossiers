// SPDX-License-Identifier: LicenseRef-Proprietary
pragma solidity 0.8.21;

// Maximal age of the oracle price at order execution (seconds).
// The trade delay (iTradeDelaySec) must exceed it, so that the price used
// for execution is newer than the order submission.
// Used by PerpetualLimitTradeManager (execution) and PerpetualUpdateLogic (setBlockDelay).
uint8 constant MAX_ORACLE_AGE_SEC = 3;
