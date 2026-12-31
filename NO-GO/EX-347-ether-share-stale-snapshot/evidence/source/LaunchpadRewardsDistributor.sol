// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {IPoolManager} from "@uniswap/v4-core/src/interfaces/IPoolManager.sol";
import {IUnlockCallback} from "@uniswap/v4-core/src/interfaces/callback/IUnlockCallback.sol";
import {PoolKey} from "@uniswap/v4-core/src/types/PoolKey.sol";
import {PoolId, PoolIdLibrary} from "@uniswap/v4-core/src/types/PoolId.sol";
import {Currency} from "@uniswap/v4-core/src/types/Currency.sol";
import {BalanceDelta} from "@uniswap/v4-core/src/types/BalanceDelta.sol";
import {SwapParams} from "@uniswap/v4-core/src/types/PoolOperation.sol";
import {StateLibrary} from "@uniswap/v4-core/src/libraries/StateLibrary.sol";
import {TickMath} from "@uniswap/v4-core/src/libraries/TickMath.sol";
import {FullMath} from "@uniswap/v4-core/src/libraries/FullMath.sol";

interface IERC20Minimal {
    function balanceOf(address account) external view returns (uint256);
    function transfer(address to, uint256 amount) external returns (bool);
}

interface IWETH9 {
    function withdraw(uint256 amount) external;
}

