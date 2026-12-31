//SPDX-License-Identifier: MIT
pragma solidity ~0.8.17;

import {ERC721} from "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Strings} from "@openzeppelin/contracts/utils/Strings.sol";

import {IStateView} from "./uniswap/IPoolManagerMinimal.sol";
import {RobinQuote, IEthUsdFeed} from "./RobinQuote.sol";
import {IRobinForest} from "./IRobinForest.sol";

/// @title RobinLand
/// @notice The Forest's 500 plots as an ERC-721, token id = plot id 1..500.
///
///         Four regions by id: Meadow 1-300, Grove 301-420, Highland 421-480,
///         Aurora 481-500. Each region has a dollar base price and a linear
///         step: price = base × (1 + stepBps × soldInRegion / 10000). Plots go
///         on sale in waves: the owner releases a count per region, and a plot
///         is buyable while its region has released more than it has sold.
///
///         Plots are paid in ROBIN at the pool's spot price of the dollar
///         amount. Half burns, half goes to the forest's Seeds pool. The buyer
///         picks one of the region's two tree species at purchase. The owner
///         may schedule the opening (`opensAt`): nothing sells before it.
contract RobinLand is ERC721, Ownable, ReentrancyGuard {
    using SafeERC20 for IERC20;

    uint256 public constant PLOTS = 500;
    uint256 public constant BPS = 10_000;
    uint256 public constant RESERVE_CAP = 10;
    address public constant DEAD = 0x000000000000000000000000000000000000dEaD;

    /// @dev Species 0..7 in region order: Meadow birch/apple, Grove oak/maple,
    ///      Highland pine/spruce, Aurora willow/cherry. Region r allows 2r and 2r+1.
    uint8 public constant SPECIES_COUNT = 8;

    IERC20 public immutable robin;
    IEthUsdFeed public immutable feed;
    IStateView public immutable stateView;
    bytes32 public immutable poolId;

    IRobinForest public forest;
    address public treasury;
    string public baseURI;
    uint256 public maxFeedAge = 36 hours;
    uint16 public stepBps = 200;
    uint16 public burnBps = 5000;
    uint32[4] public basePriceCents = [uint32(5000), 10000, 20000, 50000];
    uint16[4] public released;
    uint16[4] public sold;
    uint8 public reservedCount;
    /// @notice Unix time before which nothing sells; 0 = open whenever released.
    uint64 public opensAt;

    mapping(uint256 => uint8) private _species;
    /// @notice ROBIN paid for the plot at sale (0 for reserved plots).
    mapping(uint256 => uint256) public paidRobin;

    event PlotBought(uint256 indexed plotId, address indexed buyer, uint8 species, uint256 robinPaid, uint256 robinBurned, uint256 usdCents);
    event PlotReserved(uint256 indexed plotId, address indexed to, uint8 species);
    event Released(uint16[4] counts, uint16[4] totals);
    event PricesChanged(uint32[4] basePriceCents, uint16 stepBps);
    event BurnBpsChanged(uint16 burnBps);
    event ForestChanged(address forest);
    event TreasuryChanged(address treasury);
    event BaseURIChanged(string baseURI);
    event MaxFeedAgeChanged(uint256 maxFeedAge);
    event OpensAtSet(uint64 opensAt);

    error BadPlot(uint256 plotId);
    error AlreadySold(uint256 plotId);
    error NotReleased(uint256 plotId);
    error NotOpenYet(uint64 opensAt);
    error BadSpecies(uint256 plotId, uint8 species);
    error MaxRobinExceeded(uint256 required, uint256 maxAllowed);
    error ForestNotSet();
    error ReleaseExceedsRegion(uint8 region);
    error ReserveCapReached();
    error LengthMismatch();
    error BadBps();
    error ZeroAddress();

    constructor(
        IERC20 _robin,
        IEthUsdFeed _feed,
        IStateView _stateView,
        bytes32 _poolId,
        address _treasury,
        string memory _baseURI
    ) ERC721("Robin Forest Plot", "PLOT") {
        if (_treasury == address(0)) revert ZeroAddress();
        robin = _robin;
        feed = _feed;
        stateView = _stateView;
        poolId = _poolId;
        treasury = _treasury;
        baseURI = _baseURI;
    }

    // ------------------------------------------------------------------
    // regions and prices
    // ------------------------------------------------------------------

    /// @notice 0 Meadow, 1 Grove, 2 Highland, 3 Aurora.
    function regionOf(uint256 plotId) public pure returns (uint8) {
        if (plotId == 0 || plotId > PLOTS) revert BadPlot(plotId);
        if (plotId <= 300) return 0;
        if (plotId <= 420) return 1;
        if (plotId <= 480) return 2;
        return 3;
    }

    function regionSize(uint8 region) public pure returns (uint16) {
        if (region == 0) return 300;
        if (region == 1) return 120;
        if (region == 2) return 60;
        return 20;
    }

    /// @notice The next plot in `region` costs this many US cents.
    function priceCents(uint8 region) public view returns (uint256) {
        return (uint256(basePriceCents[region]) * (BPS + uint256(stepBps) * sold[region])) / BPS;
    }

    /// @notice What `plotId` costs right now: ROBIN at the pool's spot price, and the dollar amount behind it.
    function quote(uint256 plotId) public view returns (uint256 robinAmount, uint256 usdCents) {
        usdCents = priceCents(regionOf(plotId));
        (robinAmount, ) = RobinQuote.usdCentsToRobin(usdCents, feed, maxFeedAge, stateView, poolId);
    }

    /// @notice Unsold, in a released wave, and the forest is open.
    function available(uint256 plotId) public view returns (bool) {
        uint8 r = regionOf(plotId);
        return !_exists(plotId) && sold[r] < released[r] && block.timestamp >= opensAt;
    }

    function speciesOf(uint256 plotId) external view returns (uint8) {
        if (!_exists(plotId)) revert BadPlot(plotId);
        return _species[plotId];
    }

    /// @notice Per region: released, sold, and the current price in cents.
    function regions() external view returns (uint16[4] memory rel, uint16[4] memory sld, uint256[4] memory cents) {
        for (uint8 r = 0; r < 4; r++) {
            rel[r] = released[r];
            sld[r] = sold[r];
            cents[r] = priceCents(r);
        }
    }

    // ------------------------------------------------------------------
    // buying
    // ------------------------------------------------------------------

    /// @notice Buys `plotId` with `species` planted, paying at most `maxRobin`.
    ///         Half of the ROBIN burns, half funds the Seeds pool.
    function buy(uint256 plotId, uint8 species, uint256 maxRobin) external nonReentrant {
        uint8 r = regionOf(plotId);
        if (block.timestamp < opensAt) revert NotOpenYet(opensAt);
        if (_exists(plotId)) revert AlreadySold(plotId);
        if (sold[r] >= released[r]) revert NotReleased(plotId);
        if (species / 2 != r) revert BadSpecies(plotId, species);
        if (address(forest) == address(0)) revert ForestNotSet();

        (uint256 price, uint256 usdCents) = quote(plotId);
        if (price > maxRobin) revert MaxRobinExceeded(price, maxRobin);

        robin.safeTransferFrom(msg.sender, address(this), price);
        uint256 burned = (price * burnBps) / BPS;
        uint256 seeds = price - burned;
        if (burned > 0) robin.safeTransfer(DEAD, burned);
        if (seeds > 0) {
            robin.forceApprove(address(forest), seeds);
            forest.notifyReward(seeds);
        }

        sold[r]++;
        _species[plotId] = species;
        paidRobin[plotId] = price;
        _safeMint(msg.sender, plotId);
        emit PlotBought(plotId, msg.sender, species, price, burned, usdCents);
    }

    // ------------------------------------------------------------------
    // admin
    // ------------------------------------------------------------------

    /// @notice Opens a wave: adds to each region's released count.
    function release(uint16[4] calldata counts) external onlyOwner {
        for (uint8 r = 0; r < 4; r++) {
            released[r] += counts[r];
            if (released[r] > regionSize(r)) revert ReleaseExceedsRegion(r);
        }
        emit Released(counts, released);
    }

    /// @notice Mints plots without payment (giveaways), at most RESERVE_CAP ever.
    ///         Reserved plots do not count as sold, so they do not move the price.
    function reserve(uint256[] calldata plotIds, uint8[] calldata species, address to) external onlyOwner {
        if (plotIds.length != species.length) revert LengthMismatch();
        if (to == address(0)) revert ZeroAddress();
        if (reservedCount + plotIds.length > RESERVE_CAP) revert ReserveCapReached();
        reservedCount += uint8(plotIds.length);
        for (uint256 i = 0; i < plotIds.length; i++) {
            uint256 id = plotIds[i];
            uint8 r = regionOf(id);
            if (_exists(id)) revert AlreadySold(id);
            if (species[i] / 2 != r) revert BadSpecies(id, species[i]);
            _species[id] = species[i];
            _safeMint(to, id);
            emit PlotReserved(id, to, species[i]);
        }
    }

    /// @notice Schedules the opening: no sale before `_opensAt` (0 = open whenever released).
    function setOpensAt(uint64 _opensAt) external onlyOwner {
        opensAt = _opensAt;
        emit OpensAtSet(_opensAt);
    }

    function setPrices(uint32[4] calldata _basePriceCents, uint16 _stepBps) external onlyOwner {
        basePriceCents = _basePriceCents;
        stepBps = _stepBps;
        emit PricesChanged(_basePriceCents, _stepBps);
    }

    function setBurnBps(uint16 _burnBps) external onlyOwner {
        if (_burnBps > BPS) revert BadBps();
        burnBps = _burnBps;
        emit BurnBpsChanged(_burnBps);
    }

    function setForest(IRobinForest _forest) external onlyOwner {
        if (address(_forest) == address(0)) revert ZeroAddress();
        forest = _forest;
        emit ForestChanged(address(_forest));
    }

    function setTreasury(address _treasury) external onlyOwner {
        if (_treasury == address(0)) revert ZeroAddress();
        treasury = _treasury;
        emit TreasuryChanged(_treasury);
    }

    function setBaseURI(string calldata _baseURI) external onlyOwner {
        baseURI = _baseURI;
        emit BaseURIChanged(_baseURI);
    }

    function setMaxFeedAge(uint256 _maxFeedAge) external onlyOwner {
        maxFeedAge = _maxFeedAge;
        emit MaxFeedAgeChanged(_maxFeedAge);
    }

    /// @notice Sweeps anything stranded here to the treasury (nothing is meant to stay).
    function rescue(IERC20 token) external onlyOwner {
        token.safeTransfer(treasury, token.balanceOf(address(this)));
    }

    // ------------------------------------------------------------------
    // ERC-721
    // ------------------------------------------------------------------

    function tokenURI(uint256 plotId) public view override returns (string memory) {
        if (!_exists(plotId)) revert BadPlot(plotId);
        return string.concat(baseURI, Strings.toString(plotId), ".json");
    }

    /// @dev Every transfer (not mints) tells the forest, which settles the
    ///      previous owner's rewards and dissolves the perch.
    function _afterTokenTransfer(address from, address to, uint256 firstTokenId, uint256 batchSize) internal override {
        super._afterTokenTransfer(from, to, firstTokenId, batchSize);
        if (from != address(0) && address(forest) != address(0)) {
            forest.onPlotTransfer(firstTokenId, from, to);
        }
    }
}
