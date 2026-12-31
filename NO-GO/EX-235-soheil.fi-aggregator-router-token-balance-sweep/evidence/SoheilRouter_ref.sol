// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

/**
 * SoheilRouter: one transaction per trade on an EVM chain.
 *
 * The user's tokens (or coin) come in, the fee comes off first (Soheil.fi's part to the fee collector, the
 * integrator's part to the integrator), then the rest is handed to one or more partner contracts (a swap, a bridge,
 * or a swap then a bridge) through calls the backend built; what comes back is sent to the recipient. Nothing stays
 * in the contract between transactions, nothing is upgradeable and nothing is delegated: a reviewer reads this file
 * and knows everything the contract can do.
 *
 * Trust in the owner is limited to: which partner contracts may be called (allowlist; a new partner only becomes
 * callable TARGET_DELAY after it is announced, so a stolen owner key cannot add one and use it at once), the fee
 * collector, our fee (never above MAX_FEE_BPS, and never above what the caller agreed to), pausing, and sweeping
 * tokens that someone sent here by mistake (a trade either finishes or reverts whole).
 *
 * Whatever a partner is, a call can never use or hand out this contract's own token rights: calls carrying
 * transferFrom, approve or increaseAllowance (ERC-20) or Permit2's transferFrom/approve are refused, and the contract
 * itself approves only the trade's own tokens, for one call, reset right after.
 */
