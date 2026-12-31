// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.18;

import {Ownable2Step} from 'lib/openzeppelin-contracts/contracts/access/Ownable2Step.sol';
import {Ownable} from 'lib/openzeppelin-contracts/contracts/access/Ownable.sol';
import {IERC721Receiver} from 'lib/openzeppelin-contracts/contracts/token/ERC721/IERC721Receiver.sol';
import {SafeERC20, IERC20} from 'lib/openzeppelin-contracts/contracts/token/ERC20/utils/SafeERC20.sol';

interface INonfungiblePositionManager {
    struct MintParams {
        address token0;
        address token1;
        uint24 fee;
        int24 tickLower;
        int24 tickUpper;
        uint256 amount0Desired;
        uint256 amount1Desired;
        uint256 amount0Min;
        uint256 amount1Min;
        address recipient;
        uint256 deadline;
    }

    struct IncreaseLiquidityParams {
        uint256 tokenId;
        uint256 amount0Desired;
        uint256 amount1Desired;
        uint256 amount0Min;
        uint256 amount1Min;
        uint256 deadline;
    }

    struct DecreaseLiquidityParams {
        uint256 tokenId;
        uint128 liquidity;
        uint256 amount0Min;
        uint256 amount1Min;
        uint256 deadline;
    }

    struct CollectParams {
        uint256 tokenId;
        address recipient;
        uint128 amount0Max;
        uint128 amount1Max;
    }

    function mint(
        MintParams calldata params
    ) external payable returns (uint256 tokenId, uint128 liquidity, uint256 amount0, uint256 amount1);

    function increaseLiquidity(
        IncreaseLiquidityParams calldata params
    ) external payable returns (uint128 liquidity, uint256 amount0, uint256 amount1);

    function decreaseLiquidity(
        DecreaseLiquidityParams calldata params
    ) external payable returns (uint256 amount0, uint256 amount1);

    function collect(CollectParams calldata params) external payable returns (uint256 amount0, uint256 amount1);

    function burn(uint256 tokenId) external payable;

    function positions(
        uint256 tokenId
    )
        external
        view
        returns (
            uint96 nonce,
            address operator,
            address token0,
            address token1,
            uint24 fee,
            int24 tickLower,
            int24 tickUpper,
            uint128 liquidity,
            uint256 feeGrowthInside0LastX128,
            uint256 feeGrowthInside1LastX128,
            uint128 tokensOwed0,
            uint128 tokensOwed1
        );

    function safeTransferFrom(address from, address to, uint256 tokenId) external;
}

interface IUniswapV3Pool {
    function token0() external view returns (address);

    function token1() external view returns (address);

    function fee() external view returns (uint24);

    function tickSpacing() external view returns (int24);

    function slot0()
        external
        view
        returns (
            uint160 sqrtPriceX96,
            int24 tick,
            uint16 observationIndex,
            uint16 observationCardinality,
            uint16 observationCardinalityNext,
            uint8 feeProtocol,
            bool unlocked
        );
}

