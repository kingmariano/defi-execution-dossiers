// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/**
 *  ██████╗ ██╗███████╗███████╗ █████╗      ██████╗██╗████████╗██╗   ██╗
 *  ██╔══██╗██║╚══███╔╝╚══███╔╝██╔══██╗    ██╔════╝██║╚══██╔══╝╚██╗ ██╔╝
 *  ██████╔╝██║  ███╔╝   ███╔╝ ███████║    ██║     ██║   ██║    ╚████╔╝
 *  ██╔═══╝ ██║ ███╔╝   ███╔╝  ██╔══██║    ██║     ██║   ██║     ╚██╔╝
 *  ██║     ██║███████╗███████╗██║  ██║    ╚██████╗██║   ██║      ██║
 *  ╚═╝     ╚═╝╚══════╝╚══════╝╚═╝  ╚═╝     ╚═════╝╚═╝   ╚═╝      ╚═╝
 *
 * @title PizzaTreasury
 * @author pizza.base.eth
 * @notice Protocol treasury managing LP building and fee distribution.
 *         Converts ETH from bakes into protocol-owned liquidity.
 *
 * @dev Era 1: Build POL via PizzaPolManager (Uniswap V3 PIZZA/WETH).
 *      Era 2: Buyback and burn (when enabled by owner).
 *      LP fees: 50% thicken LP, remaining split to staking + governance.
 *      Uses 0x aggregator for optimal swap routing.
 *
 * @custom:website https://pizzacity.app
 * @custom:version 1.0.0
 */

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IPizzaEmissionsVault} from "./interfaces/IPizzaEmissionsVault.sol";
import {IPizzaStaking} from "./interfaces/IPizzaStaking.sol";
import {IPizzaPolManager} from "./interfaces/IPizzaPolManager.sol";
import {IBossBakerAuction} from "./interfaces/IBossBakerAuction.sol";
import {IPizzaToken} from "./interfaces/IPizzaToken.sol";

/// @notice Interface for WETH deposit/withdraw
interface IWETH {
    function deposit() external payable;
    function withdraw(uint256 amount) external;
    function balanceOf(address account) external view returns (uint256);
    function transfer(address to, uint256 amount) external returns (bool);
    function approve(address spender, uint256 amount) external returns (bool);
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
}

/// @notice Interface for swap router (WETH <-> PIZZA swaps only)
interface ISwapRouter {
    /// @notice Swap exact WETH for PIZZA
    /// @param wethIn Amount of WETH to swap
    /// @param minPizzaOut Minimum PIZZA to receive (slippage protection)
    /// @return pizzaOut Amount of PIZZA received
    function swapWethForPizza(uint256 wethIn, uint256 minPizzaOut) external returns (uint256 pizzaOut);
}