contract SoheilRouter {
    // ---- constants ---------------------------------------------------------------------------------------------

    /// @notice Soheil.fi's fee plus the integrator's can never exceed this: 1% of the amount in.
    uint256 public constant MAX_FEE_BPS = 100;
    uint256 private constant BPS = 10_000;
    /// @notice The coin of the chain (ETH, BNB, MATIC…) as a token address.
    address public constant NATIVE = address(0);
    /// @notice How long after being announced a new partner becomes callable.
    uint256 public constant TARGET_DELAY = 2 days;
    /// Calls that move or grant this contract's own token rights, never sent on a caller's behalf: ERC-20
    /// transferFrom / approve / increaseAllowance / approveAndCall, Permit2 transferFrom (single and batch) / approve.
    /// A denylist is defence in depth only: the rule that keeps users safe is that a token is never a target.
    bytes4 private constant ERC20_TRANSFER_FROM = 0x23b872dd;
    bytes4 private constant ERC20_APPROVE = 0x095ea7b3;
    bytes4 private constant ERC20_INCREASE_ALLOWANCE = 0x39509351;
    bytes4 private constant ERC1363_APPROVE_AND_CALL = 0xcae9ca51;
    bytes4 private constant PERMIT2_TRANSFER_FROM = 0x36c78516;
    bytes4 private constant PERMIT2_BATCH_TRANSFER_FROM = 0x0d58b1db;
    bytes4 private constant PERMIT2_APPROVE = 0x87517c45;

    // ---- owner -------------------------------------------------------------------------------------------------

    address public owner;
    address public pendingOwner;
    /// @notice Where Soheil.fi's part of the fee goes.
    address public feeCollector;
    /// @notice A new fee collector waits TARGET_DELAY (setFeeCollector, then applyFeeCollector), like a new partner.
    address public pendingFeeCollector;
    uint256 public feeCollectorReadyAt;
    /// @notice Soheil.fi's fee in basis points (0.01% each); at most MAX_FEE_BPS.
    uint16 public soheilBps;
    bool public paused;
    /// @notice When each partner contract (swap router, bridge) becomes callable; 0 = not allowed.
    mapping(address => uint256) public targetReadyAt;

    // ---- reentrancy --------------------------------------------------------------------------------------------

    uint256 private constant NOT_ENTERED = 1;
    uint256 private constant ENTERED = 2;
    uint256 private entered = NOT_ENTERED;

    // ---- types -------------------------------------------------------------------------------------------------

    /// @notice One call to a partner contract, with the token and amount it may pull (approved just before, reset after).
    struct Call {
        address target;
        uint256 value; // native coin sent with the call: from the amount in when tokenIn is NATIVE, else from msg.value less its fees (a bridge's fee)
        address approveToken; // tokenIn or tokenOut, approved to `target` for this call; NATIVE for none
        uint256 approveAmount; // exact allowance for this call
        bytes data;
    }

    /// @notice A trade: what comes in, the fee split, the partner calls, and what must come out.
    struct Trade {
        bytes32 requestId; // Soheil.fi's own request id, so the trade is found and verified on-chain
        address tokenIn; // NATIVE for the coin
        uint256 amountIn; // what the user pays, fee included
        address tokenOut; // NATIVE for the coin; what the recipient receives on this chain (for a bridge: the token it takes, minOut 0)
        uint256 minOut; // the trade reverts when less than this reaches the recipient (0 for bridges)
        address recipient; // who receives tokenOut and any leftover of tokenIn
        address integrator; // who receives the integrator's fee (address(0) for none)
        uint16 integratorBps; // the integrator's fee; soheilBps + integratorBps <= MAX_FEE_BPS
        uint16 maxSoheilBps; // the caller's ceiling for our fee: the quote they agreed to; reverts if ours is higher
        Call[] calls;
    }

    // ---- events ------------------------------------------------------------------------------------------------

    event Traded(
        bytes32 indexed requestId,
        address indexed sender,
        address tokenIn,
        uint256 amountIn,
        address tokenOut,
        uint256 amountOut,
        uint256 soheilFee,
        uint256 integratorFee,
        address integrator,
        address recipient
    );
    event TargetAnnounced(address indexed target, uint256 readyAt);
    event TargetRemoved(address indexed target);
    event FeeCollectorChanged(address indexed collector);
    event FeeCollectorProposed(address indexed collector, uint256 readyAt);
    /// @notice The coin sent along with a token trade (a bridge's fee) pays the same fees as the token.
    event CoinFees(bytes32 indexed requestId, uint256 coinIn, uint256 soheilFee, uint256 integratorFee);
    event SoheilBpsChanged(uint16 bps);
    event Paused(bool paused);
    event OwnershipTransferStarted(address indexed from, address indexed to);
    event OwnershipTransferred(address indexed from, address indexed to);
    event Swept(address indexed token, address indexed to, uint256 amount);

    // ---- errors ------------------------------------------------------------------------------------------------

    error NotOwner();
    error NotPendingOwner();
    error ZeroAddress();
    error IsPaused();
    error Reentered();
    error FeeTooHigh();
    error TargetNotAllowed(address target);
    error NoCalls();
    error BadValue();
    error BadAmount();
    error CallFailed(uint256 index, bytes reason);
    error TooLittleOut(uint256 got, uint256 min);
    error TransferFailed();
    error ApproveFailed();
    error NativeSendFailed();
    error IntegratorMissing();
    error NotTradeToken(address token);
    error ForbiddenCall(uint256 index);
    error NotReady();

    // ---- modifiers ---------------------------------------------------------------------------------------------

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    modifier nonReentrant() {
        if (entered == ENTERED) revert Reentered();
        entered = ENTERED;
        _;
        entered = NOT_ENTERED;
    }

    // ---- setup -------------------------------------------------------------------------------------------------

    constructor(address owner_, address feeCollector_, uint16 soheilBps_) {
        if (owner_ == address(0) || feeCollector_ == address(0)) revert ZeroAddress();
        if (soheilBps_ > MAX_FEE_BPS) revert FeeTooHigh();
        owner = owner_;
        feeCollector = feeCollector_;
        soheilBps = soheilBps_;
        emit OwnershipTransferred(address(0), owner_);
        emit FeeCollectorChanged(feeCollector_);
        emit SoheilBpsChanged(soheilBps_);
    }

    // ---- the trade ---------------------------------------------------------------------------------------------

    /**
     * Runs a trade. The caller pays `amountIn` of `tokenIn` (approved to this contract, or sent as msg.value for the
     * coin); the fee is taken from it first; the calls run in order against allowlisted partners; then every balance
     * of `tokenOut` and of `tokenIn` this contract holds goes to `recipient`. With a token in, msg.value may carry the
     * coin a bridge charges as its own fee: it pays the same fees as the token, and what the calls do not spend goes
     * back to the sender. Reverts whole on any failure.
     */
    function trade(Trade calldata t) external payable nonReentrant {
        if (paused) revert IsPaused();
        if (t.calls.length == 0) revert NoCalls();
        if (t.recipient == address(0)) revert ZeroAddress();
        if (t.amountIn == 0) revert BadAmount();

        uint256 received = _takeIn(t);
        (uint256 soheilFee, uint256 integratorFee) = _takeFees(t, received);
        uint256 outBefore = _balance(t.tokenOut);
        _run(t, received - soheilFee - integratorFee);
        uint256 amountOut = _payOut(t, outBefore);

        emit Traded(t.requestId, msg.sender, t.tokenIn, received, t.tokenOut, amountOut, soheilFee, integratorFee, t.integrator, t.recipient);
    }

    /// 1. The amount in: what actually arrives counts (fee-on-transfer tokens pay less).
    function _takeIn(Trade calldata t) private returns (uint256 received) {
        if (t.tokenIn == NATIVE) {
            if (msg.value != t.amountIn) revert BadValue();
            return msg.value;
        }
        // A coin sent with a token trade pays partners' fees (bridges): it cannot also be what comes out
        if (msg.value != 0 && t.tokenOut == NATIVE) revert BadValue();
        uint256 before = _balance(t.tokenIn);
        _pull(t.tokenIn, msg.sender, t.amountIn);
        received = _balance(t.tokenIn) - before;
    }

    /// 2. The fee, off the top: ours to the collector, the integrator's to the integrator.
    function _takeFees(Trade calldata t, uint256 received) private returns (uint256 soheilFee, uint256 integratorFee) {
        uint256 ourBps = soheilBps;
        if (ourBps > t.maxSoheilBps) revert FeeTooHigh();
        if (ourBps + t.integratorBps > MAX_FEE_BPS) revert FeeTooHigh();
        if (t.integratorBps > 0 && t.integrator == address(0)) revert IntegratorMissing();
        soheilFee = (received * ourBps) / BPS;
        integratorFee = (received * t.integratorBps) / BPS;
        if (soheilFee > 0) _send(t.tokenIn, feeCollector, soheilFee);
        if (integratorFee > 0) _send(t.tokenIn, t.integrator, integratorFee);
    }

    /**
     * The coin a token trade sends along (for a bridge's own fee) pays the same fees as the token, so a trade cannot
     * ride a worthless token in and swap its coin for free; what is left is what the calls may spend.
     */
    function _coinBudget(Trade calldata t) private returns (uint256) {
        if (t.tokenIn == NATIVE || msg.value == 0) {
            return 0;
        }
        uint256 soheilFee = (msg.value * soheilBps) / BPS;
        uint256 integratorFee = (msg.value * t.integratorBps) / BPS;
        if (soheilFee > 0) _send(NATIVE, feeCollector, soheilFee);
        if (integratorFee > 0) _send(NATIVE, t.integrator, integratorFee);
        emit CoinFees(t.requestId, msg.value, soheilFee, integratorFee);
        return msg.value - soheilFee - integratorFee;
    }

    /// 3. The partner calls, in order, each with exactly the allowance it needs.
    function _run(Trade calldata t, uint256 spendable) private {
        // Native sent to partners comes only from this trade: its own coin, or the coin sent for a bridge's fee
        uint256 nativeBudget = t.tokenIn == NATIVE ? spendable : _coinBudget(t);
        uint256 nativeSpent;
        for (uint256 i = 0; i < t.calls.length; i++) {
            Call calldata c = t.calls[i];
            if (!isAllowed(c.target)) revert TargetNotAllowed(c.target);
            if (c.data.length >= 4) {
                bytes4 selector = bytes4(c.data[:4]);
                if (
                    selector == ERC20_TRANSFER_FROM || selector == ERC20_APPROVE || selector == ERC20_INCREASE_ALLOWANCE
                        || selector == ERC1363_APPROVE_AND_CALL || selector == PERMIT2_TRANSFER_FROM
                        || selector == PERMIT2_BATCH_TRANSFER_FROM || selector == PERMIT2_APPROVE
                ) revert ForbiddenCall(i);
            }
            if (c.value > 0) {
                nativeSpent += c.value;
                if (nativeSpent > nativeBudget) revert BadValue();
            }
            if (c.approveToken != NATIVE && c.approveToken != t.tokenIn && c.approveToken != t.tokenOut) revert NotTradeToken(c.approveToken);
            bool approved = c.approveToken != NATIVE && c.approveAmount > 0;
            if (approved) _approve(c.approveToken, c.target, c.approveAmount);
            (bool ok, bytes memory reason) = c.target.call{value: c.value}(c.data);
            if (!ok) revert CallFailed(i, reason);
            if (approved) _approve(c.approveToken, c.target, 0);
        }
    }

    /// 4. What came out, and what was left of the amount in, go to the recipient; nothing stays.
    function _payOut(Trade calldata t, uint256 outBefore) private returns (uint256 amountOut) {
        // Same token in and out (a bridge of the same asset, say): whatever is left is the output
        amountOut = t.tokenOut == t.tokenIn ? _balance(t.tokenOut) : _balance(t.tokenOut) - outBefore;
        if (amountOut < t.minOut) revert TooLittleOut(amountOut, t.minOut);
        if (amountOut > 0) _send(t.tokenOut, t.recipient, amountOut);
        if (t.tokenOut != t.tokenIn) {
            uint256 leftover = _balance(t.tokenIn);
            if (leftover > 0) _send(t.tokenIn, t.recipient, leftover);
        }
        // The coin sent for a bridge's fee and not spent goes back to whoever sent it
        if (t.tokenIn != NATIVE && t.tokenOut != NATIVE) {
            uint256 coinLeft = address(this).balance;
            if (coinLeft > 0) _send(NATIVE, msg.sender, coinLeft);
        }
    }

    /// @notice Partners that send the coin back (a swap to ETH) must be able to pay this contract.
    receive() external payable {}

    // ---- owner actions -----------------------------------------------------------------------------------------

    /// @notice Whether trades may call `target` now.
    function isAllowed(address target) public view returns (bool) {
        uint256 readyAt = targetReadyAt[target];
        return readyAt != 0 && block.timestamp >= readyAt;
    }

    /// @notice Announces a partner contract: callable TARGET_DELAY from now (a partner already announced keeps its time).
    function announceTarget(address target) external onlyOwner {
        if (target == address(0)) revert ZeroAddress();
        if (targetReadyAt[target] == 0) {
            targetReadyAt[target] = block.timestamp + TARGET_DELAY;
        }
        emit TargetAnnounced(target, targetReadyAt[target]);
    }

    /// @notice Removes a partner contract at once (also one only announced).
    function removeTarget(address target) external onlyOwner {
        targetReadyAt[target] = 0;
        emit TargetRemoved(target);
    }

    /// @notice Proposes where the fee goes; in force TARGET_DELAY later, once applyFeeCollector is called.
    function setFeeCollector(address collector) external onlyOwner {
        if (collector == address(0)) revert ZeroAddress();
        pendingFeeCollector = collector;
        feeCollectorReadyAt = block.timestamp + TARGET_DELAY;
        emit FeeCollectorProposed(collector, feeCollectorReadyAt);
    }

    /// @notice Puts the proposed fee collector in force once its wait is over (anyone may call it).
    function applyFeeCollector() external {
        address collector = pendingFeeCollector;
        if (collector == address(0) || block.timestamp < feeCollectorReadyAt) revert NotReady();
        feeCollector = collector;
        pendingFeeCollector = address(0);
        feeCollectorReadyAt = 0;
        emit FeeCollectorChanged(collector);
    }

    function setSoheilBps(uint16 bps) external onlyOwner {
        if (bps > MAX_FEE_BPS) revert FeeTooHigh();
        soheilBps = bps;
        emit SoheilBpsChanged(bps);
    }

    function setPaused(bool paused_) external onlyOwner {
        paused = paused_;
        emit Paused(paused_);
    }

    /// @notice Tokens or coin sent here by mistake. No trade leaves anything behind, so this never touches a user's trade.
    function sweep(address token, address to, uint256 amount) external onlyOwner nonReentrant {
        if (to == address(0)) revert ZeroAddress();
        _send(token, to, amount);
        emit Swept(token, to, amount);
    }

    function transferOwnership(address to) external onlyOwner {
        pendingOwner = to;
        emit OwnershipTransferStarted(owner, to);
    }

    function acceptOwnership() external {
        if (msg.sender != pendingOwner || msg.sender == address(0)) revert NotPendingOwner();
        emit OwnershipTransferred(owner, msg.sender);
        owner = msg.sender;
        pendingOwner = address(0);
    }

    // ---- token helpers (tokens that return nothing, such as USDT, are handled) -----------------------------------

    function _balance(address token) private view returns (uint256) {
        if (token == NATIVE) return address(this).balance;
        if (token.code.length == 0) revert TransferFailed();
        (bool ok, bytes memory data) = token.staticcall(abi.encodeWithSelector(0x70a08231, address(this))); // balanceOf
        if (!ok || data.length < 32) revert TransferFailed();
        return abi.decode(data, (uint256));
    }

    function _pull(address token, address from, uint256 amount) private {
        if (token.code.length == 0) revert TransferFailed();
        (bool ok, bytes memory data) = token.call(abi.encodeWithSelector(0x23b872dd, from, address(this), amount)); // transferFrom
        if (!ok || (data.length != 0 && !abi.decode(data, (bool)))) revert TransferFailed();
    }

    function _send(address token, address to, uint256 amount) private {
        if (token == NATIVE) {
            (bool sent,) = to.call{value: amount}("");
            if (!sent) revert NativeSendFailed();
            return;
        }
        if (token.code.length == 0) revert TransferFailed();
        (bool ok, bytes memory data) = token.call(abi.encodeWithSelector(0xa9059cbb, to, amount)); // transfer
        if (!ok || (data.length != 0 && !abi.decode(data, (bool)))) revert TransferFailed();
    }

    function _approve(address token, address spender, uint256 amount) private {
        if (token.code.length == 0) revert ApproveFailed();
        (bool ok, bytes memory data) = token.call(abi.encodeWithSelector(0x095ea7b3, spender, amount)); // approve
        if (!ok || (data.length != 0 && !abi.decode(data, (bool)))) {
            // Tokens that refuse a non-zero approval over an existing one (USDT): reset first, then set
            (ok, data) = token.call(abi.encodeWithSelector(0x095ea7b3, spender, 0));
            if (!ok || (data.length != 0 && !abi.decode(data, (bool)))) revert ApproveFailed();
            if (amount > 0) {
                (ok, data) = token.call(abi.encodeWithSelector(0x095ea7b3, spender, amount));
                if (!ok || (data.length != 0 && !abi.decode(data, (bool)))) revert ApproveFailed();
            }
        }
    }
}
