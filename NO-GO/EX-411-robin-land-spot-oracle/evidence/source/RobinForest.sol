//SPDX-License-Identifier: MIT
pragma solidity ~0.8.17;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Address} from "@openzeppelin/contracts/utils/Address.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

import {IStateView} from "./uniswap/IPoolManagerMinimal.sol";
import {RobinQuote, IEthUsdFeed} from "./RobinQuote.sol";
import {IRobinForest, IRobinLand} from "./IRobinForest.sol";

/// @dev The registrar's ERC-721 view plus its label record.
interface IRobinRegistrar {
    function ownerOf(uint256 tokenId) external view returns (address);

    function labels(uint256 tokenId) external view returns (string memory);
}

/// @dev The wrapper's ERC-1155 owner view (id = namehash).
interface IRobinWrapper {
    function ownerOf(uint256 id) external view returns (address);
}

/// @title RobinForest
/// @notice Where the birds live. A plot owner perches one of their names on
///         the plot; the plot's tree grows while a bird is on it (a point a
///         second, thirty days to grow, or watered with ROBIN that burns);
///         and the plot earns ROBIN from the Seeds pool in proportion to its
///         weight:
///
///           weight = stage (sapling 1 / grown 2)
///                  × bird tier (5+ letters 1 / 4 letters 2 / 3 letters or legendary 4)
///                  × region (Meadow 1 / Grove 1.25 / Highland 1.5 / Aurora 2)
///                  × founders 1.5
///
///         held as an integer with 1000 = the base plot.
///
///         Two rewards run over that one weight, each a Synthetix-style stream
///         with its own window:
///
///           Seeds — ROBIN, refilled by every land sale (half of each plot),
///                   spread over 90 days: one big deposit, paid out slowly.
///           ETH   — the protocol's name revenue, routed here by the payment
///                   controllers and spread over 15 days, because it arrives
///                   continuously. Anyone may add to it by sending ETH.
///
///         Both are settled by the same `_updateReward`, so they can never
///         drift apart. A perch is only worth anything while the plot's owner
///         still owns the bird: every touch re-checks, `poke` lets anyone
///         re-check a plot, and plot transfers settle and dissolve the perch.
contract RobinForest is Ownable, ReentrancyGuard, IRobinForest {
    using SafeERC20 for IERC20;

    uint256 public constant GROW_POINTS = 30 days;
    uint256 public constant WATER_POINTS = 5 days;
    uint256 public constant WATER_USD_CENTS = 200;
    /// @dev The ROBIN window: a land sale is one big deposit, spread wide.
    uint256 public constant REWARDS_DURATION = 90 days;
    /// @dev The ETH window's starting length: name revenue arrives continuously,
    ///      so it pays out over a shorter horizon. Owner-settable between windows.
    uint256 public constant ETH_REWARDS_DURATION = 15 days;
    uint256 public constant BASE_WEIGHT = 1000;
    /// @dev Below this, ETH is kept but does not restart the stream's window.
    uint256 public constant MIN_ETH_NOTIFY = 1e12;
    /// @dev Gas forwarded when paying ETH out; enough for a wallet's `receive`,
    ///      little enough that a hostile one cannot grief the payer.
    uint256 private constant ETH_SEND_GAS = 50_000;
    address public constant DEAD = 0x000000000000000000000000000000000000dEaD;
    bytes32 private constant ROBIN_NODE = 0x1a9af74db203c4017d8445942e9b64ce93d8bc2ae2eed5b8dcbbb0090690d2b3;

    IERC20 public immutable robin;
    IRobinLand public immutable land;
    IRobinRegistrar public immutable registrar;
    IRobinWrapper public immutable wrapper;
    IEthUsdFeed public immutable feed;
    IStateView public immutable stateView;
    bytes32 public immutable poolId;
    uint256 public maxFeedAge = 36 hours;

    struct Plot {
        bytes32 labelhash; // the perched bird, 0 when empty
        uint64 perchedAt;
        uint64 growthAt; // when `growth` was last banked (while perched)
        uint64 growth; // banked growth points
        bool grown;
        uint32 weight; // the weight both streams are currently crediting
        uint256 rewardPerWeightPaid;
        uint256 rewards; // ROBIN owed
        uint256 ethRewardPerWeightPaid;
        uint256 ethRewards; // ETH owed
    }

    struct PlotState {
        address owner;
        bytes32 labelhash;
        uint8 species;
        uint64 growth;
        bool grown;
        uint32 weight;
        uint256 earned;
        uint256 earnedEth;
    }

    /// @dev One rewards stream over `totalWeight`. Two of these run side by side.
    struct Stream {
        uint256 periodFinish;
        uint256 rewardRate;
        uint256 lastUpdateTime;
        uint256 rewardPerWeightStored;
    }

    mapping(uint256 => Plot) public plots;
    /// @notice The plot a bird sits on (0 = none).
    mapping(bytes32 => uint256) public plotOfName;
    mapping(bytes32 => bool) public founders;
    mapping(bytes32 => bool) public legendary;

    /// @notice The ROBIN stream (the Seeds pool).
    Stream public seeds;
    /// @notice The ETH stream, fed by name revenue.
    Stream public ethSeeds;
    /// @notice How long an ETH deposit is spread over. Changeable between windows.
    uint256 public ethRewardsDuration = ETH_REWARDS_DURATION;
    uint256 public totalWeight;

    /// @notice ETH credited to an address whose claim transfer failed; withdraw it any time.
    mapping(address => uint256) public ethOwed;
    /// @notice The sum of `ethOwed`: ETH that is already spoken for.
    uint256 public ethOwedTotal;

    event Perched(uint256 indexed plotId, bytes32 indexed labelhash, address indexed owner, uint32 weight);
    event Unperched(uint256 indexed plotId, bytes32 indexed labelhash, bool stale);
    event Watered(uint256 indexed plotId, address indexed by, uint256 robinBurned, uint64 growth);
    event Grown(uint256 indexed plotId);
    event WeightChanged(uint256 indexed plotId, uint32 weight, uint256 totalWeight);
    event Claimed(uint256 indexed plotId, address indexed to, uint256 amount);
    event RewardAdded(uint256 amount, uint256 rewardRate, uint256 periodFinish);
    event EthClaimed(uint256 indexed plotId, address indexed to, uint256 amount);
    event EthRewardAdded(uint256 amount, uint256 rewardRate, uint256 periodFinish);
    /// @dev The claimant could not receive ETH; it is held for them here.
    event EthCredited(address indexed to, uint256 amount);
    event EthWithdrawn(address indexed to, uint256 amount);
    event EthRewardsDurationChanged(uint256 duration);
    event FoundersSet(bytes32[] labelhashes, bool founder);
    event LegendarySet(bytes32[] labelhashes, bool isLegendary);
    event MaxFeedAgeChanged(uint256 maxFeedAge);

    error NotPlotOwner(uint256 plotId);
    error NotNameOwner(bytes32 labelhash);
    error UnknownName(bytes32 labelhash);
    error PlotOccupied(uint256 plotId);
    error NameAlreadyPerched(bytes32 labelhash, uint256 plotId);
    error NothingPerched(uint256 plotId);
    error AlreadyGrown(uint256 plotId);
    error MaxRobinExceeded(uint256 required, uint256 maxAllowed);
    error NotLand();
    error RewardTooHigh();
    error BadRange();
    error CannotRescueRobin();
    error NothingOwed();
    error BadDuration();
    error EthStreamRunning(uint256 until);

    constructor(
        IERC20 _robin,
        IRobinLand _land,
        IRobinRegistrar _registrar,
        IRobinWrapper _wrapper,
        IEthUsdFeed _feed,
        IStateView _stateView,
        bytes32 _poolId
    ) {
        robin = _robin;
        land = _land;
        registrar = _registrar;
        wrapper = _wrapper;
        feed = _feed;
        stateView = _stateView;
        poolId = _poolId;
    }

    // ------------------------------------------------------------------
    // birds
    // ------------------------------------------------------------------

    /// @notice Who owns the bird: the registrar's holder, or the wrapper's holder when the name is wrapped.
    function nameOwner(bytes32 labelhash) public view returns (address) {
        try registrar.ownerOf(uint256(labelhash)) returns (address holder) {
            if (holder != address(wrapper)) return holder;
            try wrapper.ownerOf(uint256(keccak256(abi.encodePacked(ROBIN_NODE, labelhash)))) returns (address wrapped) {
                return wrapped;
            } catch {
                return address(0);
            }
        } catch {
            return address(0);
        }
    }

    /// @notice 4 for three-letter and legendary names, 2 for four letters, 1 otherwise.
    function birdTier(bytes32 labelhash) public view returns (uint8) {
        uint256 len = bytes(registrar.labels(uint256(labelhash))).length;
        if (len == 0) revert UnknownName(labelhash);
        if (legendary[labelhash] || len == 3) return 4;
        if (len == 4) return 2;
        return 1;
    }

    /// @notice Meadow 100, Grove 125, Highland 150, Aurora 200.
    function regionMultiplier(uint8 region) public pure returns (uint16) {
        if (region == 0) return 100;
        if (region == 1) return 125;
        if (region == 2) return 150;
        return 200;
    }

    // ------------------------------------------------------------------
    // perching, growing, watering
    // ------------------------------------------------------------------

    /// @notice Puts the caller's bird `labelhash` on the caller's plot.
    function perch(uint256 plotId, bytes32 labelhash) external nonReentrant {
        address owner = _requirePlotOwner(plotId);
        if (nameOwner(labelhash) != owner) revert NotNameOwner(labelhash);
        _sync(plotId, owner);
        Plot storage p = plots[plotId];
        if (p.labelhash != bytes32(0)) revert PlotOccupied(plotId);
        if (plotOfName[labelhash] != 0) revert NameAlreadyPerched(labelhash, plotOfName[labelhash]);
        p.labelhash = labelhash;
        p.perchedAt = uint64(block.timestamp);
        p.growthAt = uint64(block.timestamp);
        plotOfName[labelhash] = plotId;
        uint32 w = _setWeight(plotId, _weightFor(plotId, p));
        emit Perched(plotId, labelhash, owner, w);
    }

    /// @notice Takes the bird off the plot. Growth stays with the tree.
    function unperch(uint256 plotId) external nonReentrant {
        address owner = _requirePlotOwner(plotId);
        _sync(plotId, owner);
        if (plots[plotId].labelhash == bytes32(0)) revert NothingPerched(plotId);
        _dissolve(plotId, false);
    }

    /// @notice What watering costs right now, in ROBIN (burned entirely).
    function quoteWater() public view returns (uint256 robinAmount) {
        (robinAmount, ) = RobinQuote.usdCentsToRobin(WATER_USD_CENTS, feed, maxFeedAge, stateView, poolId);
    }

    /// @notice Anyone may water any planted plot: five days of growth for two dollars of ROBIN, burned.
    function water(uint256 plotId, uint256 maxRobin) external nonReentrant {
        address owner = land.ownerOf(plotId);
        _sync(plotId, owner);
        Plot storage p = plots[plotId];
        if (p.grown) revert AlreadyGrown(plotId);
        uint256 cost = quoteWater();
        if (cost > maxRobin) revert MaxRobinExceeded(cost, maxRobin);
        robin.safeTransferFrom(msg.sender, DEAD, cost);
        uint64 g = uint64(Math.min(uint256(p.growth) + WATER_POINTS, GROW_POINTS));
        p.growth = g;
        emit Watered(plotId, msg.sender, cost, g);
        _checkGrown(plotId, p);
        _setWeight(plotId, _weightFor(plotId, p));
    }

    /// @notice Re-checks a plot: banks growth, marks it grown, and dissolves the
    ///         perch if the plot's owner no longer owns the bird. Anyone may call.
    function poke(uint256 plotId) external nonReentrant {
        _sync(plotId, land.ownerOf(plotId));
    }

    // ------------------------------------------------------------------
    // the two pools
    // ------------------------------------------------------------------

    /// @notice The ROBIN stream's window end (kept as its own getter: the Seeds pool is the headline one).
    function periodFinish() external view returns (uint256) {
        return seeds.periodFinish;
    }

    /// @notice ROBIN per second until `periodFinish`.
    function rewardRate() external view returns (uint256) {
        return seeds.rewardRate;
    }

    function lastUpdateTime() external view returns (uint256) {
        return seeds.lastUpdateTime;
    }

    function rewardPerWeightStored() external view returns (uint256) {
        return seeds.rewardPerWeightStored;
    }

    function lastTimeRewardApplicable() public view returns (uint256) {
        return Math.min(block.timestamp, seeds.periodFinish);
    }

    function rewardPerWeight() public view returns (uint256) {
        return _perWeight(seeds);
    }

    function ethRewardPerWeight() public view returns (uint256) {
        return _perWeight(ethSeeds);
    }

    /// @notice ROBIN the plot can claim right now.
    function earned(uint256 plotId) public view returns (uint256) {
        Plot storage p = plots[plotId];
        return (uint256(p.weight) * (_perWeight(seeds) - p.rewardPerWeightPaid)) / 1e18 + p.rewards;
    }

    /// @notice ETH the plot can claim right now.
    function earnedEth(uint256 plotId) public view returns (uint256) {
        Plot storage p = plots[plotId];
        return (uint256(p.weight) * (_perWeight(ethSeeds) - p.ethRewardPerWeightPaid)) / 1e18 + p.ethRewards;
    }

    /// @notice Pays the plot's earnings — ROBIN and ETH — to its owner.
    function claim(uint256 plotId) external nonReentrant {
        _claim(plotId, true, true);
    }

    function claimAll(uint256[] calldata plotIds) external nonReentrant {
        for (uint256 i = 0; i < plotIds.length; i++) _claim(plotIds[i], true, true);
    }

    /// @notice Pays only the plot's ETH earnings.
    function claimEth(uint256 plotId) external nonReentrant {
        _claim(plotId, false, true);
    }

    function claimAllEth(uint256[] calldata plotIds) external nonReentrant {
        for (uint256 i = 0; i < plotIds.length; i++) _claim(plotIds[i], false, true);
    }

    /// @inheritdoc IRobinForest
    function notifyReward(uint256 amount) external override nonReentrant {
        if (msg.sender != address(land) && msg.sender != owner()) revert NotLand();
        _updateReward(0);
        robin.safeTransferFrom(msg.sender, address(this), amount);
        // never promise more than is here (unclaimed earnings included)
        _notify(seeds, amount, robin.balanceOf(address(this)), REWARDS_DURATION);
        emit RewardAdded(amount, seeds.rewardRate, seeds.periodFinish);
    }

    /// @inheritdoc IRobinForest
    /// @dev Open to anyone: the payment controllers route name revenue here, and
    ///      the treasury can top it up by sending ETH.
    function notifyEthReward() external payable override {
        _notifyEth(msg.value);
    }

    /// @dev Plain ETH transfers fund the stream too.
    receive() external payable {
        _notifyEth(msg.value);
    }

    /// @notice Takes ETH held after a failed claim transfer.
    function withdrawEth(address to) external nonReentrant {
        uint256 amount = ethOwed[to];
        if (amount == 0) revert NothingOwed();
        ethOwed[to] = 0;
        ethOwedTotal -= amount;
        Address.sendValue(payable(to), amount);
        emit EthWithdrawn(to, amount);
    }

    /// @inheritdoc IRobinForest
    function onPlotTransfer(uint256 plotId, address from, address /* to */) external override nonReentrant {
        if (msg.sender != address(land)) revert NotLand();
        _updateReward(plotId);
        Plot storage p = plots[plotId];
        _bankGrowth(p);
        if (p.labelhash != bytes32(0)) _dissolve(plotId, false);
        _payOut(plotId, from, true, true);
    }

    // ------------------------------------------------------------------
    // views for the site
    // ------------------------------------------------------------------

    /// @notice Growth points right now, banked plus what has accrued while perched.
    function growthOf(uint256 plotId) public view returns (uint64) {
        Plot storage p = plots[plotId];
        uint256 g = p.growth;
        if (p.labelhash != bytes32(0)) g += block.timestamp - p.growthAt;
        return uint64(Math.min(g, GROW_POINTS));
    }

    /// @notice The weight a `poke` would set right now.
    function weightOf(uint256 plotId) public view returns (uint32) {
        Plot storage p = plots[plotId];
        if (p.labelhash == bytes32(0)) return 0;
        if (nameOwner(p.labelhash) != land.ownerOf(plotId)) return 0;
        bool grown = p.grown || growthOf(plotId) >= GROW_POINTS;
        return _weight(plotId, p.labelhash, grown);
    }

    function plotState(uint256 plotId) public view returns (PlotState memory s) {
        Plot storage p = plots[plotId];
        try land.ownerOf(plotId) returns (address o) {
            s.owner = o;
            s.species = land.speciesOf(plotId);
        } catch {}
        s.labelhash = p.labelhash;
        s.growth = growthOf(plotId);
        s.grown = p.grown || s.growth >= GROW_POINTS;
        s.weight = s.owner == address(0) ? 0 : weightOf(plotId);
        s.earned = earned(plotId);
        s.earnedEth = earnedEth(plotId);
    }

    /// @notice Plots `from`..`to` inclusive.
    function plotStates(uint256 from, uint256 to) external view returns (PlotState[] memory out) {
        if (from == 0 || to < from) revert BadRange();
        out = new PlotState[](to - from + 1);
        for (uint256 i = from; i <= to; i++) out[i - from] = plotState(i);
    }

    // ------------------------------------------------------------------
    // admin
    // ------------------------------------------------------------------

    function setFounders(bytes32[] calldata labelhashes, bool founder) external onlyOwner {
        for (uint256 i = 0; i < labelhashes.length; i++) founders[labelhashes[i]] = founder;
        emit FoundersSet(labelhashes, founder);
    }

    function setLegendary(bytes32[] calldata labelhashes, bool isLegendary) external onlyOwner {
        for (uint256 i = 0; i < labelhashes.length; i++) legendary[labelhashes[i]] = isLegendary;
        emit LegendarySet(labelhashes, isLegendary);
    }

    /// @notice Changes how long an ETH deposit is spread over. Only between
    ///         windows: changing it mid-stream would silently reprice what is
    ///         already promised.
    function setEthRewardsDuration(uint256 duration) external onlyOwner {
        if (duration == 0) revert BadDuration();
        if (block.timestamp < ethSeeds.periodFinish) revert EthStreamRunning(ethSeeds.periodFinish);
        ethRewardsDuration = duration;
        emit EthRewardsDurationChanged(duration);
    }

    function setMaxFeedAge(uint256 _maxFeedAge) external onlyOwner {
        maxFeedAge = _maxFeedAge;
        emit MaxFeedAgeChanged(_maxFeedAge);
    }

    /// @notice Sweeps a token that is not the pool's ROBIN (sent here by mistake).
    function rescue(IERC20 token, address to) external onlyOwner {
        if (token == robin) revert CannotRescueRobin();
        token.safeTransfer(to, token.balanceOf(address(this)));
    }

    // ------------------------------------------------------------------
    // internals
    // ------------------------------------------------------------------

    function _requirePlotOwner(uint256 plotId) internal view returns (address owner) {
        owner = land.ownerOf(plotId);
        if (owner != msg.sender) revert NotPlotOwner(plotId);
    }

    function _claim(uint256 plotId, bool payRobin, bool payEth) internal {
        address owner = _requirePlotOwner(plotId);
        _sync(plotId, owner);
        _payOut(plotId, owner, payRobin, payEth);
    }

    /// @dev Pays what the plot has banked. ROBIN moves with a normal transfer;
    ///      ETH is sent with a bounded stipend and, if the receiver refuses it,
    ///      held under `ethOwed` — one awkward owner can never block anyone else.
    function _payOut(uint256 plotId, address to, bool payRobin, bool payEth) internal {
        Plot storage p = plots[plotId];
        if (payRobin) {
            uint256 due = p.rewards;
            if (due > 0) {
                p.rewards = 0;
                robin.safeTransfer(to, due);
                emit Claimed(plotId, to, due);
            }
        }
        if (payEth) {
            uint256 dueEth = p.ethRewards;
            if (dueEth > 0) {
                p.ethRewards = 0;
                emit EthClaimed(plotId, to, dueEth);
                (bool ok, ) = to.call{value: dueEth, gas: ETH_SEND_GAS}("");
                if (!ok) {
                    ethOwed[to] += dueEth;
                    ethOwedTotal += dueEth;
                    emit EthCredited(to, dueEth);
                }
            }
        }
    }

    /// @dev Settles the pool for the plot, banks growth, re-checks the bird's
    ///      ownership, and brings the plot's weight up to date.
    function _sync(uint256 plotId, address owner) internal {
        _updateReward(plotId);
        Plot storage p = plots[plotId];
        _bankGrowth(p);
        _checkGrown(plotId, p);
        if (p.labelhash != bytes32(0) && nameOwner(p.labelhash) != owner) {
            _dissolve(plotId, true);
            return;
        }
        _setWeight(plotId, _weightFor(plotId, p));
    }

    /// @dev What one unit of weight has earned from `s` so far.
    function _perWeight(Stream storage s) internal view returns (uint256) {
        if (totalWeight == 0) return s.rewardPerWeightStored;
        return
            s.rewardPerWeightStored +
            ((Math.min(block.timestamp, s.periodFinish) - s.lastUpdateTime) * s.rewardRate * 1e18) /
            totalWeight;
    }

    /// @dev THE settlement point. Both streams are brought up to date here and
    ///      nowhere else, so a change of weight can never credit one and not the
    ///      other. `plotId` 0 settles the streams only.
    function _updateReward(uint256 plotId) internal {
        uint256 perRobin = _perWeight(seeds);
        seeds.rewardPerWeightStored = perRobin;
        seeds.lastUpdateTime = Math.min(block.timestamp, seeds.periodFinish);
        uint256 perEth = _perWeight(ethSeeds);
        ethSeeds.rewardPerWeightStored = perEth;
        ethSeeds.lastUpdateTime = Math.min(block.timestamp, ethSeeds.periodFinish);
        if (plotId != 0) {
            Plot storage p = plots[plotId];
            uint256 w = uint256(p.weight);
            p.rewards += (w * (perRobin - p.rewardPerWeightPaid)) / 1e18;
            p.rewardPerWeightPaid = perRobin;
            p.ethRewards += (w * (perEth - p.ethRewardPerWeightPaid)) / 1e18;
            p.ethRewardPerWeightPaid = perEth;
        }
    }

    /// @dev Starts or extends a stream's window; whatever is left of the old one
    ///      rolls into the new rate. `available` is the balance the stream may
    ///      promise, `duration` the window this stream runs on (they differ).
    function _notify(Stream storage s, uint256 amount, uint256 available, uint256 duration) internal {
        uint256 rate;
        if (block.timestamp >= s.periodFinish) {
            rate = amount / duration;
        } else {
            rate = (amount + (s.periodFinish - block.timestamp) * s.rewardRate) / duration;
        }
        if (rate > available / duration) revert RewardTooHigh();
        s.rewardRate = rate;
        s.lastUpdateTime = block.timestamp;
        s.periodFinish = block.timestamp + duration;
    }

    /// @dev ETH that arrives here joins the stream. Dust is kept but does not
    ///      restart the window, so nobody can stretch the stream with 1 wei.
    function _notifyEth(uint256 amount) internal {
        if (amount < MIN_ETH_NOTIFY) return;
        _updateReward(0);
        _notify(ethSeeds, amount, address(this).balance - ethOwedTotal, ethRewardsDuration);
        emit EthRewardAdded(amount, ethSeeds.rewardRate, ethSeeds.periodFinish);
    }

    function _bankGrowth(Plot storage p) internal {
        if (p.labelhash == bytes32(0)) return;
        p.growth = uint64(Math.min(uint256(p.growth) + (block.timestamp - p.growthAt), GROW_POINTS));
        p.growthAt = uint64(block.timestamp);
    }

    function _checkGrown(uint256 plotId, Plot storage p) internal {
        if (!p.grown && p.growth >= GROW_POINTS) {
            p.grown = true;
            emit Grown(plotId);
        }
    }

    function _dissolve(uint256 plotId, bool stale) internal {
        Plot storage p = plots[plotId];
        bytes32 labelhash = p.labelhash;
        delete plotOfName[labelhash];
        p.labelhash = bytes32(0);
        p.perchedAt = 0;
        _setWeight(plotId, 0);
        emit Unperched(plotId, labelhash, stale);
    }

    function _weightFor(uint256 plotId, Plot storage p) internal view returns (uint32) {
        if (p.labelhash == bytes32(0)) return 0;
        return _weight(plotId, p.labelhash, p.grown);
    }

    function _weight(uint256 plotId, bytes32 labelhash, bool grown) internal view returns (uint32) {
        uint256 w = (grown ? 2 : 1) * uint256(birdTier(labelhash)) * regionMultiplier(land.regionOf(plotId)) * (founders[labelhash] ? 15 : 10);
        return uint32(w);
    }

    /// @dev Call after `_updateReward(plotId)` so the old weight has been paid up.
    function _setWeight(uint256 plotId, uint32 w) internal returns (uint32) {
        Plot storage p = plots[plotId];
        if (p.weight == w) return w;
        totalWeight = totalWeight - p.weight + w;
        p.weight = w;
        emit WeightChanged(plotId, w, totalWeight);
        return w;
    }
}