/// @title LaunchpadRewardsDistributor
/// @notice The per-token, pull-based ETH reward distributor for tokens launched from the Ether Share launchpad.
///
/// Nobody controls this contract. There is no admin, no owner, no pause switch and no upgrade path: once the
/// factory deploys it for a token, its rules are fixed forever and every function is either permissionless or
/// restricted to the holder it pays.
///
/// **Where the fees come from.** The token's trading tax lands here directly. Before graduation the bonding curve
/// sends its holder slice as plain ETH; after graduation the shared pool hook pays its holder slice in whichever
/// currency the swap's output side happens to be, so a fee can also arrive as WETH (a sell) or as the token itself
/// (a buy). Nothing here can redirect or withhold any part of it except the bounded gas rebate described below: every
/// other wei the contract ever counts is credited to holders.
///
/// **How holders get paid.**
/// - `harvest(minTokenSwapOut)` is callable by anyone. It swaps any token balance into WETH through the token's own
///   pool, unwraps all WETH to ETH, and credits the whole ETH increase to the shared reward-per-token accumulator.
///   Conversion always runs: there is no switch that can turn it off. The swap takes a caller-supplied minimum, checked
///   after the real swap executes, which protects the caller against a sandwich around their own `harvest()`.
///   `quoteTokenToWeth()` is a spot-price helper for choosing that floor.
/// - A holder is only credited from the moment they are registered: `sync()` (or anyone calling `syncFor` for an
///   ordinary wallet, which is what the keeper bot does). Credit is split pro rata by registered balance at the moment
///   of each harvest.
/// - `claim()` pays the caller their accrued ETH; `claimFor(holder)` and `claimForMany` let a keeper trigger payouts
///   for others, but the ETH always goes to the holder, never to the caller. All of them follow
///   checks-effects-interactions behind a reentrancy guard.
///
/// **Gas rebate (the keeper is repaid out of the holders' pool).** Running this contract costs gas, and someone has to
/// pay it. Whoever calls `harvest`, `claimFor` or `claimForMany` for OTHER people is repaid the gas they actually spent
/// on that call, in ETH, out of the very ETH being distributed: the rebate is taken from the harvested amount before
/// holders are credited, or from the holder's payout before it is sent. It is bounded three ways: it is never more than
/// the measured gas times the gas price (clamped to twice the block's base fee, so an inflated price cannot be used to
/// overcharge); it is never more than `GAS_REBATE_CAP_BPS` (10%) of the amount moved in that call; and it is never paid
/// on a holder's own `claim()` or on `sync`. So the most holders can ever lose is 10% of a distribution, and normally it
/// is a small fraction of a percent. Anyone can run the keeper and be repaid, so the system never depends on one bot.
/// Every rebate is announced with a `GasRebate` event.
///
/// **Why a third party may not register a contract.** A token balance sitting in a contract that cannot receive ETH
/// (the Uniswap PoolManager, the curve before graduation, this contract itself) would be credited its proportional
/// share of every harvest and `claimFor` could never pay it, locking that share forever and diluting every real
/// holder. So `syncFor` only registers ordinary wallets (including EIP-7702 delegated ones); a contract that really
/// does want rewards registers itself with `sync()`.
///
/// Token, WETH, PoolManager and pool key are immutable, set once at deploy.
contract LaunchpadRewardsDistributor is IUnlockCallback {
    using PoolIdLibrary for PoolKey;
    using StateLibrary for IPoolManager;

    IERC20Minimal public immutable token;
    address public immutable weth;
    IPoolManager public immutable poolManager;
    PoolKey public poolKey;
    PoolId public immutable poolId;

    /// @notice True if `token` (the token address) is `poolKey.currency0` -
    /// determined once at construction by comparing addresses, never
    /// assumed. Drives both the swap direction and the spot-price quote
    /// math below, so a real token/WETH ordering mistake here would be
    /// loud (the swap would simply fail), not silently wrong.
    bool public immutable tokenIsCurrency0;

    address private constant BURN_ADDRESS = 0x000000000000000000000000000000000000dEaD;
    uint256 private constant PRECISION = 1e18;
    uint256 private constant Q96 = 1 << 96;

    /// @notice Cumulative reward per registered token, scaled by PRECISION.
    /// Monotonically increasing - each harvest adds (amount * PRECISION) / totalRegisteredSupply.
    uint256 public rewardPerTokenStored;

    /// @notice Sum of every holder's currently-synced balance.
    uint256 public totalRegisteredSupply;

    /// @notice Running low-water mark of ETH already folded into
    /// rewardPerTokenStored (kept in lockstep with every payout too). Every
    /// harvest consumes its FULL delta unconditionally (see harvest() for
    /// why a "partial consumption" version was tried and reverted - it was
    /// a real bug, not an optimization). The gap between this and the live
    /// balance is what the next harvest accounts for, so ANY inflow (a
    /// curve fee, a converted hook fee, or a stray direct transfer) still
    /// gets picked up even if it arrived between two harvests with nobody
    /// registered yet.
    uint256 public lastAccountedBalance;

    /// @notice Each holder's last-synced token balance snapshot.
    mapping(address => uint256) public registeredBalance;

    /// @notice The value of rewardPerTokenStored at each holder's last settlement.
    mapping(address => uint256) public userRewardPerTokenPaid;

    /// @notice Rewards already settled but not yet claimed.
    mapping(address => uint256) public accruedRewards;

    uint256 private locked = 1;

    /// @notice The most a keeper can ever be repaid on one call: this share (in basis points) of the amount moved in
    /// that call. Fixed forever.
    uint256 public constant GAS_REBATE_CAP_BPS = 1_000;
    /// @dev Gas a call costs that happens outside the measured code (the 21,000 base, calldata, the final bookkeeping).
    uint256 private constant TX_OVERHEAD_GAS = 40_000;
    /// @dev The same per holder inside a batch, where the base cost is shared across the whole batch.
    uint256 private constant BATCH_ITEM_OVERHEAD_GAS = 12_000;

    /// @dev `ethAdded` is what was credited to HOLDERS: the harvested ETH minus the keeper's gas rebate (see `GasRebate`).
    event Harvested(address indexed caller, uint256 ethAdded);
    /// @dev The gas the caller spent on a harvest or a claim, repaid out of the holders' pool (see the header).
    event GasRebate(address indexed to, uint256 amount);
    event Synced(address indexed holder, uint256 oldBalance, uint256 newBalance);
    event Claimed(address indexed holder, uint256 amount);

    modifier nonReentrant() {
        require(locked == 1, "reentrant");
        locked = 2;
        _;
        locked = 1;
    }

    constructor(
        address _token,
        address _weth,
        address _poolManager,
        PoolKey memory _poolKey
    ) {
        require(_token != address(0) && _weth != address(0) && _poolManager != address(0), "zero address");

        address c0 = Currency.unwrap(_poolKey.currency0);
        address c1 = Currency.unwrap(_poolKey.currency1);
        require(
            (c0 == _token && c1 == _weth) || (c0 == _weth && c1 == _token),
            "pool key currencies must be token+weth"
        );

        token = IERC20Minimal(_token);
        weth = _weth;
        poolManager = IPoolManager(_poolManager);
        poolKey = _poolKey;
        poolId = _poolKey.toId();
        tokenIsCurrency0 = (c0 == _token);
    }

    // ── Harvest: convert everything held into ETH, credit the accumulator ──

    /// @notice Converts any token/WETH this contract holds into plain ETH,
    /// then folds the resulting ETH balance increase into the reward
    /// accumulator. Callable by anyone - there's nothing sensitive here, it
    /// only ever benefits registered holders, proportional to their synced
    /// balance.
    /// @param minTokenSwapOut Minimum WETH the token->WETH swap must
    /// return, checked only if there's a token balance to convert (ignored
    /// otherwise). Protects against a sandwich attack timed around this
    /// call - compute a safe floor off `quoteTokenToWeth()` plus your own
    /// slippage tolerance. Passing 0 skips the check, which is unsafe for
    /// a real caller when there's a nontrivial token balance sitting here.
    function harvest(uint256 minTokenSwapOut) external nonReentrant returns (uint256 ethAdded) {
        uint256 gasStart = gasleft();
        uint256 tokenBal = token.balanceOf(address(this));
        if (tokenBal > 0) {
            _swapTokenForWeth(tokenBal, minTokenSwapOut);
        }

        uint256 wethBal = IERC20Minimal(weth).balanceOf(address(this));
        if (wethBal > 0) {
            IWETH9(weth).withdraw(wethBal);
        }

        uint256 currentBalance = address(this).balance;
        if (currentBalance <= lastAccountedBalance) return 0;

        uint256 delta = currentBalance - lastAccountedBalance;
        if (totalRegisteredSupply == 0) {
            // Nobody to credit yet - leave the delta unaccounted so it's
            // picked up in full (not lost, not double-counted) once someone
            // registers and this is called again.
            return 0;
        }

        // Consume the FULL delta here, unconditionally - see the
        // `lastAccountedBalance` docs above and the original design's
        // history (project notes) for why a "partial consumption" variant
        // of this is a real, proven bug, not a cosmetic simplification.
        // No cut is taken here - the whole delta is credited to holders.
        // The only deduction: the caller's gas, capped at a tenth of this harvest. The rebate ETH leaves the pool BEFORE
        // holders are credited, so what is credited is exactly what remains. If paying it fails, it simply stays here
        // and the next harvest credits it to holders.
        uint256 rebate = _rebate(gasStart, delta, TX_OVERHEAD_GAS);
        lastAccountedBalance = currentBalance - rebate;
        ethAdded = delta - rebate;
        rewardPerTokenStored += (ethAdded * PRECISION) / totalRegisteredSupply;
        emit Harvested(msg.sender, ethAdded);
        _payRebate(msg.sender, rebate);
    }

    /// @notice Spot-price estimate of how much WETH `amountIn` token would
    /// fetch right now. NOT an exact quote - it reads the pool's current
    /// price and ignores this trade's own price impact (fine for small
    /// harvests, increasingly optimistic for large ones). Use it as a
    /// starting point for `harvest()`'s `minTokenSwapOut`, then apply your
    /// own slippage tolerance on top - don't pass this value back
    /// unmodified.
    function quoteTokenToWeth(uint256 amountIn) external view returns (uint256 amountOutEstimate) {
        (uint160 sqrtPriceX96,,,) = poolManager.getSlot0(poolId);
        if (tokenIsCurrency0) {
            // price (currency1/currency0) = WETH per token; amountOut = amountIn * price
            amountOutEstimate = FullMath.mulDiv(FullMath.mulDiv(amountIn, sqrtPriceX96, Q96), sqrtPriceX96, Q96);
        } else {
            // price (currency1/currency0) = token per WETH; amountOut = amountIn / price
            amountOutEstimate = FullMath.mulDiv(FullMath.mulDiv(amountIn, Q96, sqrtPriceX96), Q96, sqrtPriceX96);
        }
    }

    function _swapTokenForWeth(uint256 amountIn, uint256 minWethOut) internal returns (uint256 wethOut) {
        bytes memory result = poolManager.unlock(abi.encode(amountIn, minWethOut));
        wethOut = abi.decode(result, (uint256));
    }

    /// @dev PoolManager calls back into this exactly once, synchronously,
    /// from inside the `unlock()` call `_swapTokenForWeth` makes - the
    /// standard V4 unlock/callback pattern (the same one `PoolSwapTest`
    /// uses), not something this contract can be tricked into entering
    /// independently: gated on `msg.sender == poolManager`, and only ever
    /// invoked from our own `harvest()` call stack.
    function unlockCallback(bytes calldata data) external returns (bytes memory) {
        require(msg.sender == address(poolManager), "not pool manager");
        (uint256 amountIn, uint256 minWethOut) = abi.decode(data, (uint256, uint256));

        SwapParams memory params = SwapParams({
            zeroForOne: tokenIsCurrency0,
            amountSpecified: -int256(amountIn),
            sqrtPriceLimitX96: tokenIsCurrency0 ? TickMath.MIN_SQRT_PRICE + 1 : TickMath.MAX_SQRT_PRICE - 1
        });

        BalanceDelta delta = poolManager.swap(poolKey, params, "");

        int128 tokenDelta = tokenIsCurrency0 ? delta.amount0() : delta.amount1();
        int128 wethDeltaRaw = tokenIsCurrency0 ? delta.amount1() : delta.amount0();

        require(tokenDelta < 0, "unexpected token delta sign");
        uint256 tokenOwed = uint256(uint128(-tokenDelta));
        require(tokenOwed == amountIn, "unexpected token delta");

        require(wethDeltaRaw > 0, "unexpected weth delta");
        uint256 wethOwed = uint256(uint128(wethDeltaRaw));
        require(wethOwed >= minWethOut, "slippage");

        Currency tokenCurrency = Currency.wrap(address(token));
        poolManager.sync(tokenCurrency);
        require(IERC20Minimal(address(token)).transfer(address(poolManager), tokenOwed), "token transfer failed");
        poolManager.settle();

        poolManager.take(Currency.wrap(weth), address(this), wethOwed);

        return abi.encode(wethOwed);
    }

    // ── Holder registration and claiming (unchanged from original design) ──

    /// @notice Register (first call) or refresh (later calls) your tracked
    /// balance. Settles any reward owed under your OLD balance first, then
    /// starts tracking your current on-chain balance from this point.
    function sync() external {
        _sync(msg.sender);
    }

    /// @notice Same as sync(), but for another holder - the bot-friendly
    /// path. Callable by anyone, but ONLY for ordinary wallets: a third party
    /// may not register a contract, the zero address, or the burn address.
    ///
    /// Why: registering someone's balance is not always harmless. A GWEI
    /// balance sitting in a contract that cannot receive ETH - the Uniswap
    /// PoolManager (which holds the pooled liquidity, ~a fifth of supply),
    /// the curve before graduation (which holds nearly all of it), this
    /// contract itself - would, once registered, be credited its
    /// proportional share of every harvest, and `claimFor` could never pay
    /// it (the transfer reverts), so that share would be stuck forever,
    /// diluting every real holder. Found on the live sandbox: a stranger
    /// registered the PoolManager and 29% of the next harvest was credited
    /// to it. A contract that really does want rewards can still register
    /// itself by calling `sync()`.
    function syncFor(address holder) external {
        if (holder != msg.sender) {
            require(_isPlainAccount(holder), "contracts must sync themselves");
            require(holder != address(0) && holder != BURN_ADDRESS, "not a holder");
        }
        _sync(holder);
    }

    /// @dev True for an ordinary wallet: no code at all, OR an EIP-7702 delegated wallet. A 7702 account is a normal
    /// person's EOA that has pointed itself at a smart-account implementation; its own code is just the 23-byte
    /// designator 0xef0100 ++ <20-byte address>. Treating those as "contracts" would silently lock out every holder
    /// who has upgraded their wallet. This is safe: such an account could always register itself with `sync()`, so
    /// letting others do it for them adds no new way to cause harm. Any OTHER code is still a contract.
    function _isPlainAccount(address account) internal view returns (bool) {
        uint256 size = account.code.length;
        if (size == 0) return true;
        if (size != 23) return false;
        bytes memory c = account.code;
        return c[0] == 0xef && c[1] == 0x01 && c[2] == 0x00;
    }

    /// @notice Claim your accrued ETH. Does not re-sync your balance first -
    /// call sync() separately if your holdings have changed and you want
    /// that reflected before future harvests.
    function claim() external nonReentrant returns (uint256 amount) {
        return _claim(msg.sender, msg.sender, gasleft(), 0);
    }

    /// @notice Claim on behalf of `holder` - callable by anyone, but the ETH
    /// always pays out to `holder`, never to msg.sender. Lets a bot (or
    /// anyone) trigger payouts for other people at the caller's own gas
    /// expense; there is no way for the caller to benefit or redirect funds
    /// by calling this for someone else.
    function claimFor(address holder) external nonReentrant returns (uint256 amount) {
        return _claim(holder, msg.sender, gasleft(), TX_OVERHEAD_GAS);
    }

    /// @dev One holder's claim inside `claimForMany`, run as an external self-call so each holder gets its own gas cap,
    /// reentrancy guard and revert isolation. `rebateTo` is the batch's real caller (inside the self-call `msg.sender`
    /// is this contract). Only this contract can call it.
    function claimForBatchItem(address holder, address rebateTo) external nonReentrant returns (uint256 amount) {
        require(msg.sender == address(this), "batch only");
        return _claim(holder, rebateTo, gasleft(), BATCH_ITEM_OVERHEAD_GAS);
    }

    // ── Batch helpers for keepers ────────────────────────────────────
    //
    // Everything a keeper does is per holder, and at a large holder count the cost of a transaction per holder (its own
    // 21,000 gas base, its own signature, its own RPC round trips and receipt) dominates the actual work. These
    // functions do many holders in ONE transaction. They add no new powers and no new accounting: each holder is
    // handled by exactly the same internal logic as the single-holder function, and anything a single call would
    // REFUSE is skipped instead of aborting the whole batch, so one bad address can never block the others.

    /// @dev Gas each holder's ETH transfer may use inside `claimForMany`. Enough for a Safe or any ordinary smart
    /// wallet; a hostile receiver that burns gas can only burn this much per batch item, and only its own claim fails.
    uint256 public constant BATCH_CLAIM_GAS = 250_000;

    /// @notice Sync many holders at once (see `syncFor`). Skips, rather than reverts on, a holder `syncFor` would
    /// refuse: a contract (it must sync itself), the zero address, or the burn address.
    function syncForMany(address[] calldata holders) external {
        for (uint256 i = 0; i < holders.length; i++) {
            address holder = holders[i];
            if (holder != msg.sender) {
                if (!_isPlainAccount(holder) || holder == address(0) || holder == BURN_ADDRESS) continue;
            }
            _sync(holder);
        }
    }

    /// @notice Pay many holders their accrued ETH at once (see `claimFor`); each is paid to the holder, never to the
    /// caller. A holder with nothing to claim, or whose wallet refuses the ETH, is skipped.
    /// @return total the ETH paid out to holders across the whole batch (after each holder's share of the keeper's gas
    /// rebate), and `paid` how many holders received something
    function claimForMany(address[] calldata holders) external returns (uint256 total, uint256 paid) {
        for (uint256 i = 0; i < holders.length; i++) {
            // A holder must only ever be skipped because THEIR wallet failed, never because the transaction ran short of
            // gas: inside try/catch an under-funded call fails quietly, and gas estimation would happily settle on a gas
            // limit that pays only some of the batch. So refuse to continue unless this holder can get its full allowance.
            require(gasleft() > (BATCH_CLAIM_GAS * 64) / 63 + 20_000, "batch needs more gas");
            // an external self-call so each holder gets its own reentrancy guard, gas cap and revert isolation
            try this.claimForBatchItem{gas: BATCH_CLAIM_GAS}(holders[i], msg.sender) returns (uint256 amount) {
                total += amount;
                paid++;
            } catch {}
        }
    }

    /// @notice What a keeper needs to decide, for many holders in one read: the live token balance, the balance the
    /// distributor has on record, and what they could claim right now.
    function holdersInfo(address[] calldata holders)
        external
        view
        returns (uint256[] memory live, uint256[] memory registered, uint256[] memory owed)
    {
        live = new uint256[](holders.length);
        registered = new uint256[](holders.length);
        owed = new uint256[](holders.length);
        for (uint256 i = 0; i < holders.length; i++) {
            address h = holders[i];
            live[i] = token.balanceOf(h);
            registered[i] = registeredBalance[h];
            owed[i] = accruedRewards[h] + (registeredBalance[h] * (rewardPerTokenStored - userRewardPerTokenPaid[h])) / PRECISION;
        }
    }

    function _sync(address holder) internal {
        _settle(holder);

        uint256 oldBalance = registeredBalance[holder];
        uint256 newBalance = token.balanceOf(holder);

        totalRegisteredSupply = totalRegisteredSupply - oldBalance + newBalance;
        registeredBalance[holder] = newBalance;

        emit Synced(holder, oldBalance, newBalance);
    }

    /// @dev Pays `holder` what they are owed, less the keeper's gas rebate when someone else triggered it. Returns what
    /// the holder actually received. All state is settled before any ETH moves.
    function _claim(address holder, address caller, uint256 gasStart, uint256 overheadGas) internal returns (uint256 paidToHolder) {
        _settle(holder);

        uint256 amount = accruedRewards[holder];
        require(amount > 0, "nothing to claim");
        accruedRewards[holder] = 0;
        lastAccountedBalance -= amount;

        uint256 rebate = caller == holder ? 0 : _rebate(gasStart, amount, overheadGas);
        paidToHolder = amount - rebate;

        (bool ok, ) = holder.call{value: paidToHolder}("");
        require(ok, "transfer failed");

        emit Claimed(holder, paidToHolder);
        _payRebate(caller, rebate);
    }

    // ── Gas rebate ───────────────────────────────────────────────────

    /// @dev What the caller spent: gas used so far in this call (plus a fixed allowance for what happens outside the
    /// measured code) times the gas price, with the price clamped to twice the base fee. Never more than the cap.
    function _rebate(uint256 gasStart, uint256 amount, uint256 overheadGas) internal view returns (uint256) {
        uint256 maxPrice = 2 * block.basefee;
        // A node estimating gas usually simulates the call at a gas price of ZERO. With a zero price the rebate would be zero, the
        // payout below would be skipped, and the estimate would come out about 8% below what the real call needs (the payout is an
        // ETH transfer plus an event), so a wallet that sets the gas limit to the estimate runs out of gas. Pricing a zero-price
        // call at the base fee makes the estimate take the same path as the real call. A real transaction always has a price, so
        // nothing changes for it.
        uint256 price = tx.gasprice == 0 ? block.basefee : (tx.gasprice < maxPrice ? tx.gasprice : maxPrice);
        uint256 cost = (gasStart - gasleft() + overheadGas) * price;
        uint256 cap = (amount * GAS_REBATE_CAP_BPS) / 10_000;
        return cost < cap ? cost : cap;
    }

    /// @dev Best effort: a caller that cannot receive ETH simply forgoes the rebate (the ETH stays here and is credited
    /// to holders at the next harvest). It can never block a harvest or a claim.
    function _payRebate(address to, uint256 amount) internal {
        if (amount == 0) return;
        (bool ok, ) = to.call{value: amount}("");
        if (ok) emit GasRebate(to, amount);
    }

    /// @notice View-only: what `holder` could claim right now, based on
    /// their last-synced balance (does not account for un-synced balance
    /// changes or un-harvested fee balances).
    function claimable(address holder) external view returns (uint256) {
        uint256 pending = (registeredBalance[holder] *
            (rewardPerTokenStored - userRewardPerTokenPaid[holder])) / PRECISION;
        return accruedRewards[holder] + pending;
    }

    function _settle(address holder) internal {
        uint256 pending = (registeredBalance[holder] *
            (rewardPerTokenStored - userRewardPerTokenPaid[holder])) / PRECISION;
        if (pending > 0) accruedRewards[holder] += pending;
        userRewardPerTokenPaid[holder] = rewardPerTokenStored;
    }

    /// @dev Accepts the plain ETH transfer from the curve's fee split and
    /// from unwrapping WETH.
    receive() external payable {}

    /// @dev Belt-and-braces alongside receive(): accepts ETH even if it
    /// ever arrives with non-empty calldata.
    fallback() external payable {}
}