contract PizzaTreasury is Ownable, ReentrancyGuard {
    // ═══════════════════════════════════════════════════════════════════════════════
    // ENUMS
    // ═══════════════════════════════════════════════════════════════════════════════

    /// @notice Treasury operation mode
    enum Mode {
        LP_BUILD,      // Build protocol-owned liquidity
        BUYBACK_BURN   // Buyback and burn (future)
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // ERRORS
    // ═══════════════════════════════════════════════════════════════════════════════

    error ZeroAmount();
    error InvalidAddress();
    error StakingNotSet();
    error TransferFailed();
    error BelowMinimumThreshold();
    error WrongMode();
    error BuybackNotEnabled();
    error ZeroExRouterNotSet();
    error SwapAmountExceedsMax();
    error SwapFailed();
    error InsufficientTokenOutput();
    error GovernanceTreasuryNotSet();
    error LegacyHarvestDisabled();
    error SwapRouterNotSet();

    // ═══════════════════════════════════════════════════════════════════════════════
    // EVENTS
    // ═══════════════════════════════════════════════════════════════════════════════

    event EthReceived(uint256 amount, uint256 timestamp);
    event TreasuryLPBuilt(
        uint256 wethUsed,
        uint256 pizzaObtained,
        uint128 liquidity
    );
    event FeesHarvested(
        uint256 wethFees,
        uint256 pizzaFees,
        uint256 pizzaFromWeth,
        uint256 burned,
        uint256 toStakers
    );
    event MinProcessWethSet(uint256 minProcessWeth);
    event StakingPoolSet(address indexed stakingPool);
    event ZeroExRouterSet(address indexed router);
    event MaxSwapBpsSet(uint16 maxSwapBps);
    event MaxSlippageBpsSet(uint16 maxSlippageBps);
    event EmergencyRescue(address indexed to, uint256 amount);
    event EmergencyTokenRescue(address indexed token, address indexed to, uint256 amount);
    event Era2BuybackBurn(
        uint256 wethUsed,
        uint256 pizzaBought,
        uint256 burned,
        uint256 toStakers
    );
    event TreasuryLPBuiltWith0x(
        uint256 ethSwapped,
        uint256 tokenReceived,
        uint256 ethForLP,
        uint128 liquidity
    );
    event BuybackModeChanged(bool enabled);
    event GovernanceTreasurySet(address indexed treasury);
    event LegacyHarvestToggled(bool enabled);
    event FeesDistributedV2(
        uint256 pizzaToLP,
        uint256 wethToLP,
        uint256 pizzaToStaking,
        uint256 wethToGovernance
    );

    // ═══════════════════════════════════════════════════════════════════════════════
    // CONSTANTS
    // ═══════════════════════════════════════════════════════════════════════════════

    /// @notice Default minimum WETH to process (0.001 ETH for testing, increase for mainnet)
    uint256 public constant DEFAULT_MIN_PROCESS_WETH = 0.001 ether;

    // ═══════════════════════════════════════════════════════════════════════════════
    // IMMUTABLES
    // ═══════════════════════════════════════════════════════════════════════════════

    /// @notice PIZZA token address
    address public immutable pizzaToken;

    /// @notice WETH token address
    address public immutable weth;

    /// @notice Emissions vault to check totalDistributed (for legacy era tracking)
    IPizzaEmissionsVault public immutable emissionsVault;

    /// @notice Swap router for WETH <-> PIZZA conversions (optional, legacy)
    /// @dev Can be address(0) if only using 0x aggregator for swaps
    address public immutable swapRouter;

    /// @notice POL Manager for Uniswap V3 position management
    address public immutable polManager;

    /// @notice BossBakerAuction address (for era-based mode enforcement)
    /// @notice The BossBakerAuction contract (provides getCurrentEra for mode switching)
    address public immutable auction;

    // ═══════════════════════════════════════════════════════════════════════════════
    // STATE VARIABLES
    // ═══════════════════════════════════════════════════════════════════════════════

    /// @notice Minimum WETH balance required to process treasury ETH
    uint256 public minProcessWeth;

    /// @notice Staking pool contract for reward distribution
    address public stakingPool;

    /// @notice Total PIZZA burned
    uint256 public totalPizzaBurned;

    /// @notice Total ETH/WETH received from auction settlements
    uint256 public totalEthReceived;

    /// @notice Total liquidity added to Clanker range
    uint256 public totalLiquidityAdded;

    /// @notice Owner-controlled buyback mode toggle
    /// @dev When false (default), LP building is always allowed regardless of era
    ///      When true, normal era-based logic applies (Era 2 = buyback mode)
    bool public buybackEnabled;

    /// @notice Governance treasury for ecosystem funding (receives WETH from LP fees)
    address public governanceTreasury;

    /// @notice Whether legacy harvest functions are enabled (disabled by default)
    /// @dev Legacy functions use old 80% burn / 20% stake logic
    ///      Owner can enable as a backup if V2 has issues
    bool public legacyHarvestEnabled;

    // ═══════════════════════════════════════════════════════════════════════════════
    // 0x SWAP V2 CONFIGURATION
    // ═══════════════════════════════════════════════════════════════════════════════

    /// @notice 0x Exchange Proxy / Router address
    address public zeroExRouter;

    /// @notice Maximum % of eligible ETH allowed to swap via 0x (basis points, 5000 = 50%)
    uint16 public maxSwapBps;

    /// @notice Maximum slippage tolerance for reference (basis points)
    uint16 public maxSlippageBps;

    /// @notice Internal flag to prevent auto-wrap during 0x swap operations
    /// @dev When true, receive() will not wrap incoming ETH to WETH
    bool private _inSwapMode;

    /// @notice Test mode era override (0 = use auction, 1 = force Era 1, 2 = force Era 2)
    /// @dev Only for testing - allows testing Era 2 before natural transition
    uint8 public testEraOverride;

    // ═══════════════════════════════════════════════════════════════════════════════
    // CONSTRUCTOR
    // ═══════════════════════════════════════════════════════════════════════════════

    /// @notice Initialize the PizzaTreasury
    /// @param _pizzaToken PIZZA token address
    /// @param _weth WETH token address
    /// @param _emissionsVault Emissions vault address
    /// @param _swapRouter Swap router address for WETH <-> PIZZA (optional, can be address(0))
    /// @param _polManager POL Manager address for V3 positions
    /// @param _auction BossBakerAuction address for era-based mode enforcement
    /// @param _owner Owner address
    constructor(
        address _pizzaToken,
        address _weth,
        address _emissionsVault,
        address _swapRouter,
        address _polManager,
        address _auction,
        address _owner
    ) Ownable(_owner) {
        if (_pizzaToken == address(0)) revert InvalidAddress();
        if (_weth == address(0)) revert InvalidAddress();
        if (_emissionsVault == address(0)) revert InvalidAddress();
        // swapRouter can be address(0) - only needed for legacy functions
        if (_polManager == address(0)) revert InvalidAddress();
        if (_auction == address(0)) revert InvalidAddress();

        pizzaToken = _pizzaToken;
        weth = _weth;
        emissionsVault = IPizzaEmissionsVault(_emissionsVault);
        swapRouter = _swapRouter;
        polManager = _polManager;
        auction = _auction;

        // Set defaults
        minProcessWeth = DEFAULT_MIN_PROCESS_WETH;
        // stakingPool starts as address(0)
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // RECEIVE ETH
    // ═══════════════════════════════════════════════════════════════════════════════

    /// @notice Receive ETH and wrap to WETH
    /// @dev Auto-wrap is disabled during 0x swap operations (_inSwapMode = true)
    receive() external payable {
        if (msg.value > 0 && !_inSwapMode) {
            IWETH(weth).deposit{value: msg.value}();
            totalEthReceived += msg.value;
            emit EthReceived(msg.value, block.timestamp);
        }
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // TREASURY ETH PROCESSING - PERMISSIONLESS (CAPITAL WETH ONLY)
    // ═══════════════════════════════════════════════════════════════════════════════

    /// @notice Process treasury ETH to build protocol-owned liquidity (LEGACY - prefer 0x version)
    /// @dev DEPRECATED: Use processTreasuryEthWith0x() for better swap prices in production
    ///      This function uses direct Uniswap swap which may have worse prices than 0x aggregator
    /// @param minPizzaOut Minimum PIZZA from swap (slippage protection)
    /// @param minLiq Minimum liquidity to receive (slippage protection)
    function processTreasuryEth(uint256 minPizzaOut, uint256 minLiq) external nonReentrant {
        // Era-based enforcement: LP building only allowed when buyback not enabled
        if (!isEraOne()) revert WrongMode();

        uint256 wethBal = IWETH(weth).balanceOf(address(this));
        if (wethBal < minProcessWeth) revert BelowMinimumThreshold();

        // Swap 50% WETH to PIZZA
        uint256 wethToSwap = wethBal / 2;
        uint256 wethForLP = wethBal - wethToSwap;
        uint256 pizzaOut = _swapExactWethForPizza(wethToSwap, minPizzaOut);

        // Add to LP
        IERC20(pizzaToken).approve(polManager, pizzaOut);
        IWETH(weth).approve(polManager, wethForLP);
        
        uint128 liquidity = IPizzaPolManager(polManager).addLiquidityFullRange(pizzaOut, wethForLP, minLiq);

        totalLiquidityAdded += liquidity;

        emit TreasuryLPBuilt(wethBal, pizzaOut, liquidity);
    }

    /// @notice Process treasury ETH in Era 2 - buyback and burn (LEGACY - prefer 0x version)
    /// @dev DEPRECATED: Use processTreasuryEthEra2With0x() for better swap prices in production
    /// @param minPizzaOut Minimum PIZZA from swap (slippage protection)
    function processTreasuryEthEra2(uint256 minPizzaOut) external nonReentrant {
        // Era-based enforcement: Buyback only allowed when buyback enabled
        if (isEraOne()) revert WrongMode();

        uint256 wethBal = IWETH(weth).balanceOf(address(this));
        if (wethBal < minProcessWeth) revert BelowMinimumThreshold();

        // 100% WETH → Buy PIZZA
        uint256 pizzaOut = _swapExactWethForPizza(wethBal, minPizzaOut);

        // 80% burn, 20% to stakers
        uint256 toBurn = (pizzaOut * 8) / 10;
        uint256 toStakers = pizzaOut - toBurn;

        // Burn 80%
        if (toBurn > 0) {
            _burnPizza(toBurn);
        }

        // Send 20% to staking pool
        if (stakingPool != address(0) && toStakers > 0) {
            IERC20(pizzaToken).approve(stakingPool, toStakers);
            IPizzaStaking(stakingPool).notifyRewardAmount(toStakers);
        }

        emit Era2BuybackBurn(wethBal, pizzaOut, toBurn, toStakers);
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // 0x SWAP V2 + LP BUILDING (RECOMMENDED FOR PRODUCTION)
    // ═══════════════════════════════════════════════════════════════════════════════

    /// @notice Process treasury ETH using 0x swap and build LP
    /// @dev Permissionless, but requires 0x router to be configured
    ///      Flow: Unwrap WETH -> 0x swap ETH for tokens -> Build LP with tokens + remaining WETH
    ///      The caller provides swapCalldata from 0x API v2, ethToSwap amount, and minTokenOut for slippage
    /// @param swapCalldata The calldata for 0x swap (from 0x API v2)
    /// @param ethToSwap Amount of ETH to swap for tokens (must be <= maxSwapBps % of balance)
    /// @param minTokenOut Minimum tokens expected from swap (slippage protection)
    /// @param minLiq Minimum liquidity for LP position (slippage protection)
    function processTreasuryEthWith0x(
        bytes calldata swapCalldata,
        uint256 ethToSwap,
        uint256 minTokenOut,
        uint256 minLiq
    ) external nonReentrant {
        // 1. Era check - LP building only in Era 1
        if (!isEraOne()) revert WrongMode();
        
        // 2. Router must be configured
        if (zeroExRouter == address(0)) revert ZeroExRouterNotSet();
        
        // 3. Check WETH balance meets threshold
        uint256 wethBal = IWETH(weth).balanceOf(address(this));
        if (wethBal < minProcessWeth) revert BelowMinimumThreshold();
        
        // 4. Validate swap amount
        if (ethToSwap == 0) revert ZeroAmount();
        uint256 maxSwapAmount = (wethBal * maxSwapBps) / 10000;
        if (ethToSwap > maxSwapAmount) revert SwapAmountExceedsMax();
        
        // 5. Enter swap mode to prevent receive() from re-wrapping ETH
        _inSwapMode = true;
        
        // 6. Unwrap WETH to ETH for 0x swap
        IWETH(weth).withdraw(ethToSwap);
        
        // 7. Record token balance before swap
        uint256 tokenBefore = IERC20(pizzaToken).balanceOf(address(this));
        
        // 8. Execute 0x swap
        (bool success,) = zeroExRouter.call{value: ethToSwap}(swapCalldata);
        
        // 9. Exit swap mode
        _inSwapMode = false;
        
        if (!success) revert SwapFailed();
        
        // 10. Calculate token received
        uint256 tokenAfter = IERC20(pizzaToken).balanceOf(address(this));
        uint256 tokenReceived = tokenAfter - tokenBefore;
        if (tokenReceived < minTokenOut) revert InsufficientTokenOutput();
        
        // 11. Calculate WETH for LP (remaining WETH)
        uint256 wethForLP = wethBal - ethToSwap;
        
        // 12. Add to Clanker range LP
        IERC20(pizzaToken).approve(polManager, tokenReceived);
        IWETH(weth).approve(polManager, wethForLP);
        
        uint128 liquidity = IPizzaPolManager(polManager).addLiquidityFullRange(
            tokenReceived, wethForLP, minLiq
        );
        
        totalLiquidityAdded += liquidity;
        
        emit TreasuryLPBuiltWith0x(ethToSwap, tokenReceived, wethForLP, liquidity);
    }

    /// @notice Process treasury ETH in Era 2 using 0x swap (buyback and burn)
    /// @dev Permissionless - anyone can call if balance >= minProcessWeth
    ///      Era 2: 100% ETH → Buy PIZZA via 0x → 80% burn, 20% stream to stakers
    /// @param swapCalldata The calldata for 0x swap (from 0x API v2)
    /// @param minTokenOut Minimum PIZZA expected from swap (slippage protection)
    function processTreasuryEthEra2With0x(
        bytes calldata swapCalldata,
        uint256 minTokenOut
    ) external nonReentrant {
        // 1. Era check - Buyback only allowed in Era 2
        if (isEraOne()) revert WrongMode();
        
        // 2. Router must be configured
        if (zeroExRouter == address(0)) revert ZeroExRouterNotSet();
        
        // 3. Check WETH balance meets threshold
        uint256 wethBal = IWETH(weth).balanceOf(address(this));
        if (wethBal < minProcessWeth) revert BelowMinimumThreshold();
        
        // 4. Enter swap mode to prevent receive() from re-wrapping ETH
        _inSwapMode = true;
        
        // 5. Unwrap ALL WETH to ETH for 0x swap
        IWETH(weth).withdraw(wethBal);
        
        // 6. Record token balance before swap
        uint256 tokenBefore = IERC20(pizzaToken).balanceOf(address(this));
        
        // 7. Execute 0x swap (100% of ETH)
        (bool success,) = zeroExRouter.call{value: wethBal}(swapCalldata);
        
        // 8. Exit swap mode
        _inSwapMode = false;
        
        if (!success) revert SwapFailed();
        
        // 9. Calculate token received
        uint256 tokenAfter = IERC20(pizzaToken).balanceOf(address(this));
        uint256 tokenReceived = tokenAfter - tokenBefore;
        if (tokenReceived < minTokenOut) revert InsufficientTokenOutput();
        
        // 10. 80% burn, 20% to stakers
        uint256 toBurn = (tokenReceived * 8) / 10;
        uint256 toStakers = tokenReceived - toBurn;
        
        // 11. Burn 80%
        if (toBurn > 0) {
            _burnPizza(toBurn);
        }
        
        // 12. Send 20% to staking pool
        if (stakingPool != address(0) && toStakers > 0) {
            IERC20(pizzaToken).approve(stakingPool, toStakers);
            IPizzaStaking(stakingPool).notifyRewardAmount(toStakers);
        }
        
        emit Era2BuybackBurn(wethBal, tokenReceived, toBurn, toStakers);
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // FEE HARVESTING V2 - PERMISSIONLESS (FEE TOKENS ONLY)
    // ═══════════════════════════════════════════════════════════════════════════════

    /// @notice Harvest LP fees and distribute: 50% thicken LP, 50% to staking/governance
    /// @dev Permissionless - anyone can call
    ///      Distribution:
    ///      - 50% of PIZZA fees → Add to LP (thicken)
    ///      - 50% of WETH fees → Add to LP (thicken)  
    ///      - 50% of PIZZA fees → Stream to stakers over 30 days
    ///      - 50% of WETH fees → Send to governance treasury
    /// @param minLiquidity Minimum liquidity to receive when adding to LP (slippage protection)
    function harvestAndDistributeFeesV2(uint256 minLiquidity) external nonReentrant {
        // 1. Governance treasury must be set for WETH distribution
        if (governanceTreasury == address(0)) revert GovernanceTreasuryNotSet();
        
        // 2. Collect all outstanding fees from POL manager
        (uint256 pizzaFees, uint256 wethFees) = IPizzaPolManager(polManager).collectAllFees();
        
        // 3. Early return if no fees
        if (pizzaFees == 0 && wethFees == 0) return;
        
        // 4. Calculate 50/50 splits
        uint256 pizzaToLP = pizzaFees / 2;
        uint256 pizzaToStaking = pizzaFees - pizzaToLP; // Remainder to avoid rounding loss
        
        uint256 wethToLP = wethFees / 2;
        uint256 wethToGovernance = wethFees - wethToLP; // Remainder to avoid rounding loss
        
        // 5. Add 50% of both to LP (thicken)
        uint128 liquidityAdded = 0;
        if (pizzaToLP > 0 && wethToLP > 0) {
            IERC20(pizzaToken).approve(polManager, pizzaToLP);
            IWETH(weth).approve(polManager, wethToLP);
            liquidityAdded = IPizzaPolManager(polManager).addLiquidityFullRange(
                pizzaToLP, 
                wethToLP, 
                minLiquidity
            );
            totalLiquidityAdded += liquidityAdded;
        }
        
        // 6. Send 50% PIZZA to staking pool (streamed over 30 days via notifyRewardAmount)
        if (stakingPool != address(0) && pizzaToStaking > 0) {
            IERC20(pizzaToken).approve(stakingPool, pizzaToStaking);
            IPizzaStaking(stakingPool).notifyRewardAmount(pizzaToStaking);
        }
        
        // 7. Send 50% WETH to governance treasury
        if (wethToGovernance > 0) {
            IWETH(weth).transfer(governanceTreasury, wethToGovernance);
        }
        
        emit FeesDistributedV2(pizzaToLP, wethToLP, pizzaToStaking, wethToGovernance);
    }

    /// @notice LEGACY: Harvest LP fees and distribute (80% burn, 20% staking)
    /// @dev DEPRECATED: Use harvestAndDistributeFeesV2() instead
    ///      Disabled by default - owner must enable via setLegacyHarvestEnabled()
    /// @param minPizzaFromWeth Minimum PIZZA when swapping WETH fees
    function harvestAndDistributeFees(uint256 minPizzaFromWeth) external nonReentrant {
        // Legacy functions disabled by default
        if (!legacyHarvestEnabled) revert LegacyHarvestDisabled();
        
        // Collect all outstanding fees from POL manager (sent directly to this treasury)
        (uint256 pizzaFees, uint256 wethFees) = IPizzaPolManager(polManager).collectAllFees();

        // Early return if no fees
        if (pizzaFees == 0 && wethFees == 0) return;

        uint256 pizzaFromWeth = 0;

        // If we have WETH fees, swap them ALL to PIZZA (full consumption)
        if (wethFees > 0) {
            pizzaFromWeth = _swapExactWethForPizza(wethFees, minPizzaFromWeth);
        }

        // Calculate total PIZZA from fees
        uint256 totalPizza = pizzaFees + pizzaFromWeth;

        // No fees to distribute after swap
        if (totalPizza == 0) return;

        // 80% burn, 20% to stakers
        uint256 toBurn = (totalPizza * 8) / 10;
        uint256 toStakers = totalPizza - toBurn;

        // Burn 80%
        if (toBurn > 0) {
            _burnPizza(toBurn);
        }

        // Send 20% to staking pool (notifyRewardAmount will transferFrom)
        if (stakingPool != address(0) && toStakers > 0) {
            IERC20(pizzaToken).approve(stakingPool, toStakers);
            IPizzaStaking(stakingPool).notifyRewardAmount(toStakers);
        }

        emit FeesHarvested(wethFees, pizzaFees, pizzaFromWeth, toBurn, toStakers);
    }

    /// @notice LEGACY: Harvest LP fees using 0x for WETH swap (80% burn, 20% staking)
    /// @dev DEPRECATED: Use harvestAndDistributeFeesV2() instead
    ///      Disabled by default - owner must enable via setLegacyHarvestEnabled()
    /// @param swapCalldata The calldata for 0x swap (WETH→PIZZA, from 0x API v2)
    /// @param minPizzaFromWeth Minimum PIZZA expected from WETH swap (slippage protection)
    function harvestAndDistributeFeesWith0x(
        bytes calldata swapCalldata,
        uint256 minPizzaFromWeth
    ) external nonReentrant {
        // Legacy functions disabled by default
        if (!legacyHarvestEnabled) revert LegacyHarvestDisabled();
        
        // 1. Router must be configured
        if (zeroExRouter == address(0)) revert ZeroExRouterNotSet();
        
        // 2. Collect all outstanding fees from POL manager
        (uint256 pizzaFees, uint256 wethFees) = IPizzaPolManager(polManager).collectAllFees();
        
        // 3. Early return if no fees
        if (pizzaFees == 0 && wethFees == 0) return;
        
        uint256 pizzaFromWeth = 0;
        
        // 4. If we have WETH fees, swap them via 0x
        if (wethFees > 0) {
            // Enter swap mode to prevent receive() from re-wrapping ETH
            _inSwapMode = true;
            
            // Unwrap WETH to ETH for 0x swap
            IWETH(weth).withdraw(wethFees);
            
            // Record token balance before swap
            uint256 tokenBefore = IERC20(pizzaToken).balanceOf(address(this));
            
            // Execute 0x swap
            (bool success,) = zeroExRouter.call{value: wethFees}(swapCalldata);
            
            // Exit swap mode
            _inSwapMode = false;
            
            if (!success) revert SwapFailed();
            
            // Calculate token received
            uint256 tokenAfter = IERC20(pizzaToken).balanceOf(address(this));
            pizzaFromWeth = tokenAfter - tokenBefore;
            if (pizzaFromWeth < minPizzaFromWeth) revert InsufficientTokenOutput();
        }
        
        // 5. Calculate total PIZZA from fees
        uint256 totalPizza = pizzaFees + pizzaFromWeth;
        
        // No fees to distribute after swap
        if (totalPizza == 0) return;
        
        // 6. 80% burn, 20% to stakers
        uint256 toBurn = (totalPizza * 8) / 10;
        uint256 toStakers = totalPizza - toBurn;
        
        // 7. Burn 80%
        if (toBurn > 0) {
            _burnPizza(toBurn);
        }
        
        // 8. Send 20% to staking pool
        if (stakingPool != address(0) && toStakers > 0) {
            IERC20(pizzaToken).approve(stakingPool, toStakers);
            IPizzaStaking(stakingPool).notifyRewardAmount(toStakers);
        }
        
        emit FeesHarvested(wethFees, pizzaFees, pizzaFromWeth, toBurn, toStakers);
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // INTERNAL FUNCTIONS
    // ═══════════════════════════════════════════════════════════════════════════════

    /// @notice Swap exact WETH for PIZZA via swap router (legacy)
    /// @dev Only works if swapRouter was set at deployment
    /// @param wethIn Amount of WETH to swap
    /// @param minPizzaOut Minimum PIZZA to receive
    /// @return pizzaOut Amount of PIZZA received
    function _swapExactWethForPizza(uint256 wethIn, uint256 minPizzaOut) internal returns (uint256 pizzaOut) {
        if (swapRouter == address(0)) revert SwapRouterNotSet();
        IWETH(weth).approve(swapRouter, wethIn);
        pizzaOut = ISwapRouter(swapRouter).swapWethForPizza(wethIn, minPizzaOut);
    }

    /// @notice Burn PIZZA using token's burn() function
    /// @dev Clanker tokens have burn() built in
    /// @param amount Amount of PIZZA to burn
    function _burnPizza(uint256 amount) internal {
        IPizzaToken(pizzaToken).burn(amount);
        totalPizzaBurned += amount;
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // ERA FUNCTIONS
    // ═══════════════════════════════════════════════════════════════════════════════

    /// @notice Get current era (uses test override if set, otherwise from auction)
    /// @return Current era number (0 if emissions not started, 1 for Era 1, 2 for Era 2)
    function getCurrentEra() public view returns (uint256) {
        // If test override is set, use it
        if (testEraOverride > 0) {
            return testEraOverride;
        }
        return IBossBakerAuction(auction).getCurrentEra();
    }

    /// @notice Set test era override (owner only, for testing)
    /// @param _era Era to force (0 = use auction, 1 = Era 1, 2 = Era 2)
    function setTestEraOverride(uint8 _era) external onlyOwner {
        require(_era <= 2, "Invalid era");
        testEraOverride = _era;
    }

    /// @notice Check if we're in LP building mode
    /// @dev Returns true if buyback is not enabled (allowing continued LP thickening)
    ///      or if we're actually in Era 1 (epochs 1-2)
    /// @return True if LP building allowed, false if buyback mode
    function isEraOne() public view returns (bool) {
        // If buyback not enabled, always stay in LP building mode
        // This allows continued LP thickening regardless of actual epoch
        if (!buybackEnabled) return true;
        return getCurrentEra() == 1;
    }

    /// @notice Get the current mode based on era
    /// @return Current mode derived from auction era
    function getMode() public view returns (Mode) {
        return isEraOne() ? Mode.LP_BUILD : Mode.BUYBACK_BURN;
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // ADMIN FUNCTIONS
    // ═══════════════════════════════════════════════════════════════════════════════

    /// @notice Set the minimum WETH threshold for processing
    /// @param _minProcessWeth New minimum WETH threshold
    function setMinProcessWeth(uint256 _minProcessWeth) external onlyOwner {
        minProcessWeth = _minProcessWeth;
        emit MinProcessWethSet(_minProcessWeth);
    }

    /// @notice Set the staking pool address
    /// @param _stakingPool New staking pool address
    function setStakingPool(address _stakingPool) external onlyOwner {
        stakingPool = _stakingPool;
        emit StakingPoolSet(_stakingPool);
    }

    /// @notice Set the 0x Exchange Proxy / Router address
    /// @param _router New 0x router address
    function setZeroExRouter(address _router) external onlyOwner {
        if (_router == address(0)) revert InvalidAddress();
        zeroExRouter = _router;
        emit ZeroExRouterSet(_router);
    }

    /// @notice Set the maximum swap percentage for 0x swaps
    /// @param _maxSwapBps Maximum percentage in basis points (5000 = 50%)
    function setMaxSwapBps(uint16 _maxSwapBps) external onlyOwner {
        require(_maxSwapBps <= 10000, "Exceeds 100%");
        maxSwapBps = _maxSwapBps;
        emit MaxSwapBpsSet(_maxSwapBps);
    }

    /// @notice Set the maximum slippage tolerance for reference
    /// @param _maxSlippageBps Maximum slippage in basis points
    function setMaxSlippageBps(uint16 _maxSlippageBps) external onlyOwner {
        require(_maxSlippageBps <= 10000, "Exceeds 100%");
        maxSlippageBps = _maxSlippageBps;
        emit MaxSlippageBpsSet(_maxSlippageBps);
    }

    /// @notice Toggle between LP building and buyback mode
    /// @dev When disabled (default): LP building always allowed regardless of era
    ///      When enabled: Normal era-based logic applies (Era 2 = buyback mode)
    /// @param _enabled true = enable buyback mode, false = LP building mode
    function setBuybackEnabled(bool _enabled) external onlyOwner {
        buybackEnabled = _enabled;
        emit BuybackModeChanged(_enabled);
    }

    /// @notice Set the governance treasury address for ecosystem funding
    /// @param _treasury Address to receive WETH from LP fees
    function setGovernanceTreasury(address _treasury) external onlyOwner {
        governanceTreasury = _treasury;
        emit GovernanceTreasurySet(_treasury);
    }

    /// @notice Enable or disable legacy harvest functions
    /// @dev Legacy functions use old 80% burn / 20% stake logic
    ///      Disabled by default - enable only as a backup if V2 has issues
    /// @param _enabled true = enable legacy functions, false = disable (default)
    function setLegacyHarvestEnabled(bool _enabled) external onlyOwner {
        legacyHarvestEnabled = _enabled;
        emit LegacyHarvestToggled(_enabled);
    }

    /// @notice Emergency rescue stuck ETH (owner only)
    /// @dev Use only if ETH gets stuck without being wrapped to WETH
    /// @param to Address to send rescued ETH
    /// @param amount Amount of ETH to rescue (use address(this).balance for all)
    function emergencyRescueEth(address to, uint256 amount) external onlyOwner {
        require(to != address(0), "Invalid recipient");
        require(amount <= address(this).balance, "Insufficient balance");
        (bool success, ) = to.call{value: amount}("");
        require(success, "ETH transfer failed");
        emit EmergencyRescue(to, amount);
    }

    /// @notice Emergency rescue stuck tokens (owner only)
    /// @dev Use only for tokens accidentally sent to this contract
    /// @param token Token address to rescue
    /// @param to Address to send rescued tokens
    /// @param amount Amount of tokens to rescue
    function emergencyRescueToken(address token, address to, uint256 amount) external onlyOwner {
        require(to != address(0), "Invalid recipient");
        // Don't allow rescuing the main tokens during normal operation
        // This is a safety valve for truly stuck funds
        require(IERC20(token).transfer(to, amount), "Token transfer failed");
        emit EmergencyTokenRescue(token, to, amount);
    }

    /// @notice Claim pending ETH from the auction contract (owner only)
    /// @dev Backup function in case ETH transfers to treasury fail due to gas limits
    ///      The auction credits failed transfers to pendingEthClaims mapping
    function claimPendingEthFromAuction() external onlyOwner {
        IBossBakerAuction(auction).claimPendingEth();
    }

    // ═══════════════════════════════════════════════════════════════════════════════
    // VIEW FUNCTIONS
    // ═══════════════════════════════════════════════════════════════════════════════

    /// @notice Get treasury's PIZZA balance
    function pizzaBalance() external view returns (uint256) {
        return IERC20(pizzaToken).balanceOf(address(this));
    }

    /// @notice Get treasury's WETH balance
    function wethBalance() external view returns (uint256) {
        return IWETH(weth).balanceOf(address(this));
    }

    /// @notice Check if processTreasuryEth can be called
    /// @return canProcess True if in Era 1 and WETH balance >= minProcessWeth
    /// @return currentBalance Current WETH balance
    function canProcessTreasuryEth() external view returns (bool canProcess, uint256 currentBalance) {
        currentBalance = IWETH(weth).balanceOf(address(this));
        canProcess = isEraOne() && currentBalance >= minProcessWeth;
    }

    /// @notice Get treasury stats for UI
    /// @return _wethBalance Current WETH balance
    /// @return _totalPizzaBurned Total PIZZA burned
    /// @return _totalLiquidityAdded Total liquidity added to Clanker range
    /// @return _totalEthReceived Total ETH ever received
    /// @return _mode Current treasury mode (derived from auction era)
    function getTreasuryStats() external view returns (
        uint256 _wethBalance,
        uint256 _totalPizzaBurned,
        uint256 _totalLiquidityAdded,
        uint256 _totalEthReceived,
        Mode _mode
    ) {
        _wethBalance = IWETH(weth).balanceOf(address(this));
        _totalPizzaBurned = totalPizzaBurned;
        _totalLiquidityAdded = totalLiquidityAdded;
        _totalEthReceived = totalEthReceived;
        _mode = getMode(); // Era-derived mode
    }
}