/// @title UniswapV3 Liquidity Manager
/// @notice Manages UniswapV3 liquidity positions with automatic tick range calculation
contract UniswapV3LiquidityManager is Ownable2Step, IERC721Receiver {
    using SafeERC20 for IERC20;

    /// @notice UniswapV3 Nonfungible Position Manager
    INonfungiblePositionManager public immutable positionManager;

    /// @notice Mapping of whitelisted addresses
    mapping(address => bool) public whitelist;

    /// @notice Stored NFT position IDs
    uint256[] public nftPositions;

    /// @notice Mapping to track if NFT is owned by this contract
    mapping(uint256 => bool) public ownedNFTs;

    /// @notice Mapping to associate a unique key with NFT token IDs
    mapping(bytes32 => uint256) public keyToNFT;

    /// @notice Mapping to track the owner of each unique key
    mapping(bytes32 => address) public keyToOwner;

    /// @notice Default tick range width (in tick spacings)
    uint256 public defaultTickRangeWidth = 10;

    /// @notice Minimum and maximum tick values
    int24 private constant MIN_TICK = -887272;
    int24 private constant MAX_TICK = 887272;

    /// @notice Struct to hold local variables only used in addLiquidity function
    struct AddLiquidityVars {
        address token0;
        address token1;
        uint24 fee;
        int24 tickSpacing;
        uint256 amount0Used;
        uint256 amount1Used;
        uint256 refund0;
        uint256 refund1;
    }

    event LiquidityAdded(
        uint256 indexed tokenId,
        address indexed pool,
        uint128 liquidity,
        uint256 amount0,
        uint256 amount1,
        int24 tickLower,
        int24 tickUpper
    );

    event LiquidityMoved(
        uint256 indexed oldTokenId,
        uint256 indexed newTokenId,
        uint128 liquidity,
        int24 newTickLower,
        int24 newTickUpper
    );

    event NFTTransferred(uint256 indexed tokenId, address indexed to);

    event WhitelistUpdated(address indexed account, bool status);

    event TickRangeWidthUpdated(uint256 oldWidth, uint256 newWidth);

    error NotAuthorized();
    error InvalidPool();
    error InvalidAmount();
    error InvalidTickRange();
    error NFTNotOwned();
    error DuplicateKey();
    error InvalidTokenId();
    error NotKeyOwner();

    modifier onlyAuthorized() {
        if (msg.sender != owner() && !whitelist[msg.sender]) {
            revert NotAuthorized();
        }
        _;
    }

    constructor(address _positionManager, address deployer) {
        if (_positionManager == address(0)) revert InvalidPool();
        positionManager = INonfungiblePositionManager(_positionManager);
        transferOwnership(deployer);
    }

    /// @notice Add liquidity to a UniswapV3 pool with automatic tick range calculation
    /// @notice Anyone can call this function to add liquidity
    /// @param poolAddress The address of the UniswapV3 pool
    /// @param amountA Amount of token0 to add
    /// @param amountB Amount of token1 to add
    /// @param tickLower Lower tick of the position
    /// @param tickUpper Upper tick of the position
    /// @param uniqueKey Unique key to associate with the NFT
    /// @return tokenId The NFT token ID of the position
    /// @return liquidity The amount of liquidity minted
    function addLiquidity(
        address poolAddress,
        uint256 amountA,
        uint256 amountB,
        int24 tickLower,
        int24 tickUpper,
        bytes32 uniqueKey
    ) external returns (uint256 tokenId, uint128 liquidity) {
        if (poolAddress == address(0)) revert InvalidPool();
        if (amountA == 0 && amountB == 0) revert InvalidAmount();
        if (tickLower >= tickUpper) revert InvalidTickRange();
        if (keyToNFT[uniqueKey] != 0) revert DuplicateKey();

        IUniswapV3Pool pool = IUniswapV3Pool(poolAddress);
        AddLiquidityVars memory vars;

        // Get pool information
        vars.token0 = pool.token0();
        vars.token1 = pool.token1();
        vars.fee = pool.fee();
        vars.tickSpacing = pool.tickSpacing();

        // Validate tick alignment
        if (tickLower % vars.tickSpacing != 0 || tickUpper % vars.tickSpacing != 0) {
            revert InvalidTickRange();
        }

        // Validate tick range bounds
        if (tickLower < MIN_TICK || tickUpper > MAX_TICK) {
            revert InvalidTickRange();
        }

        // Transfer tokens from sender to this contract
        IERC20(vars.token0).safeTransferFrom(msg.sender, address(this), amountA);
        IERC20(vars.token1).safeTransferFrom(msg.sender, address(this), amountB);

        // Approve position manager
        // Reset allowance to 0 first to avoid safeApprove revert when allowance > 0
        // This is required because fior reverts if current allowance is non-zero
        // Some tokens (like USDT) don't allow approve(0) when allowance > 0, so we use try-catch
        uint256 currentAllowance0 = IERC20(vars.token0).allowance(address(this), address(positionManager));
        uint256 currentAllowance1 = IERC20(vars.token1).allowance(address(this), address(positionManager));
        
        if (currentAllowance0 > 0) {
            try IERC20(vars.token0).approve(address(positionManager), 0) {} catch {}
        }
        if (currentAllowance1 > 0) {
            try IERC20(vars.token1).approve(address(positionManager), 0) {} catch {}
        }
        
        // Now approve the new amount
        IERC20(vars.token0).safeApprove(address(positionManager), amountA);
        IERC20(vars.token1).safeApprove(address(positionManager), amountB);

        // Mint new position
        (tokenId, liquidity, vars.amount0Used, vars.amount1Used) = positionManager.mint(
            INonfungiblePositionManager.MintParams({
                token0: vars.token0,
                token1: vars.token1,
                fee: vars.fee,
                tickLower: tickLower,
                tickUpper: tickUpper,
                amount0Desired: amountA,
                amount1Desired: amountB,
                amount0Min: 0,
                amount1Min: 0,
                recipient: address(this),
                deadline: block.timestamp
            })
        );

        // Store NFT ID and owner
        nftPositions.push(tokenId);
        ownedNFTs[tokenId] = true;
        keyToNFT[uniqueKey] = tokenId;
        keyToOwner[uniqueKey] = msg.sender;

        // Calculate and refund unused tokens
        vars.refund0 = amountA - vars.amount0Used;
        vars.refund1 = amountB - vars.amount1Used;
        if (vars.refund0 > 0) {
            IERC20(vars.token0).safeTransfer(msg.sender, vars.refund0);
        }
        if (vars.refund1 > 0) {
            IERC20(vars.token1).safeTransfer(msg.sender, vars.refund1);
        }

        emit LiquidityAdded(tokenId, poolAddress, liquidity, vars.amount0Used, vars.amount1Used, tickLower, tickUpper);
    }

    /// @notice Remove liquidity from a position and transfer tokens to owner
    /// @notice Only the owner of the uniqueKey can remove liquidity
    /// @param uniqueKey The unique key to remove liquidity from
    function removeLiquidity(bytes32 uniqueKey) external {
        uint256 tokenId = keyToNFT[uniqueKey];
        if (tokenId == 0 || !ownedNFTs[tokenId]) revert NFTNotOwned();
        
        // Check if caller is the owner of this key
        if (msg.sender != keyToOwner[uniqueKey]) revert NotKeyOwner();

        // Get position information
        (, , address token0, address token1, , , , uint128 liquidity, , , , ) = positionManager.positions(
            tokenId
        );

        // Remove all liquidity from old position
        INonfungiblePositionManager.DecreaseLiquidityParams memory decreaseParams = INonfungiblePositionManager
            .DecreaseLiquidityParams({
                tokenId: tokenId,
                liquidity: liquidity,
                amount0Min: 0,
                amount1Min: 0,
                deadline: block.timestamp
            });

        positionManager.decreaseLiquidity(decreaseParams);

        // Collect tokens to this contract
        INonfungiblePositionManager.CollectParams memory collectParams = INonfungiblePositionManager.CollectParams({
            tokenId: tokenId,
            recipient: address(this),
            amount0Max: type(uint128).max,
            amount1Max: type(uint128).max
        });

        (uint256 amount0, uint256 amount1) = positionManager.collect(collectParams);

        // Get key owner before cleanup
        address keyOwner = keyToOwner[uniqueKey];

        // Transfer collected tokens to key owner (not contract owner)
        if (amount0 > 0) {
            IERC20(token0).safeTransfer(keyOwner, amount0);
        }
        if (amount1 > 0) {
            IERC20(token1).safeTransfer(keyOwner, amount1);
        }

        // Clean up state
        ownedNFTs[tokenId] = false;
        delete keyToNFT[uniqueKey];
        delete keyToOwner[uniqueKey];
        _removeNFTFromArray(tokenId);

        // Transfer NFT to key owner (not contract owner)
        positionManager.safeTransferFrom(address(this), keyOwner, tokenId);
    }

    /// @notice Transfer NFT position to owner
    /// @param tokenId The NFT token ID to transfer
    function transferNFTToOwner(uint256 tokenId) external onlyOwner {
        if (tokenId == 0 || !ownedNFTs[tokenId]) revert NFTNotOwned();

        ownedNFTs[tokenId] = false;
        _removeNFTFromArray(tokenId);
        
        // Note: keyToNFT mapping cannot be cleaned up here since we can't iterate mappings
        // The keyToNFT will be cleaned up when removeLiquidity is called with the uniqueKey
        
        positionManager.safeTransferFrom(address(this), owner(), tokenId);

        emit NFTTransferred(tokenId, owner());
    }

    /// @notice Add or remove address from whitelist
    /// @param account The address to update
    /// @param status The whitelist status
    function setWhitelist(address account, bool status) external onlyOwner {
        whitelist[account] = status;
        emit WhitelistUpdated(account, status);
    }

    /// @notice Update default tick range width
    /// @param newWidth The new tick range width in tick spacings
    function setTickRangeWidth(uint256 newWidth) external onlyOwner {
        uint256 oldWidth = defaultTickRangeWidth;
        defaultTickRangeWidth = newWidth;
        emit TickRangeWidthUpdated(oldWidth, newWidth);
    }

    /// @notice Get all NFT positions owned by this contract
    /// @return Array of NFT token IDs
    function getNFTPositions() external view returns (uint256[] memory) {
        return nftPositions;
    }

    /// @notice Calculate tick range based on current tick and tick spacing
    /// @param currentTick The current tick from the pool
    /// @param tickSpacing The tick spacing of the pool
    /// @return tickLower The lower tick
    /// @return tickUpper The upper tick
    function _calculateTickRange(
        int24 currentTick,
        int24 tickSpacing
    ) internal view returns (int24 tickLower, int24 tickUpper) {
        // Round current tick to nearest valid tick
        int24 roundedTick = (currentTick / tickSpacing) * tickSpacing;

        // Calculate range
        int24 rangeWidth = int24(int256(defaultTickRangeWidth)) * tickSpacing;

        tickLower = roundedTick - rangeWidth;
        tickUpper = roundedTick + rangeWidth;

        // Ensure ticks are within valid range
        if (tickLower < MIN_TICK) tickLower = MIN_TICK;
        if (tickUpper > MAX_TICK) tickUpper = MAX_TICK;

        // Ensure ticks are aligned to tick spacing
        tickLower = (tickLower / tickSpacing) * tickSpacing;
        tickUpper = (tickUpper / tickSpacing) * tickSpacing;
    }

    /// @notice Remove NFT tokenId from nftPositions array
    /// @param tokenId The NFT token ID to remove
    function _removeNFTFromArray(uint256 tokenId) internal {
        uint256 length = nftPositions.length;
        for (uint256 i = 0; i < length; i++) {
            if (nftPositions[i] == tokenId) {
                // Move last element to current position
                nftPositions[i] = nftPositions[length - 1];
                // Remove last element
                nftPositions.pop();
                break;
            }
        }
    }

    /// @notice Required for receiving ERC721 tokens
    function onERC721Received(
        address /* operator */,
        address /* from */,
        uint256 /* tokenId */,
        bytes calldata /* data */
    ) external pure override returns (bytes4) {
        return IERC721Receiver.onERC721Received.selector;
    }

    /// @notice Emergency token withdrawal
    /// @param token The token address to withdraw
    /// @param amount The amount to withdraw (0 = full balance)
    function emergencyWithdraw(address token, uint256 amount) external onlyOwner {
        uint256 balance = IERC20(token).balanceOf(address(this));
        uint256 withdrawAmount = amount == 0 ? balance : amount;
        if (withdrawAmount > balance) {
            withdrawAmount = balance;
        }
        if (withdrawAmount > 0) {
            IERC20(token).safeTransfer(owner(), withdrawAmount);
        }
    }
}
