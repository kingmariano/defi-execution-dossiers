// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {Ownable2Step} from "@openzeppelin/contracts/access/Ownable2Step.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {IERC721Receiver} from "@openzeppelin/contracts/token/ERC721/IERC721Receiver.sol";
import {Multicall} from "@openzeppelin/contracts/utils/Multicall.sol";

import {ICLPool} from "../interfaces/ICLPool.sol";
import {ICLGauge} from "../interfaces/ICLGauge.sol";
import {ICLFactory} from "../interfaces/ICLFactory.sol";
import {IVoter} from "../interfaces/IVoter.sol";
import {INonfungiblePositionManager} from "../interfaces/INonfungiblePositionManager.sol";
import {IERC20} from "../interfaces/IERC20.sol";
import {TickMath} from "../libraries/TickMath.sol";
import {FullMath} from "../libraries/FullMath.sol";

import {GPv2Order} from "../v7s3/vendor/GPv2Order.sol";
import {
    RemeshIntent3,
    EnvelopeReceipt,
    IManifoldEngine3,
    KIND_REMESH,
    KIND_MINT,
    KIND_ABSORB,
    KIND_SWAP,
    FAMILY_UNIV3
} from "../v7s3/interfaces/IManifoldEngine3.sol";
import {
    EnvelopeSnapshot,
    PositionFacts,
    VerifyIntent,
    Constraint
} from "../v7s3/interfaces/IManifoldVerifier3.sol";
import {
    IManifoldFactory3,
    ICowSettlement,
    IERC721Min,
    IERC1155Min
} from "../v7s3/interfaces/IV7S3Support.sol";
import {
    IERC6909MinRH,
    IChainlinkFeedMin,
    IOwnableMin,
    IVenueLensRH,
    IFablesRWA,
    V4PoolKey,
    KIND_COLLECT,
    KIND_SELL_REWARDS
} from "./interfaces/IV7RHSupport.sol";
import {FeedRow, IFeedRegistry} from "./interfaces/IFeedRegistry.sol";
import {VerifierLibRH, AnchorFacts} from "./VerifierLibRH.sol";

contract ManifoldCoreRH is Ownable2Step, Pausable, ReentrancyGuard, Multicall, IERC721Receiver {

    address public immutable defaultRewardToken;

    address public immutable factory;

    address public immutable cowSettlement;
    address public immutable cowVaultRelayer;
    bytes32 public immutable cowDomainSeparator;

    uint16 public constant MAX_PERF_FEE_BPS = 2000;
    uint16 public immutable perfFeeBps;

    mapping(address => bool) public operators;

    mapping(address => uint256) public rewardBalance;
    mapping(address => uint256) public totalRewardClaimed;

    uint256 public totalRebalances;
    mapping(address => uint256) public poolRebalanceCount;

    mapping(uint256 => mapping(address => uint256)) public dust;
    mapping(address => uint256) public totalDust;

    uint16 public twapWindow;
    uint16 public maxTwapDeviationTicks;

    uint32 public rateLimitWindow;
    uint32 public rateLimitMax;
    uint64 private _rateWindowStart;
    uint32 private _rateOpCount;

    uint16 public maxSwapLossBps;
    uint16 public maxRotateSwapBps;

    mapping(address => bool) public poolAllowlist;

    mapping(uint256 => address) public positionPools;
    mapping(uint256 => address) public positionGauges;
    mapping(uint256 => uint256) public positionPortfolio;
    uint256[] private _positions;

    struct NfpmEntry {
        address clFactory;
        address voter;
        uint8 gaugeKind;
        address rewardToken;
    }

    mapping(uint256 => address) public positionNfpm;
    mapping(address => NfpmEntry) public nfpmEntry;

    mapping(uint256 => bytes32) public positionPoolKey;
    mapping(uint256 => bytes) public alienRefOf;

    mapping(uint256 => uint16) public positionFamily;

    mapping(address => uint8) public poolStakeMode;

    mapping(uint256 => uint256[]) private _portfolioPositions;
    uint256 public portfolioCount;

    mapping(uint16 => address) public engineForFamily;

    mapping(uint16 => address) public lensForFamily;

    struct FamilyGate {
        uint8 placementMode;
        uint8 assetStandard;
        address venue;
    }

    mapping(uint16 => FamilyGate) public familyGate;

    struct AnchorConfig {
        address feed0;
        address feed1;
        uint32 staleAfter;
        uint16 bandTicks;
        uint8 tokDec0;
        uint8 tokDec1;
        uint8 mode;
    }

    mapping(address => AnchorConfig) public poolAnchor;

    struct AlienPool {
        address token0;
        address token1;
        address feed0;
        address feed1;
        uint32 staleAfter;
        uint16 bandTicks;
        uint8 tokDec0;
        uint8 tokDec1;
        bool allowed;
    }

    mapping(bytes32 => AlienPool) public alienPool;

    uint256 public contributedUSD;
    uint256 public withdrawnUSD;

    uint256 public taxedUSD;

    uint64 public booksEpoch;

    struct LastQuote {
        uint256 px;
        uint256 unit;
    }

    mapping(address => LastQuote) public lastGoodQuote;

    struct TokenFeed {
        address feed;
        uint32 staleAfter;
        uint8 tokDec;
        uint8 feedDec;
        int192 minAnswer;
        int192 maxAnswer;
    }

    mapping(address => TokenFeed) public tokenFeed;

    struct PendingFeed {
        address feed;
        uint32 staleAfter;
        uint8 tokDec;
        int192 minAnswer;
        int192 maxAnswer;
        bool exists;

        bytes32 contentHash;
        address proposer;
        uint8 feedDec;
    }

    mapping(address => PendingFeed) public pendingTokenFeed;

    mapping(address => uint256) public presignedSellCap;
    mapping(address => bool) public recognizedToken;

    mapping(address => uint256) public feeOwed;

    uint64 public proposalNonce;

    uint256 public feedRegistryConsented;

    mapping(uint256 => bool) private _wasTracked;

    function _trackKey(address nfpm_, uint256 tokenId) internal pure returns (uint256) {
        return uint256(keccak256(abi.encode(nfpm_, tokenId)));
    }

    mapping(address => bool) private _gaugeApproved;

    event Rebalanced(
        address indexed pool,
        uint256 oldTokenId,
        uint256 newTokenId,
        uint256 rewardsClaimed,
        uint256 burned0,
        uint256 burned1,
        uint256 minted0,
        uint256 minted1,
        int24 newTickLower,
        int24 newTickUpper
    );
    event Rotated(
        address indexed fromPool,
        address indexed toPool,
        uint256 oldTokenId,
        uint256 newTokenId,
        uint256 rewardsClaimed,
        uint256 burned0,
        uint256 burned1,
        uint256 minted0,
        uint256 minted1,
        int24 newTickLower,
        int24 newTickUpper
    );
    event Minted(
        address indexed pool, uint256 tokenId, uint256 amount0, uint256 amount1, int24 tickLower, int24 tickUpper, uint256 portfolioId
    );
    event Deposited(
        address indexed pool, uint256 indexed tokenId, uint256 portfolioId, uint128 liquidity, int24 tickLower, int24 tickUpper
    );
    event Withdrawn(address indexed pool, uint256 indexed tokenId);
    event WithdrawnPartial(address indexed pool, uint256 indexed tokenId, uint16 bps);
    event WithdrawnInKind(address indexed pool, uint256 indexed tokenId, address indexed to);

    event AlienHolderCall(uint8 arm, address indexed venue, uint256 indexed key, uint256 out0, uint256 out1);
    event PoolAllowlistUpdated(address indexed pool, bool allowed);

    event RewardsClaimed(uint256 indexed tokenId, address indexed token, uint256 amount);
    event RewardsWithdrawn(address indexed token, address indexed to, uint256 amount);
    event RewardsSold(address indexed token, uint256 amount, address indexed tokenOut, uint256 received);
    event TokensInjected(address indexed token, uint256 amount, uint256 portfolioId);
    event TokensPulled(address indexed token, address indexed to, uint256 amount);
    event DustAbsorbed(uint256 indexed tokenId, uint256 pid, uint128 addedLiquidity, uint256 used0, uint256 used1);
    event OperatorUpdated(address indexed operator, bool approved);
    event RateLimitUpdated(uint32 window_, uint32 max_);
    event SwapLossLimitUpdated(uint16 bps);
    event RotateSwapLimitUpdated(uint16 swapBps);
    event FeeAccrued(address indexed token, uint256 amount);
    event FeesPushed(address indexed token, address indexed treasury, uint256 amount);

    event FeeFunded(uint256 indexed pid, address indexed token, uint256 amount);

    event TokenFeedSet(address indexed token, address feed, uint32 staleAfter, uint8 tokDec);

    event TokenFeedProposed(
        address indexed token, address feed, uint32 staleAfter, uint8 tokDec, int192 minAnswer, int192 maxAnswer
    );

    event FeeWaived(address indexed token, uint256 amount, uint8 reason);
    event RewardBalanceForced(address indexed token, uint256 oldAmount, uint256 newAmount);
    event PortfolioCreated(uint256 indexed portfolioId);
    event TwapConfigUpdated(uint16 window, uint16 maxDeviationTicks);
    event EmergencyWithdraw(uint256 indexed tokenId, address indexed to);
    event StateForced(uint256 indexed tokenId, address pool, address gauge, uint256 portfolioId);
    event TokensSwept(address indexed token, address indexed to, uint256 amount);
    event AssetSwept(uint8 standard, address indexed token, uint256 id, uint256 amount, address indexed to);
    event DustForced(uint256 indexed pid, address indexed token, uint256 oldAmount, uint256 newAmount);
    event ApprovalRevoked(uint8 assetKind, address indexed asset, address indexed spender, uint256 id);

    event EngineGranted(uint16 indexed family, address engine);
    event NfpmApproved(address indexed nfpm, address clFactory, address voter, uint8 gaugeKind, address rewardToken);
    event LensSet(uint16 indexed family, address lens);
    event FamilyGateSet(uint16 indexed family, uint8 placementMode, uint8 assetStandard, address venue);
    event PoolAnchorSet(address indexed pool, address feed0, address feed1, uint16 bandTicks, uint8 mode);
    event AlienPoolSet(bytes32 indexed poolKey, address token0, address token1, bool allowed);
    event PoolStakeModeSet(address indexed pool, uint8 mode);
    event GaugeSynced(uint256 indexed tokenId, address gauge, bool staked);
    event AlienDeposited(uint16 indexed family, uint256 indexed key, address venue, uint256 id, uint8 standard, bytes32 poolKey, uint256 pid);
    event PositionLiquidated(uint256 indexed key, uint256 out0, uint256 out1);
    event FeesCollected(uint256 indexed key, uint256 got0, uint256 got1);
    event RecognizedTokenSet(address indexed token, bool recognized);
    event FeeSkimmed(address indexed token, uint256 perfFee, uint256 secondLegFee);
    event CowOrderPresigned(bytes orderUid, address indexed sellToken, uint256 capAfter);
    event CowOrderCancelled(bytes orderUid, address indexed sellToken, uint256 capAfter);

    event CowProceedsBooked(address indexed token, uint256 amount);

    event AccumulatorsProposed(uint256 contributed, uint256 withdrawn, uint256 taxed);
    event AccumulatorsForced(uint256 contributed, uint256 withdrawn, uint256 taxed);
    event FeeOwedProposed(address indexed token, uint256 amount);
    event FeeOwedForced(address indexed token, uint256 oldAmount, uint256 newAmount);

    event TokenFeedRejected(address indexed token);

    event TokenFeedSkipped(address indexed token, uint8 reason);
    event AccumulatorsRejected();
    event FeeOwedRejected(address indexed token);

    event EnvelopeVerified(bytes32 pHash, bytes32 outsHash);

    error Unauthorized();
    error InvalidPool();
    error InvalidTokenId();
    error NativeNotSupported();
    error TransferFailed();
    error ZeroAddress();
    error ZeroAmount();
    error AlreadyInitialized();
    error NoSurplus();
    error SlippageExceeded();
    error NoRewards();
    error InvalidPortfolio();
    error GaugeNotAlive();
    error GaugeNotFound();
    error PoolMismatch();
    error RateLimited();
    error PoolNotAllowed();
    error EngineNotGranted();
    error ModuleHashRevoked();
    error UnsupportedFamily();
    error FamilyNotActivated();
    error LensUnavailable();
    error AnchorUnavailable();
    error WrongKind();
    error NfpmNotApproved();
    error GaugeWithdrawFailed();
    error TwapGateOff();
    error BadDecimals();
    error PositionNotHome();
    error OrderShapeInvalid();

    error FeedRequired();

    error FloorDisabled();

    error FeedExposed();

    error NoPendingFeed();

    error ProposalMismatch();

    error RegistryVersion();

    error EpochMoved();

    error CapExceeded();

    error RepairPending();

    error FeeDue(uint256 shortfallUSD);

    error BooksInconsistent();

    error EnvelopeRejected(uint256 code);

    modifier onlyOperator() {
        _checkOperator();
        _;
    }

    modifier opThrottled() {
        _checkRateLimit();
        _;
    }

    function _checkOperator() internal view {
        if (!operators[msg.sender] && msg.sender != owner()) revert Unauthorized();
    }

    function _checkRateLimit() internal {
        if (rateLimitWindow == 0 || msg.sender == owner()) return;
        if (block.timestamp >= _rateWindowStart + rateLimitWindow) {
            _rateWindowStart = uint64(block.timestamp);
            _rateOpCount = 0;
        }

        if (_rateOpCount >= rateLimitMax) revert RateLimited();
        unchecked {
            ++_rateOpCount;
        }
    }

    constructor(
        address _owner,
        address _defaultRewardToken,
        address _factory,
        address _cowSettlement,
        uint16 _perfFeeBps,
        uint16
    ) Ownable(_owner) {
        if (_owner == address(0) || _defaultRewardToken == address(0) || _factory == address(0)) {
            revert ZeroAddress();
        }
        if (_perfFeeBps > MAX_PERF_FEE_BPS) revert ZeroAmount();
        defaultRewardToken = _defaultRewardToken;
        factory = _factory;
        cowSettlement = _cowSettlement;
        cowVaultRelayer = _cowSettlement == address(0) ? address(0) : ICowSettlement(_cowSettlement).vaultRelayer();
        cowDomainSeparator = _cowSettlement == address(0) ? bytes32(0) : ICowSettlement(_cowSettlement).domainSeparator();
        perfFeeBps = _perfFeeBps;
        _setConfigDefaults();

        _initialized = true;
    }

    function initialize(address owner_) external {
        if (_initialized) revert AlreadyInitialized();
        if (msg.sender != factory) revert Unauthorized();
        if (owner_ == address(0)) revert ZeroAddress();
        _initialized = true;
        _transferOwnership(owner_);
        _setConfigDefaults();

        bytes32 rgSlot = _reentrancyGuardStorageSlot();
        assembly ("memory-safe") {
            sstore(rgSlot, 1)
        }
    }

    function _setConfigDefaults() internal {
        twapWindow = 1800;
        maxTwapDeviationTicks = 500;
        rateLimitWindow = 3600;
        rateLimitMax = 120;
        maxSwapLossBps = 100;
        maxRotateSwapBps = 200;
    }

    function setOperator(address _operator, bool approved) external onlyOwner {
        operators[_operator] = approved;
        emit OperatorUpdated(_operator, approved);
    }

    function setRateLimit(uint32 window_, uint32 max_) external onlyOwner {
        if (window_ > 0 && max_ == 0) revert ZeroAmount();
        rateLimitWindow = window_;
        rateLimitMax = max_;
        emit RateLimitUpdated(window_, max_);
    }

    function setMaxSwapLossBps(uint16 bps) external onlyOwner {
        if (bps > 10_000) revert ZeroAmount();
        maxSwapLossBps = bps;
        emit SwapLossLimitUpdated(bps);
    }

    function setMaxRotateSwapBps(uint16 swapBps) external onlyOwner {
        if (swapBps > 10_000) revert ZeroAmount();
        maxRotateSwapBps = swapBps;
        emit RotateSwapLimitUpdated(swapBps);
    }

    function setPoolAllowlistBatch(address[] calldata pools, bool ok) external onlyOwner {
        for (uint256 i; i < pools.length; ++i) {

            if (ok && poolAnchor[pools[i]].mode != 2 && (twapWindow == 0 || maxTwapDeviationTicks == 0)) {
                revert TwapGateOff();
            }

            if (ok) {
                if (
                    tokenFeed[ICLPool(pools[i]).token0()].feed == address(0)
                        || tokenFeed[ICLPool(pools[i]).token1()].feed == address(0)
                ) revert FeedRequired();
            }
            poolAllowlist[pools[i]] = ok;
            emit PoolAllowlistUpdated(pools[i], ok);
        }
    }

    function setTwapConfig(uint16 window, uint16 _maxTwapDeviationTicks) external onlyOwner {
        if (_maxTwapDeviationTicks > 0 && window == 0) revert InvalidPool();
        twapWindow = window;
        maxTwapDeviationTicks = _maxTwapDeviationTicks;
        emit TwapConfigUpdated(window, _maxTwapDeviationTicks);
    }

    function createPortfolio() external onlyOwner returns (uint256 pid) {
        pid = portfolioCount++;
        emit PortfolioCreated(pid);
    }

    function pause() external onlyOperator {
        _pause();
    }

    function unpause() external onlyOwner {
        _unpause();
    }

    function renounceOwnership() public view override onlyOwner {
        revert Unauthorized();
    }

    function setEngine(uint16 family, address _engine) external onlyOwner {
        engineForFamily[family] = _engine;
        emit EngineGranted(family, _engine);
    }

    function setNfpmApproved(address nfpm_, address clFactory, address voter_, uint8 gaugeKind, address rewardToken_)
        external
        onlyOwner
    {
        if (gaugeKind > 2) revert ZeroAmount();
        if (clFactory != address(0) && gaugeKind != 0 && (voter_ == address(0) || rewardToken_ == address(0))) {
            revert ZeroAddress();
        }

        if (clFactory != address(0) && gaugeKind != 0 && tokenFeed[rewardToken_].feed == address(0)) {
            revert FeedRequired();
        }
        nfpmEntry[nfpm_] = NfpmEntry(clFactory, voter_, gaugeKind, rewardToken_);
        emit NfpmApproved(nfpm_, clFactory, voter_, gaugeKind, rewardToken_);
    }

    function setLens(uint16 family, address lens) external onlyOwner {
        if (family == FAMILY_UNIV3) revert UnsupportedFamily();

        if (lens == address(0) && _familyHasPositions(family)) revert FeedExposed();
        lensForFamily[family] = lens;
        emit LensSet(family, lens);
    }

    function _familyHasPositions(uint16 family) internal view returns (bool) {
        uint256 len = _positions.length;
        for (uint256 i; i < len; ++i) {
            if (positionFamily[_positions[i]] == family) return true;
        }
        return false;
    }

    function setFamilyGate(uint16 family, uint8 placementMode, uint8 assetStandard, address venue) external onlyOwner {
        if (family == FAMILY_UNIV3) revert UnsupportedFamily();
        if (placementMode > 2) revert ZeroAmount();
        if (placementMode != 0 && (venue == address(0) || (assetStandard != 2 && assetStandard != 4))) revert ZeroAmount();
        familyGate[family] = FamilyGate(placementMode, assetStandard, venue);
        emit FamilyGateSet(family, placementMode, assetStandard, venue);
    }

    function setPoolAnchor(
        address pool,
        address feed0,
        address feed1,
        uint32 staleAfter,
        uint16 bandTicks,
        uint8 tokDec0,
        uint8 tokDec1,
        uint8 mode
    ) external onlyOwner {
        if (mode != 0 && mode != 2) revert ZeroAmount();
        if (feed0 != address(0) && (feed1 == address(0) || bandTicks == 0 || staleAfter == 0)) revert ZeroAddress();
        if (mode == 2 && feed0 == address(0)) revert ZeroAddress();

        if (feed0 != address(0) && (tokDec0 == 0 || tokDec0 > 30 || tokDec1 == 0 || tokDec1 > 30)) revert BadDecimals();
        poolAnchor[pool] = AnchorConfig(feed0, feed1, staleAfter, bandTicks, tokDec0, tokDec1, mode);
        emit PoolAnchorSet(pool, feed0, feed1, bandTicks, mode);
    }

    function setAlienPool(bytes32 poolKey, AlienPool calldata cfg) external onlyOwner {
        if (cfg.token0 == address(0) || cfg.token1 == address(0)) revert ZeroAddress();
        if (cfg.feed0 == address(0) || cfg.feed1 == address(0) || cfg.bandTicks == 0 || cfg.staleAfter == 0) {
            revert ZeroAddress();
        }

        if (cfg.tokDec0 == 0 || cfg.tokDec0 > 30 || cfg.tokDec1 == 0 || cfg.tokDec1 > 30) revert BadDecimals();

        if (cfg.allowed && (tokenFeed[cfg.token0].feed == address(0) || tokenFeed[cfg.token1].feed == address(0))) {
            revert FeedRequired();
        }
        alienPool[poolKey] = cfg;
        emit AlienPoolSet(poolKey, cfg.token0, cfg.token1, cfg.allowed);
    }

    function setPoolStakeMode(address pool, uint8 mode) external onlyOwner {
        if (mode > 1) revert ZeroAmount();
        poolStakeMode[pool] = mode;
        emit PoolStakeModeSet(pool, mode);
    }

    function setRecognizedToken(address token, bool ok) external onlyOwner {
        recognizedToken[token] = ok;
        emit RecognizedTokenSet(token, ok);
    }

    function proposeTokenFeed(address token, address feed, uint32 staleAfter, uint8 tokDec, int192 minAnswer, int192 maxAnswer)
        external
    {
        if (msg.sender != IOwnableMin(factory).owner()) revert Unauthorized();
        uint8 fDec;
        if (feed != address(0)) {
            if (staleAfter == 0 || tokDec == 0 || tokDec > 30) revert BadDecimals();

            if (minAnswer <= 0 || maxAnswer <= minAnswer || maxAnswer - minAnswer < 2) revert BadDecimals();

            try IChainlinkFeedMin(feed).decimals() returns (uint8 d) {
                fDec = d;
            } catch {
                revert BadDecimals();
            }
            if (uint256(fDec) + tokDec > 59) revert BadDecimals();
        }

        uint64 nonce = ++proposalNonce;
        pendingTokenFeed[token] = PendingFeed(
            feed,
            staleAfter,
            tokDec,
            minAnswer,
            maxAnswer,
            true,
            keccak256(abi.encode(token, feed, staleAfter, tokDec, minAnswer, maxAnswer, fDec, nonce)),
            msg.sender,
            fDec
        );
        emit TokenFeedProposed(token, feed, staleAfter, tokDec, minAnswer, maxAnswer);
    }

    function acceptTokenFeed(address token, bytes32 contentHash) external onlyOwner {
        PendingFeed memory p = pendingTokenFeed[token];
        if (!p.exists) revert NoPendingFeed();

        if (p.contentHash != contentHash) revert ProposalMismatch();

        if (p.proposer != IOwnableMin(factory).owner()) revert ProposalMismatch();
        delete pendingTokenFeed[token];
        if (p.feed == address(0)) {
            if (_tokenExposed(token)) revert FeedExposed();
            delete tokenFeed[token];
            emit TokenFeedSet(token, address(0), 0, 0);
            return;
        }

        if (tokenFeed[token].feed != address(0) && _tokenExposed(token)) revert FeedExposed();
        uint8 fDec;
        try IChainlinkFeedMin(p.feed).decimals() returns (uint8 d) {
            fDec = d;
        } catch {
            revert BadDecimals();
        }

        if (fDec != p.feedDec) revert ProposalMismatch();
        if (uint256(fDec) + p.tokDec > 59) revert BadDecimals();
        tokenFeed[token] = TokenFeed(p.feed, p.staleAfter, p.tokDec, fDec, p.minAnswer, p.maxAnswer);
        emit TokenFeedSet(token, p.feed, p.staleAfter, p.tokDec);
    }

    function rejectTokenFeed(address token) external onlyOwner {
        if (!pendingTokenFeed[token].exists) revert NoPendingFeed();
        delete pendingTokenFeed[token];
        emit TokenFeedRejected(token);
    }

    function acceptFeedRegistry(uint256 version) external onlyOwner {
        if (version != IFeedRegistry(factory).feedRegistryVersion()) revert RegistryVersion();
        (address[] memory tokens, FeedRow[] memory rows) = IFeedRegistry(factory).feedRegistryRows();
        for (uint256 i; i < tokens.length; ++i) {
            address token = tokens[i];
            FeedRow memory r = rows[i];
            TokenFeed storage live = tokenFeed[token];
            if (r.feed == address(0)) {
                if (live.feed == address(0)) continue;
                if (_tokenExposed(token)) {
                    emit TokenFeedSkipped(token, 1);
                    continue;
                }
                delete tokenFeed[token];
                emit TokenFeedSet(token, address(0), 0, 0);
                continue;
            }
            if (
                live.feed == r.feed && live.staleAfter == r.staleAfter && live.tokDec == r.tokDec
                    && live.feedDec == r.feedDec && live.minAnswer == r.minAnswer && live.maxAnswer == r.maxAnswer
            ) continue;
            if (live.feed != address(0) && _tokenExposed(token)) {
                emit TokenFeedSkipped(token, 1);
                continue;
            }

            (bool s, bytes memory ret) = r.feed.staticcall{gas: 100_000}(abi.encodeWithSelector(IChainlinkFeedMin.decimals.selector));
            uint256 word = (s && ret.length >= 32) ? abi.decode(ret, (uint256)) : type(uint256).max;
            if (word > 255 || word != r.feedDec || word + r.tokDec > 59) {
                emit TokenFeedSkipped(token, 2);
                continue;
            }
            uint8 fDec = uint8(word);
            tokenFeed[token] = TokenFeed(r.feed, r.staleAfter, r.tokDec, fDec, r.minAnswer, r.maxAnswer);
            emit TokenFeedSet(token, r.feed, r.staleAfter, r.tokDec);
        }
        feedRegistryConsented = version;
    }

    function _tokenExposed(address token) internal view returns (bool) {

        if (totalDust[token] > 0 || rewardBalance[token] > 0 || presignedSellCap[token] != 0 || feeOwed[token] != 0) {
            return true;
        }
        uint256 len = _positions.length;
        for (uint256 i; i < len; ++i) {
            uint256 key = _positions[i];
            if (alienRefOf[key].length != 0) {
                AlienPool memory ap = alienPool[positionPoolKey[key]];
                if (ap.token0 == token || ap.token1 == token) return true;
            } else {
                try INonfungiblePositionManager(positionNfpm[key]).positions(key) returns (
                    uint96, address, address pt0, address pt1, int24, int24, int24, uint128, uint256, uint256, uint128, uint128
                ) {
                    if (pt0 == token || pt1 == token) return true;
                } catch {
                    return true;
                }
            }
        }
        return false;
    }

    function forceSetState(uint256 tokenId, address nfpm_, address pool, address gauge, uint256 pid, bool nftOrigin_)
        external
        onlyOwner
    {
        bool wasUntracked = positionPools[tokenId] == address(0);

        if (!wasUntracked && alienRefOf[tokenId].length != 0 && pool != address(0)) revert UnsupportedFamily();
        if (!wasUntracked) _removePosition(tokenId);

        positionNfpm[tokenId] = nfpm_;
        positionPools[tokenId] = pool;
        positionGauges[tokenId] = gauge;
        positionPortfolio[tokenId] = pid;

        nftOrigin_;

        if (pool != address(0)) {
            _positions.push(tokenId);
            _wasTracked[_trackKey(nfpm_, tokenId)] = true;
            if (pid < portfolioCount) _portfolioPositions[pid].push(tokenId);
            if (wasUntracked) {

                (bool okV, address a, address b, uint256 amtA, uint256 amtB) = _positionAmounts(tokenId, pool);
                if (!okV) revert FeedRequired();
                _creditContribution(a, amtA);
                _creditContribution(b, amtB);
            }
        }

        emit StateForced(tokenId, pool, gauge, pid);
        _bumpBooks();
    }

    function forceSetDust(uint256 pid, address token, uint256 amount) external onlyOwner {
        if (pid >= portfolioCount) revert InvalidPortfolio();
        uint256 old = dust[pid][token];
        if (amount > old) revert CapExceeded();
        dust[pid][token] = amount;
        totalDust[token] = totalDust[token] - old + amount;
        _bumpBooks();
        emit DustForced(pid, token, old, amount);
    }

    function forceSetRewardBalance(address token, uint256 amount) external onlyOwner {
        uint256 old = rewardBalance[token];
        if (amount > old) revert CapExceeded();
        rewardBalance[token] = amount;
        emit RewardBalanceForced(token, old, amount);
    }

    struct PendingAccumulators {
        uint256 contributed;
        uint256 withdrawn;
        uint256 taxed;
        bool exists;

        bytes32 contentHash;
        address proposer;
        uint64 epoch;
    }

    PendingAccumulators public pendingAccumulators;

    struct PendingFeeOwed {
        uint256 amount;
        bool exists;

        bytes32 contentHash;
        address proposer;
        uint64 epoch;
    }

    mapping(address => PendingFeeOwed) public pendingFeeOwed;

    bool private _initialized;

    function proposeSetAccumulators(uint256 contributed, uint256 withdrawn, uint256 taxed) external {
        if (msg.sender != IOwnableMin(factory).owner()) revert Unauthorized();
        uint64 nonce = ++proposalNonce;
        pendingAccumulators = PendingAccumulators(
            contributed,
            withdrawn,
            taxed,
            true,
            keccak256(abi.encode(contributed, withdrawn, taxed, nonce)),
            msg.sender,
            booksEpoch
        );
        emit AccumulatorsProposed(contributed, withdrawn, taxed);
    }

    function acceptSetAccumulators(bytes32 contentHash) external onlyOwner {
        PendingAccumulators memory p = pendingAccumulators;
        if (!p.exists) revert NoPendingFeed();
        if (p.contentHash != contentHash) revert ProposalMismatch();
        if (p.proposer != IOwnableMin(factory).owner()) revert ProposalMismatch();

        if (p.epoch != booksEpoch) revert EpochMoved();

        if ((p.withdrawn > p.contributed ? p.withdrawn - p.contributed : 0) > p.taxed) revert BooksInconsistent();
        delete pendingAccumulators;
        contributedUSD = p.contributed;
        withdrawnUSD = p.withdrawn;
        taxedUSD = p.taxed;
        _bumpBooks();
        emit AccumulatorsForced(p.contributed, p.withdrawn, p.taxed);
    }

    function rejectSetAccumulators() external onlyOwner {
        if (!pendingAccumulators.exists) revert NoPendingFeed();
        delete pendingAccumulators;
        emit AccumulatorsRejected();
    }

    function proposeSetFeeOwed(address token, uint256 amount) external {
        if (msg.sender != IOwnableMin(factory).owner()) revert Unauthorized();
        uint64 nonce = ++proposalNonce;
        pendingFeeOwed[token] = PendingFeeOwed(
            amount,
            true,
            keccak256(abi.encode(token, amount, nonce)),
            msg.sender,
            booksEpoch
        );
        emit FeeOwedProposed(token, amount);
    }

    function acceptSetFeeOwed(address token, bytes32 contentHash) external onlyOwner {
        PendingFeeOwed memory p = pendingFeeOwed[token];
        if (!p.exists) revert NoPendingFeed();
        if (p.contentHash != contentHash) revert ProposalMismatch();
        if (p.proposer != IOwnableMin(factory).owner()) revert ProposalMismatch();
        if (p.epoch != booksEpoch) revert EpochMoved();
        uint256 old = feeOwed[token];
        delete pendingFeeOwed[token];
        feeOwed[token] = p.amount;
        _bumpBooks();
        emit FeeOwedForced(token, old, p.amount);
    }

    function rejectSetFeeOwed(address token) external onlyOwner {
        if (!pendingFeeOwed[token].exists) revert NoPendingFeed();
        delete pendingFeeOwed[token];
        emit FeeOwedRejected(token);
    }

    function pendingFeedHash(address token) external view returns (bytes32) {
        return pendingTokenFeed[token].contentHash;
    }

    function pendingAccumulatorsHash() external view returns (bytes32) {
        return pendingAccumulators.contentHash;
    }

    function pendingFeeOwedHash(address token) external view returns (bytes32) {
        return pendingFeeOwed[token].contentHash;
    }

    function sweep(address token, address to) external onlyOwner nonReentrant {
        uint256 bal = IERC20(token).balanceOf(address(this));
        uint256 reserved = _reserved(token);
        if (bal <= reserved) revert NoSurplus();
        uint256 surplus = bal - reserved;
        uint256 fee = _feeGate(token, surplus);
        _safeTransfer(token, to, surplus - fee);
        emit TokensSwept(token, to, surplus - fee);
    }

    function sweep721(address token, uint256 tokenId, address to) external onlyOwner nonReentrant {
        if (to == address(0)) revert ZeroAddress();
        if (positionPools[tokenId] != address(0) && positionNfpm[tokenId] == token) {
            _chargeInKind(tokenId, positionPools[tokenId], false);
            _removePosition(tokenId);
        } else {
            uint256 k2 = uint256(keccak256(abi.encode(token, tokenId, uint8(2))));
            if (positionPools[k2] != address(0)) {
                _chargeInKind(k2, positionPools[k2], false);
                _removePosition(k2);
            }
        }
        IERC721Min(token).transferFrom(address(this), to, tokenId);
        emit AssetSwept(2, token, tokenId, 1, to);
    }

    function sweep1155(address token, uint256 id, uint256 amount, address to) external onlyOwner nonReentrant {
        if (to == address(0)) revert ZeroAddress();
        IERC1155Min(token).safeTransferFrom(address(this), to, id, amount, "");
        emit AssetSwept(3, token, id, amount, to);
    }

    function sweep6909(address token, uint256 id, uint256 amount, address to) external onlyOwner nonReentrant {
        if (to == address(0)) revert ZeroAddress();
        uint256 k = uint256(keccak256(abi.encode(token, id, uint8(4))));
        if (positionPools[k] != address(0)) {
            _chargeInKind(k, positionPools[k], false);
            _removePosition(k);
        }
        if (!IERC6909MinRH(token).transfer(to, id, amount)) revert TransferFailed();
        emit AssetSwept(4, token, id, amount, to);
    }

    function revokeApproval(uint8 assetKind, address asset, address spender, uint256 id) external onlyOwner {
        if (assetKind == 1) {
            _safeApprove(asset, spender, 0);
        } else if (assetKind == 2) {
            IERC721Min(asset).setApprovalForAll(spender, false);
            _gaugeApproved[spender] = false;
        } else if (assetKind == 3) {
            IERC1155Min(asset).setApprovalForAll(spender, false);
        } else if (assetKind == 4) {
            IERC6909MinRH(asset).setOperator(spender, false);
        } else if (assetKind == 5) {
            IERC6909MinRH(asset).approve(spender, id, 0);
        } else {
            revert ZeroAmount();
        }
        emit ApprovalRevoked(assetKind, asset, spender, id);
    }

    function getPositions() external view returns (uint256[] memory) {
        return _positions;
    }

    function getPortfolioPositions(uint256 pid) external view returns (uint256[] memory) {
        return _portfolioPositions[pid];
    }

    function available(uint256 pid, address token) external view returns (uint256) {
        return _available(pid, token);
    }

    function getDust(uint256 pid, address token) external view returns (uint256) {
        return dust[pid][token];
    }

    function approvedNfpm(address nfpm_) external view returns (bool) {
        return nfpmEntry[nfpm_].clFactory != address(0);
    }

    function deposit(address nfpm_, address pool, uint256 tokenId, uint256 pid) external whenNotPaused nonReentrant onlyOwner {
        NfpmEntry memory en = nfpmEntry[nfpm_];
        if (en.clFactory == address(0)) revert NfpmNotApproved();
        if (positionPools[tokenId] != address(0)) revert InvalidTokenId();
        if (pid == 0 && portfolioCount == 0) {
            portfolioCount = 1;
            emit PortfolioCreated(0);
        }
        if (pid >= portfolioCount) revert InvalidPortfolio();
        if (pool == address(0)) revert InvalidPool();

        INonfungiblePositionManager nfpm = INonfungiblePositionManager(nfpm_);
        (,, address t0, address t1, int24 ts,,,,,,,) = nfpm.positions(tokenId);

        if (ICLFactory(en.clFactory).getPool(t0, t1, ts) != pool) revert PoolMismatch();
        if (ICLPool(pool).nft() != nfpm_) revert PoolMismatch();

        nfpm.safeTransferFrom(msg.sender, address(this), tokenId);

        (,,,,, int24 _tickLower, int24 _tickUpper, uint128 _liq, uint256 _fgi0, uint256 _fgi1, uint128 _owed0, uint128 _owed1)
            = nfpm.positions(tokenId);

        {

            (bool okP, uint160 sqrtP) = _pairSqrtP(t0, t1);
            if (!okP) revert FeedRequired();
            (uint256 p0, uint256 p1) = VerifierLibRH.principalAt(sqrtP, _tickLower, _tickUpper, _liq);
            (uint256 lo0, uint256 lo1) = _pokedOwed(pool, _tickLower, _tickUpper, _liq, _fgi0, _fgi1, _owed0, _owed1);
            _creditContribution(t0, p0 + lo0);
            _creditContribution(t1, p1 + lo1);
        }

        _maybeStake(pool, tokenId);

        bool firstEntry = !_wasTracked[_trackKey(nfpm_, tokenId)];
        _wasTracked[_trackKey(nfpm_, tokenId)] = true;
        if (en.gaugeKind == 2) {
            address g2 = _claimGauge(tokenId, pool, 2);
            address rt2 = en.rewardToken == address(0) ? defaultRewardToken : en.rewardToken;
            if (g2 != address(0) && rt2 != address(0)) {
                uint256 rb2 = IERC20(rt2).balanceOf(address(this));
                try ICLGauge(g2).getReward(tokenId) {} catch {}
                uint256 got2 = IERC20(rt2).balanceOf(address(this)) - rb2;
                if (got2 > 0) {
                    rewardBalance[rt2] += got2;
                    totalRewardClaimed[rt2] += got2;
                    if (firstEntry) _creditContribution(rt2, got2);
                    emit RewardsClaimed(tokenId, rt2, got2);
                }
            }
        }

        positionNfpm[tokenId] = nfpm_;
        positionPools[tokenId] = pool;
        positionPortfolio[tokenId] = pid;
        _positions.push(tokenId);
        _portfolioPositions[pid].push(tokenId);

        emit Deposited(pool, tokenId, pid, _liq, _tickLower, _tickUpper);
    }

    function depositAlien(uint16 family, bytes calldata ref, uint256 amount6909, uint256 pid)
        external
        whenNotPaused
        nonReentrant
        onlyOwner
    {
        if (family == FAMILY_UNIV3) revert UnsupportedFamily();
        _checkFamilyActive(family);
        if (pid == 0 && portfolioCount == 0) {
            portfolioCount = 1;
            emit PortfolioCreated(0);
        }
        if (pid >= portfolioCount) revert InvalidPortfolio();

        (address venue, uint256 id, uint8 std) = _alienRef(ref);
        FamilyGate memory g = familyGate[family];
        if (venue != g.venue || std != g.assetStandard) revert PoolMismatch();

        if (keccak256(ref) != keccak256(abi.encode(venue, id, std))) revert OrderShapeInvalid();

        uint256 key = uint256(keccak256(ref));
        if (positionPools[key] != address(0)) revert InvalidTokenId();

        if (std == 4) {
            if (amount6909 == 0) revert ZeroAmount();
            if (!IERC6909MinRH(venue).transferFrom(msg.sender, address(this), id, amount6909)) revert TransferFailed();
            if (IERC6909MinRH(venue).balanceOf(address(this), id) < amount6909) revert PositionNotHome();
        } else {
            IERC721Min(venue).transferFrom(msg.sender, address(this), id);
            if (IERC721Min(venue).ownerOf(id) != address(this)) revert PositionNotHome();
        }

        (bytes32 poolId,,,, int24 _atl, int24 _atu, uint128 _aliq, uint128 _ao0, uint128 _ao1) = _lensRead(family, venue, ref);
        if (alienPool[poolId].token0 == address(0)) revert PoolNotAllowed();

        if (std == 4 && _aliq > amount6909) _aliq = uint128(amount6909);

        positionNfpm[key] = venue;
        positionPools[key] = venue;
        positionPoolKey[key] = poolId;
        alienRefOf[key] = ref;
        positionFamily[key] = family;
        positionPortfolio[key] = pid;
        _positions.push(key);
        _wasTracked[key] = true;
        _portfolioPositions[pid].push(key);

        {
            AlienPool memory apGrant = alienPool[poolId];
            (bool okP, uint160 sqrtP) = _pairSqrtP(apGrant.token0, apGrant.token1);
            if (!okP) revert FeedRequired();
            (uint256 p0, uint256 p1) = VerifierLibRH.principalAt(sqrtP, _atl, _atu, _aliq);
            _creditContribution(apGrant.token0, p0 + _ao0);
            _creditContribution(apGrant.token1, p1 + _ao1);
        }

        emit AlienDeposited(family, key, venue, id, std, poolId, pid);
    }

    function withdraw(uint256 tokenId, uint256 a0Min, uint256 a1Min, uint256 deadline) external nonReentrant onlyOwner {
        address pool = positionPools[tokenId];
        if (pool == address(0)) revert InvalidTokenId();
        if (alienRefOf[tokenId].length != 0) revert UnsupportedFamily();
        INonfungiblePositionManager nfpm = INonfungiblePositionManager(positionNfpm[tokenId]);

        (,, address token0, address token1,,,,,,,,) = nfpm.positions(tokenId);

        _unstakeAndCaptureRewards(tokenId);

        (,,,,,,, uint128 liq,,,,) = nfpm.positions(tokenId);
        if (liq > 0) {
            nfpm.decreaseLiquidity(
                INonfungiblePositionManager.DecreaseLiquidityParams({
                    tokenId: tokenId,
                    liquidity: liq,
                    amount0Min: a0Min,
                    amount1Min: a1Min,
                    deadline: deadline == 0 ? block.timestamp : deadline
                })
            );
        }
        nfpm.collect(
            INonfungiblePositionManager.CollectParams({
                tokenId: tokenId,
                recipient: address(this),
                amount0Max: type(uint128).max,
                amount1Max: type(uint128).max
            })
        );
        try nfpm.burn(tokenId) {} catch {}

        uint256 pid = positionPortfolio[tokenId];
        _removePosition(tokenId);

        _creditDust(pid, token0);
        _creditDust(pid, token1);

        emit Withdrawn(pool, tokenId);
    }

    function withdrawPartial(uint256 tokenId, uint16 bps, uint256 a0Min, uint256 a1Min, uint256 deadline)
        external
        nonReentrant
        onlyOwner
    {
        address pool = positionPools[tokenId];
        if (pool == address(0)) revert InvalidTokenId();
        if (alienRefOf[tokenId].length != 0) revert UnsupportedFamily();
        if (bps == 0 || bps >= 10_000) revert ZeroAmount();
        INonfungiblePositionManager nfpm = INonfungiblePositionManager(positionNfpm[tokenId]);

        (,, address token0, address token1,,,,,,,,) = nfpm.positions(tokenId);

        _unstakeAndCaptureRewards(tokenId);

        (,,,,,,, uint128 liq,,,,) = nfpm.positions(tokenId);
        uint128 part = uint128(uint256(liq) * bps / 10_000);
        if (part == 0) revert ZeroAmount();
        nfpm.decreaseLiquidity(
            INonfungiblePositionManager.DecreaseLiquidityParams({
                tokenId: tokenId,
                liquidity: part,
                amount0Min: a0Min,
                amount1Min: a1Min,
                deadline: deadline == 0 ? block.timestamp : deadline
            })
        );
        nfpm.collect(
            INonfungiblePositionManager.CollectParams({
                tokenId: tokenId,
                recipient: address(this),
                amount0Max: type(uint128).max,
                amount1Max: type(uint128).max
            })
        );

        uint256 pid = positionPortfolio[tokenId];

        _creditDust(pid, token0);
        _creditDust(pid, token1);

        _bumpBooks();
        _maybeStake(pool, tokenId);

        emit WithdrawnPartial(pool, tokenId, bps);
    }

    function withdrawInKind(uint256 tokenId, address to) external nonReentrant onlyOwner {
        if (to == address(0)) revert ZeroAddress();
        address pool = positionPools[tokenId];
        if (pool == address(0)) revert InvalidTokenId();

        _chargeInKindFee(tokenId, pool);

        bytes memory ref = alienRefOf[tokenId];
        if (ref.length != 0) {
            (address venue, uint256 id, uint8 std) = _alienRef(ref);
            _removePosition(tokenId);
            if (std == 4) {
                uint256 bal = IERC6909MinRH(venue).balanceOf(address(this), id);
                if (bal == 0) revert ZeroAmount();
                if (!IERC6909MinRH(venue).transfer(to, id, bal)) revert TransferFailed();
            } else {
                IERC721Min(venue).transferFrom(address(this), to, id);
            }
            emit WithdrawnInKind(venue, tokenId, to);
            return;
        }

        INonfungiblePositionManager nfpm = INonfungiblePositionManager(positionNfpm[tokenId]);

        _unstakeAndCaptureRewards(tokenId);
        _removePosition(tokenId);
        nfpm.safeTransferFrom(address(this), to, tokenId);

        emit WithdrawnInKind(pool, tokenId, to);
    }

    function alienWithdrawAsHolder(uint256 key, uint128 liquidity, uint128 min0, uint128 min1, uint256 deadline)
        external
        nonReentrant
        onlyOwner
    {
        if (liquidity == 0) revert ZeroAmount();
        (address venue, uint256 id, V4PoolKey memory pk, int24 tl, int24 tu) = _holderRef(key);
        uint256 pid = positionPortfolio[key];

        if (liquidity == IERC6909MinRH(venue).balanceOf(address(this), id)) {
            _removePosition(key);
        }
        uint256 b0 = IERC20(pk.currency0).balanceOf(address(this));
        uint256 b1 = IERC20(pk.currency1).balanceOf(address(this));
        IFablesRWA(venue).withdraw(pk, tl, tu, liquidity, address(this), min0, min1, deadline);
        _holderCredit(1, venue, key, pid, pk, b0, b1);
    }

    function alienClaimFeesAsHolder(uint16 family, uint256 rangeId, uint256 pid, uint16 maxFeeBps)
        external
        nonReentrant
        onlyOwner
    {
        if (pid >= portfolioCount) revert InvalidPortfolio();
        FamilyGate memory g = familyGate[family];
        if (g.placementMode == 0 || g.assetStandard != 4 || g.venue == address(0)) revert PoolMismatch();
        (V4PoolKey memory pk, int24 tl, int24 tu, bool set) = IFablesRWA(g.venue).rangeKey(rangeId);
        if (!set || pk.hooks != g.venue) revert InvalidPool();
        if (pk.currency0 == address(0)) revert NativeNotSupported();
        if (alienPool[keccak256(abi.encode(pk))].token0 == address(0)) revert PoolNotAllowed();
        uint256 b0 = IERC20(pk.currency0).balanceOf(address(this));
        uint256 b1 = IERC20(pk.currency1).balanceOf(address(this));
        IFablesRWA(g.venue).claimFees(pk, tl, tu, address(this), maxFeeBps);
        _holderCredit(2, g.venue, rangeId, pid, pk, b0, b1);
    }

    function _holderRef(uint256 key)
        internal
        view
        returns (address venue, uint256 id, V4PoolKey memory pk, int24 tl, int24 tu)
    {
        bytes memory ref = alienRefOf[key];
        if (ref.length == 0) revert InvalidTokenId();
        uint8 std;
        (venue, id, std) = _alienRef(ref);
        if (std != 4 || venue != familyGate[positionFamily[key]].venue) revert PoolMismatch();
        bool set;
        (pk, tl, tu, set) = IFablesRWA(venue).rangeKey(id);
        if (!set || pk.hooks != venue) revert InvalidPool();
        if (pk.currency0 == address(0)) revert NativeNotSupported();
    }

    function _holderCredit(uint8 arm, address venue, uint256 key, uint256 pid, V4PoolKey memory pk, uint256 b0, uint256 b1)
        internal
    {
        uint256 out0 = IERC20(pk.currency0).balanceOf(address(this)) - b0;
        uint256 out1 = IERC20(pk.currency1).balanceOf(address(this)) - b1;
        _creditDust(pid, pk.currency0);
        _creditDust(pid, pk.currency1);
        emit AlienHolderCall(arm, venue, key, out0, out1);
    }

    function emergencyWithdraw(uint256 tokenId, address to) external onlyOwner nonReentrant {
        if (to == address(0)) to = owner();

        bytes memory ref = alienRefOf[tokenId];
        if (ref.length != 0) {

            (address venue, uint256 id, uint8 std) = _alienRef(ref);
            if (std == 4) {

                uint256 bal = IERC6909MinRH(venue).balanceOf(address(this), id);
                if (bal == 0) return;
                _chargeInKind(tokenId, positionPools[tokenId], true);
                _removePosition(tokenId);
                if (!IERC6909MinRH(venue).transfer(to, id, bal)) revert TransferFailed();
                emit EmergencyWithdraw(tokenId, to);
            } else {

                bool sent;
                try IERC721Min(venue).transferFrom(address(this), to, id) {
                    sent = true;
                } catch {}
                if (sent) {
                    _chargeInKind(tokenId, positionPools[tokenId], true);
                    _removePosition(tokenId);
                    emit EmergencyWithdraw(tokenId, to);
                }
            }
            return;
        }

        INonfungiblePositionManager nfpm = INonfungiblePositionManager(positionNfpm[tokenId]);
        if (address(nfpm) == address(0)) revert InvalidTokenId();

        (,, address token0, address token1,,,,,,,,) = nfpm.positions(tokenId);
        uint256 t0B = IERC20(token0).balanceOf(address(this));
        uint256 t1B = IERC20(token1).balanceOf(address(this));

        address gauge = positionGauges[tokenId];

        bool gaugeRecovered = true;
        if (gauge != address(0)) {
            try ICLGauge(gauge).withdraw(tokenId) {}
            catch {
                try IERC721Min(address(nfpm)).ownerOf(tokenId) returns (address holder) {
                    gaugeRecovered = holder != gauge;
                } catch {
                    gaugeRecovered = true;
                }
            }
        }

        try nfpm.positions(tokenId) returns (
            uint96, address, address, address, int24, int24, int24, uint128 liq, uint256, uint256, uint128, uint128
        ) {
            if (liq > 0) {
                try nfpm.decreaseLiquidity(
                    INonfungiblePositionManager.DecreaseLiquidityParams({
                        tokenId: tokenId,
                        liquidity: liq,
                        amount0Min: 0,
                        amount1Min: 0,
                        deadline: block.timestamp
                    })
                ) {} catch {}
            }
        } catch {}

        try nfpm.collect(
            INonfungiblePositionManager.CollectParams({
                tokenId: tokenId,
                recipient: address(this),
                amount0Max: type(uint128).max,
                amount1Max: type(uint128).max
            })
        ) {} catch {}
        try nfpm.burn(tokenId) {}
        catch {
            try nfpm.safeTransferFrom(address(this), to, tokenId) {} catch {}
        }

        if (positionPools[tokenId] != address(0) && gaugeRecovered) _removePosition(tokenId);

        uint256 a0 = IERC20(token0).balanceOf(address(this)) - t0B;
        uint256 a1 = IERC20(token1).balanceOf(address(this)) - t1B;
        if (a0 > 0) {
            uint256 f0_ = _feeGate(token0, a0);
            _safeTransfer(token0, to, a0 - f0_);
        }
        if (a1 > 0) {
            uint256 f1_ = _feeGate(token1, a1);
            _safeTransfer(token1, to, a1 - f1_);
        }

        emit EmergencyWithdraw(tokenId, to);
    }

    function injectTokens(uint256 pid, address token, uint256 amount) external nonReentrant onlyOwner {
        if (pid >= portfolioCount) revert InvalidPortfolio();
        if (amount == 0) revert ZeroAmount();
        uint256 before = IERC20(token).balanceOf(address(this));
        _safeTransferFrom(token, msg.sender, address(this), amount);
        uint256 got = IERC20(token).balanceOf(address(this)) - before;
        dust[pid][token] += got;
        totalDust[token] += got;

        _creditContribution(token, got);
        emit TokensInjected(token, got, pid);
    }

    function pullTokens(uint256 pid, address token, uint256 amount, address to) external nonReentrant onlyOwner {
        if (amount == 0) revert ZeroAmount();
        if (to == address(0)) revert ZeroAddress();
        if (dust[pid][token] < amount) revert NoSurplus();
        dust[pid][token] -= amount;
        totalDust[token] -= amount;

        uint256 fee = _feeGate(token, amount);
        _safeTransfer(token, to, amount - fee);
        emit TokensPulled(token, to, amount - fee);
    }

    function pushFees(address token) external nonReentrant {
        PendingFeeOwed storage pf = pendingFeeOwed[token];
        if (pf.exists && pf.proposer == IOwnableMin(factory).owner()) revert RepairPending();
        uint256 owed = feeOwed[token];
        if (owed == 0) revert ZeroAmount();
        uint256 bal = IERC20(token).balanceOf(address(this));
        uint256 pay = owed < bal ? owed : bal;
        if (pay == 0) revert ZeroAmount();
        feeOwed[token] = owed - pay;
        _bumpBooks();
        address trez = IManifoldFactory3(factory).treasury();
        _safeTransfer(token, trez, pay);

        _bookCowProceeds(token);
        emit FeesPushed(token, trez, pay);
    }

    function fundFee(uint256 pid, address token, uint256 amount) external nonReentrant onlyOwner {
        if (pid >= portfolioCount) revert InvalidPortfolio();
        if (amount == 0) revert ZeroAmount();
        uint256 before = IERC20(token).balanceOf(address(this));
        _safeTransferFrom(token, msg.sender, address(this), amount);
        uint256 got = IERC20(token).balanceOf(address(this)) - before;
        dust[pid][token] += got;
        totalDust[token] += got;
        emit FeeFunded(pid, token, got);
    }

    function _creditContribution(address token, uint256 amount) internal {
        if (amount == 0) return;
        if (pendingTokenFeed[token].exists) revert FeedRequired();
        (uint256 px, uint256 unit, bool ok) = _feedQuote(token);
        if (!ok) revert FeedRequired();
        if (px > unit && amount > FullMath.mulDiv(uint256(1) << 200, unit, px)) revert FeedRequired();
        lastGoodQuote[token] = LastQuote(px, unit);
        contributedUSD += FullMath.mulDiv(amount, px, unit);
        _bumpBooks();
    }

    function _feedAnswer(TokenFeed memory tf) internal view returns (int256 answer, uint8 dec, bool ok) {
        if (tf.feed == address(0)) return (0, 0, false);

        (bool s, bytes memory ret) = tf.feed.staticcall(abi.encodeWithSelector(IChainlinkFeedMin.latestRoundData.selector));
        if (!s || ret.length < 5 * 32) return (0, 0, false);
        (, int256 a,, uint256 u,) = abi.decode(ret, (uint256, int256, uint256, uint256, uint256));
        {

            if (a <= 0 || u > block.timestamp || block.timestamp - u > tf.staleAfter) return (0, 0, false);

            if (a <= tf.minAnswer || a >= tf.maxAnswer) return (0, 0, false);
            if (uint256(tf.feedDec) + tf.tokDec > 59) return (0, 0, false);
            if (uint256(a) > type(uint192).max) return (0, 0, false);
            return (a, tf.feedDec, true);
        }
    }

    function _feedQuote(address token) internal view returns (uint256 pxScaled, uint256 unit, bool ok) {
        TokenFeed memory tf = tokenFeed[token];
        (int256 a, uint8 d, bool okA) = _feedAnswer(tf);
        if (!okA) return (0, 0, false);
        pxScaled = uint256(a) * 1e18;
        unit = 10 ** (uint256(d) + tf.tokDec);
        ok = true;
    }

    function _usdValue(address token, uint256 amount) internal view returns (uint256 usd, bool ok) {
        (uint256 px, uint256 unit, bool okQ) = _feedQuote(token);
        if (!okQ) return (0, false);
        if (px > unit && amount > FullMath.mulDiv(uint256(1) << 200, unit, px)) return (0, false);
        return (FullMath.mulDiv(amount, px, unit), true);
    }

    function _pairSqrtP(address tA, address tB) internal view returns (bool ok, uint160 sqrtP) {
        TokenFeed memory fa = tokenFeed[tA];
        TokenFeed memory fb = tokenFeed[tB];
        (int256 a0, uint8 d0, bool ok0) = _feedAnswer(fa);
        (int256 a1, uint8 d1, bool ok1) = _feedAnswer(fb);
        if (!ok0 || !ok1) return (false, 0);
        (bool okT, int24 tick) = VerifierLibRH.anchorTickFromFeeds(a0, a1, d0, d1, fa.tokDec, fb.tokDec);
        if (!okT) return (false, 0);
        return (true, TickMath.getSqrtRatioAtTick(tick));
    }

    function _feeGate(address token, uint256 amount) internal returns (uint256 fee) {
        if (amount == 0) return 0;
        (uint256 px, uint256 unit, bool okQ) = _feedQuote(token);

        if (okQ && px > unit && amount > FullMath.mulDiv(uint256(1) << 200, unit, px)) okQ = false;
        if (!okQ) {

            LastQuote memory lg = lastGoodQuote[token];
            if (lg.unit != 0 && !(lg.px > lg.unit && amount > FullMath.mulDiv(uint256(1) << 200, lg.unit, lg.px))) {
                uint256 afterWW = withdrawnUSD + FullMath.mulDiv(amount, lg.px, lg.unit);
                withdrawnUSD = afterWW;
                _bumpBooks();
                uint256 np = _newProfit(afterWW);
                if (np > 0) {
                    _accrueLegAt(token, np * perfFeeBps / 10_000, lg.px, lg.unit);
                    taxedUSD += np;
                }
            }
            emit FeeWaived(token, amount, tokenFeed[token].feed == address(0) ? 1 : 2);
            return 0;
        }
        lastGoodQuote[token] = LastQuote(px, unit);
        uint256 usd = FullMath.mulDiv(amount, px, unit);
        uint256 afterW = withdrawnUSD + usd;
        withdrawnUSD = afterW;
        _bumpBooks();
        uint256 newProfit = _newProfit(afterW);
        if (newProfit == 0) return 0;
        uint256 feeUSD = newProfit * perfFeeBps / 10_000;

        fee = FullMath.mulDivRoundingUp(feeUSD, unit, px);

        if (fee == 0) return 0;
        if (fee > amount) fee = amount;
        taxedUSD += newProfit;
        address trez = IManifoldFactory3(factory).treasury();
        if (_tryTransfer(token, trez, fee)) {
            emit FeeSkimmed(token, fee, 0);
        } else {
            feeOwed[token] += fee;
            _bumpBooks();
            emit FeeAccrued(token, fee);
        }
    }

    function _newProfit(uint256 afterW) internal view returns (uint256) {
        uint256 c = contributedUSD;
        uint256 lifetime = afterW > c ? afterW - c : 0;
        uint256 t = taxedUSD;
        return lifetime > t ? lifetime - t : 0;
    }

    function _bumpBooks() internal {
        unchecked {
            ++booksEpoch;
        }
    }

    function _chargeInKindFee(uint256 key, address pool) internal {
        _chargeInKind(key, pool, false);
    }

    function _chargeInKind(uint256 key, address pool, bool bestEffort) internal {
        (bool okV, address a, address b, uint256 amtA, uint256 amtB) = _positionAmounts(key, pool);
        if (okV) {
            (uint256 usdA, bool okA) = _usdValue(a, amtA);
            (uint256 usdB, bool okB) = _usdValue(b, amtB);
            if (okA && okB) {
                _noteQuote(a);
                _noteQuote(b);
                uint256 afterW = withdrawnUSD + usdA + usdB;
                withdrawnUSD = afterW;
                _bumpBooks();
                uint256 newProfit = _newProfit(afterW);
                uint256 feeUSD = newProfit * perfFeeBps / 10_000;
                if (feeUSD > 0) {
                    uint256 collected = _collectFeeFromDust(positionPortfolio[key], a, b, feeUSD, bestEffort);
                    if (collected < feeUSD) {

                        _accrueFeeUSD(a, b, usdA, usdB, feeUSD - collected);
                    }
                }

                if (newProfit > 0) taxedUSD += newProfit;
                return;
            }

            if (okA) _noteQuote(a);
            if (okB) _noteQuote(b);
            uint256 usdWA = okA ? usdA : _lastGoodUSD(a, amtA);
            uint256 usdWB = okB ? usdB : _lastGoodUSD(b, amtB);
            uint256 usdW = usdWA + usdWB;
            if (usdW > 0) {
                uint256 afterWW = withdrawnUSD + usdW;
                withdrawnUSD = afterWW;
                _bumpBooks();
                uint256 np = _newProfit(afterWW);
                uint256 fUSD = np * perfFeeBps / 10_000;
                if (fUSD > 0) _accrueFeeUSD(a, b, usdWA, usdWB, fUSD);
                if (np > 0) taxedUSD += np;
            }
        }
        emit FeeWaived(address(0), key, 3);
    }

    function _noteQuote(address token) internal {
        (uint256 px, uint256 unit, bool ok) = _feedQuote(token);
        if (ok) lastGoodQuote[token] = LastQuote(px, unit);
    }

    function _lastGoodUSD(address token, uint256 amount) internal view returns (uint256) {
        LastQuote memory lg = lastGoodQuote[token];
        if (lg.unit == 0) return 0;
        if (lg.px > lg.unit && amount > FullMath.mulDiv(uint256(1) << 200, lg.unit, lg.px)) return 0;
        return FullMath.mulDiv(amount, lg.px, lg.unit);
    }

    function _pokedOwed(
        address pool,
        int24 tl,
        int24 tu,
        uint128 liq,
        uint256 fgIn0Last,
        uint256 fgIn1Last,
        uint128 so0,
        uint128 so1
    ) internal view returns (uint256 o0, uint256 o1) {
        o0 = so0;
        o1 = so1;
        if (liq == 0) return (o0, o1);
        int24 cur;
        try ICLPool(pool).slot0() returns (uint160, int24 t_, uint16, uint16, uint16, bool) {
            cur = t_;
        } catch {
            return (o0, o1);
        }
        uint256 fg0;
        uint256 fg1;
        try ICLPool(pool).feeGrowthGlobal0X128() returns (uint256 v) {
            fg0 = v;
        } catch {
            return (o0, o1);
        }
        try ICLPool(pool).feeGrowthGlobal1X128() returns (uint256 v) {
            fg1 = v;
        } catch {
            return (o0, o1);
        }
        uint256 lo0;
        uint256 lo1;
        uint256 hi0;
        uint256 hi1;
        try ICLPool(pool).ticks(tl) returns (uint128, int128, int128, uint256 a, uint256 b, uint256, int56, uint160, uint32, bool) {
            (lo0, lo1) = (a, b);
        } catch {
            return (o0, o1);
        }
        try ICLPool(pool).ticks(tu) returns (uint128, int128, int128, uint256 a, uint256 b, uint256, int56, uint160, uint32, bool) {
            (hi0, hi1) = (a, b);
        } catch {
            return (o0, o1);
        }
        unchecked {
            uint256 in0;
            uint256 in1;
            {
                uint256 below = cur >= tl ? lo0 : fg0 - lo0;
                uint256 above = cur < tu ? hi0 : fg0 - hi0;
                in0 = fg0 - below - above;
            }
            {
                uint256 below = cur >= tl ? lo1 : fg1 - lo1;
                uint256 above = cur < tu ? hi1 : fg1 - hi1;
                in1 = fg1 - below - above;
            }
            o0 = uint256(so0) + FullMath.mulDiv(in0 - fgIn0Last, liq, uint256(1) << 128);
            o1 = uint256(so1) + FullMath.mulDiv(in1 - fgIn1Last, liq, uint256(1) << 128);
        }
    }

    function _positionAmounts(uint256 key, address pool)
        internal
        view
        returns (bool ok, address a, address b, uint256 amtA, uint256 amtB)
    {
        if (alienRefOf[key].length == 0) {
            try INonfungiblePositionManager(positionNfpm[key]).positions(key) returns (
                uint96,
                address,
                address token0,
                address token1,
                int24,
                int24 tl,
                int24 tu,
                uint128 liq,
                uint256 fgi0,
                uint256 fgi1,
                uint128 o0,
                uint128 o1
            ) {

                (bool okP, uint160 sqrtP) = _pairSqrtP(token0, token1);
                if (okP) {
                    (uint256 p0, uint256 p1) = VerifierLibRH.principalAt(sqrtP, tl, tu, liq);

                    (uint256 lo0, uint256 lo1) = _pokedOwed(pool, tl, tu, liq, fgi0, fgi1, o0, o1);
                    return (true, token0, token1, p0 + lo0, p1 + lo1);
                }
            } catch {}
            return (false, address(0), address(0), 0, 0);
        }
        uint16 fam = positionFamily[key];
        if (fam == 0) return (false, address(0), address(0), 0, 0);
        address lens = lensForFamily[fam];
        if (lens == address(0) || !IManifoldFactory3(factory).moduleAllowed(lens.codehash)) {
            return (false, address(0), address(0), 0, 0);
        }

        (bool s, bytes memory ret) =
            lens.staticcall(abi.encodeWithSelector(IVenueLensRH.decode.selector, positionNfpm[key], alienRefOf[key]));
        if (!s || ret.length < 9 * 32) return (false, address(0), address(0), 0, 0);
        (, address at0, address at1,, int24 atl, int24 atu, uint128 aliq, uint128 ao0, uint128 ao1) =
            abi.decode(ret, (bytes32, address, address, int24, int24, int24, uint128, uint128, uint128));
        (bool okP, uint160 sqrtPd) = _pairSqrtP(at0, at1);

        if (!okP) return (false, address(0), address(0), 0, 0);
        (uint256 q0, uint256 q1) = VerifierLibRH.principalAt(sqrtPd, atl, atu, aliq);
        return (true, at0, at1, q0 + ao0, q1 + ao1);
    }

    function _collectFeeFromDust(uint256 pid, address a, address b, uint256 feeUSD, bool bestEffort)
        internal
        returns (uint256 collectedUSD)
    {
        (uint256 usdA, uint256 usdB, uint256 pxA, uint256 unitA, uint256 pxB, uint256 unitB) = _dustValue(pid, a, b);
        if (usdA + usdB < feeUSD) {
            if (!bestEffort) revert FeeDue(feeUSD - (usdA + usdB));
            feeUSD = usdA + usdB;
            if (feeUSD == 0) return 0;
        }
        uint256 feeA = usdB == 0 ? feeUSD : FullMath.mulDiv(feeUSD, usdA, usdA + usdB);
        _payFeeLeg(pid, a, feeA, pxA, unitA);
        if (feeUSD > feeA) _payFeeLeg(pid, b, feeUSD - feeA, pxB, unitB);
        withdrawnUSD += feeUSD;
        taxedUSD += feeUSD;
        _bumpBooks();
        return feeUSD;
    }

    function _dustValue(uint256 pid, address a, address b)
        internal
        view
        returns (uint256 usdA, uint256 usdB, uint256 pxA, uint256 unitA, uint256 pxB, uint256 unitB)
    {
        bool okA;
        bool okB;
        (pxA, unitA, okA) = _feedQuote(a);
        (pxB, unitB, okB) = _feedQuote(b);
        usdA = okA ? _boundedUSD(dust[pid][a], pxA, unitA) : 0;
        usdB = (okB && b != a) ? _boundedUSD(dust[pid][b], pxB, unitB) : 0;
    }

    function _accrueFeeUSD(address a, address b, uint256 wA, uint256 wB, uint256 shortUSD) internal {
        if (shortUSD == 0) return;
        uint256 legA = wB == 0 ? shortUSD : (wA == 0 ? 0 : FullMath.mulDiv(shortUSD, wA, wA + wB));
        _accrueLeg(a, legA);
        if (shortUSD > legA) _accrueLeg(b, shortUSD - legA);
    }

    function _accrueLeg(address token, uint256 legUSD) internal {
        if (legUSD == 0) return;
        (uint256 px, uint256 unit, bool ok) = _feedQuote(token);
        if (!ok) {
            LastQuote memory lg = lastGoodQuote[token];
            if (lg.unit == 0) return;
            (px, unit) = (lg.px, lg.unit);
        }
        _accrueLegAt(token, legUSD, px, unit);
    }

    function _accrueLegAt(address token, uint256 legUSD, uint256 px, uint256 unit) internal {
        if (legUSD == 0) return;
        uint256 amt = FullMath.mulDivRoundingUp(legUSD, unit, px);
        if (amt == 0) return;
        feeOwed[token] += amt;
        _bumpBooks();
        emit FeeAccrued(token, amt);
    }

    function _boundedUSD(uint256 amount, uint256 px, uint256 unit) internal pure returns (uint256) {
        if (px > unit && amount > FullMath.mulDiv(uint256(1) << 200, unit, px)) return 0;
        return FullMath.mulDiv(amount, px, unit);
    }

    function _payFeeLeg(uint256 pid, address token, uint256 legUSD, uint256 px, uint256 unit) internal {
        if (legUSD == 0) return;
        uint256 amt = FullMath.mulDivRoundingUp(legUSD, unit, px);
        uint256 d = dust[pid][token];
        if (amt > d) amt = d;
        if (amt == 0) return;
        dust[pid][token] -= amt;
        totalDust[token] -= amt;
        address trez = IManifoldFactory3(factory).treasury();
        if (_tryTransfer(token, trez, amt)) {
            emit FeeSkimmed(token, amt, 0);
        } else {
            feeOwed[token] += amt;
            _bumpBooks();
            emit FeeAccrued(token, amt);
        }
    }

    function claimRewards(uint256 tokenId) external nonReentrant onlyOperator opThrottled {
        if (positionPools[tokenId] == address(0)) revert InvalidTokenId();
        NfpmEntry memory en = nfpmEntry[positionNfpm[tokenId]];

        address gauge = _claimGauge(tokenId, positionPools[tokenId], en.gaugeKind);
        if (gauge == address(0)) revert GaugeNotFound();
        address rt = en.rewardToken;
        if (rt == address(0)) rt = defaultRewardToken;

        uint256 before = IERC20(rt).balanceOf(address(this));
        ICLGauge(gauge).getReward(tokenId);
        uint256 got = IERC20(rt).balanceOf(address(this)) - before;
        if (got > 0) {
            rewardBalance[rt] += got;
            totalRewardClaimed[rt] += got;
            emit RewardsClaimed(tokenId, rt, got);
        }
    }

    function syncGauge(uint256 tokenId) external nonReentrant onlyOperator opThrottled {
        address pool = positionPools[tokenId];
        if (pool == address(0) || alienRefOf[tokenId].length != 0) revert InvalidTokenId();
        address gauge = positionGauges[tokenId];
        if (gauge == address(0)) {
            _maybeStake(pool, tokenId);
            emit GaugeSynced(tokenId, positionGauges[tokenId], positionGauges[tokenId] != address(0));
        } else {
            NfpmEntry memory en = nfpmEntry[positionNfpm[tokenId]];
            if (en.voter != address(0) && !IVoter(en.voter).isAlive(gauge)) {
                _unstakeAndCaptureRewards(tokenId);
                positionGauges[tokenId] = address(0);
                emit GaugeSynced(tokenId, gauge, false);
            } else if (en.gaugeKind == 1) {

                try INonfungiblePositionManager(positionNfpm[tokenId]).ownerOf(tokenId) returns (address holder) {
                    if (holder != gauge) {
                        positionGauges[tokenId] = address(0);
                        emit GaugeSynced(tokenId, gauge, false);
                    }
                } catch {}
            }
        }
    }

    function withdrawRewards(address token, uint256 amount, address to) external nonReentrant onlyOwner {
        if (to == address(0)) revert ZeroAddress();
        if (amount == 0) revert ZeroAmount();
        if (rewardBalance[token] < amount) revert NoRewards();
        rewardBalance[token] -= amount;
        uint256 fee = _feeGate(token, amount);
        _safeTransfer(token, to, amount - fee);
        emit RewardsWithdrawn(token, to, amount - fee);
    }

    struct Env3 {
        uint256 tokenId;
        address toPool;
        bytes32 destKey;
        uint256 pid;
        address nfpm;
        address s0;
        address s1;
        address d0;
        address d1;
        uint256 counted0;
        uint256 counted1;
        uint256 rewardsClaimed;
        uint256 newTokenId;
        int24 tickLower;
        int24 tickUpper;
    }

    function rebalance(RemeshIntent3 calldata p)
        external
        whenNotPaused
        nonReentrant
        onlyOperator
        opThrottled
        returns (uint256 newTokenId)
    {
        if (p.kind != KIND_REMESH) revert WrongKind();
        uint256 key = _positionKey(p.family, p.positionRef);
        (address toPool, bytes32 destKey) = _destOf(p.family, p.destRef);

        if (p.family == FAMILY_UNIV3) {
            address pool = positionPools[key];
            if (pool == address(0) || pool != toPool) revert InvalidPool();
        } else {
            if (positionPoolKey[key] == bytes32(0) || positionPoolKey[key] != destKey) revert InvalidPool();
        }
        (Env3 memory e, uint256[2] memory burned, uint256[2] memory minted) =
            _remeshTwoPhase(p, key, toPool, destKey, maxSwapLossBps);
        newTokenId = e.newTokenId;
        emit Rebalanced(
            toPool, key, newTokenId, e.rewardsClaimed, burned[0], burned[1], minted[0], minted[1], e.tickLower, e.tickUpper
        );
    }

    function rotate(RemeshIntent3 calldata p)
        external
        whenNotPaused
        nonReentrant
        onlyOperator
        opThrottled
        returns (uint256 newTokenId)
    {
        if (p.kind != KIND_REMESH) revert WrongKind();
        uint256 key = _positionKey(p.family, p.positionRef);
        (address toPool, bytes32 destKey) = _destOf(p.family, p.destRef);
        address fromPool = positionPools[key];
        if (fromPool == address(0)) revert InvalidPool();

        if (p.family == FAMILY_UNIV3) {
            if (!poolAllowlist[toPool]) revert PoolNotAllowed();
        } else {
            if (!alienPool[destKey].allowed) revert PoolNotAllowed();
        }
        (Env3 memory e, uint256[2] memory burned, uint256[2] memory minted) =
            _remeshTwoPhase(p, key, toPool, destKey, maxRotateSwapBps);
        newTokenId = e.newTokenId;
        emit Rotated(
            fromPool, toPool, key, newTokenId, e.rewardsClaimed, burned[0], burned[1], minted[0], minted[1], e.tickLower, e.tickUpper
        );
    }

    function liquidate(RemeshIntent3 calldata p)
        external
        whenNotPaused
        nonReentrant
        onlyOperator
        opThrottled
        returns (uint256 out0, uint256 out1)
    {
        if (p.kind != KIND_REMESH) revert WrongKind();
        _checkFamilyActive(p.family);
        if (block.timestamp > p.deadline) revert SlippageExceeded();
        address eng = _checkEngine(p.family);

        uint256 key = _positionKey(p.family, p.positionRef);
        if (positionPools[key] == address(0)) revert InvalidTokenId();
        uint256 pid = positionPortfolio[key];
        address venue = positionNfpm[key];

        uint256 preUSD;
        {
            (bool okV, address pa, address pb, uint256 vA, uint256 vB) = _positionAmounts(key, positionPools[key]);
            if (okV) {
                (uint256 uA, bool ka) = _usdValue(pa, vA);
                (uint256 uB, bool kb) = _usdValue(pb, vB);
                if (ka && kb) preUSD = uA + uB;
            }
        }

        uint256 claimed = _unstakeAndCaptureRewards(key);
        (, address s0, address s1,,,,,,) = _lensRead(p.family, venue, p.positionRef);

        uint256 b0 = IERC20(s0).balanceOf(address(this));
        uint256 b1 = IERC20(s1).balanceOf(address(this));

        _approveSource(p, venue, key, eng, true);
        (EnvelopeReceipt memory rA,) = IManifoldEngine3(eng).executeUnwind(p);
        if (p.family != FAMILY_UNIV3 || rA.sourceKept) _approveSource(p, venue, key, eng, false);

        out0 = IERC20(s0).balanceOf(address(this)) - b0;
        out1 = IERC20(s1).balanceOf(address(this)) - b1;
        if (out0 == 0 && out1 == 0 && !rA.sourceKept) revert ZeroAmount();

        if (preUSD > 0 && maxSwapLossBps > 0) {
            uint256 consumedUSD = preUSD;
            if (rA.sourceKept) {
                (bool okR, address ra, address rb, uint256 remA, uint256 remB) = _positionAmounts(key, positionPools[key]);
                if (okR) {
                    (uint256 uA2, bool k1) = _usdValue(ra, remA);
                    (uint256 uB2, bool k2) = _usdValue(rb, remB);
                    if (k1 && k2) {
                        uint256 remUSD = uA2 + uB2;
                        consumedUSD = remUSD >= preUSD ? 0 : preUSD - remUSD;
                    }
                }
            }
            if (consumedUSD > 0) {
                (uint256 oA, bool kc) = _usdValue(s0, out0);
                (uint256 oB, bool kd) = _usdValue(s1, out1);
                if (kc && kd && oA + oB < FullMath.mulDiv(consumedUSD, 10_000 - maxSwapLossBps, 10_000)) {
                    revert SlippageExceeded();
                }
            }
        }

        if (!rA.sourceKept) _removePosition(key);
        _creditDust(pid, s0);
        _creditDust(pid, s1);
        totalRebalances++;
        _bumpBooks();
        emit PositionLiquidated(key, out0, out1);
        _pinVerify(p, rA);
        claimed;
    }

    function _pinVerify(RemeshIntent3 calldata p, EnvelopeReceipt memory r) internal {
        emit EnvelopeVerified(keccak256(abi.encode(p)), keccak256(abi.encode(r.outs)));
    }

    function _remeshTwoPhase(RemeshIntent3 calldata p, uint256 key, address toPool, bytes32 destKey, uint16 capBps)
        internal
        returns (Env3 memory e, uint256[2] memory burned, uint256[2] memory minted)
    {

        _checkFamilyActive(p.family);
        if (block.timestamp > p.deadline) revert SlippageExceeded();
        address eng = _checkEngine(p.family);

        e.tokenId = key;
        e.toPool = toPool;
        e.destKey = destKey;
        e.pid = positionPortfolio[key];
        e.nfpm = positionNfpm[key];

        e.rewardsClaimed = _unstakeAndCaptureRewards(key);
        (, e.s0, e.s1,,,,,,) = _lensRead(p.family, e.nfpm, p.positionRef);
        (e.d0, e.d1) = _destPair(p.family, toPool, destKey);
        _remeshDust(e.pid, e.s0, e.s1, e.d0, e.d1, false);

        _approveSource(p, e.nfpm, key, eng, true);
        bool srcKept;
        {
            EnvelopeReceipt memory rA;
            (rA, burned) = IManifoldEngine3(eng).executeUnwind(p);

            if (p.family != FAMILY_UNIV3 || rA.sourceKept) _approveSource(p, e.nfpm, key, eng, false);
            srcKept = rA.sourceKept;
        }

        e.counted0 = _untrackedBalance(e.d0);
        e.counted1 = _untrackedBalance(e.d1);

        EnvelopeSnapshot memory pre;
        pre.bal0 = e.counted0;
        pre.bal1 = e.counted1;
        pre.positions = new PositionFacts[](0);
        _envFacts(p.family, toPool, destKey, pre);

        _safeApprove(e.d0, eng, e.counted0);
        _safeApprove(e.d1, eng, e.counted1);
        EnvelopeReceipt memory rB;
        (rB, minted) = IManifoldEngine3(eng).executeRebuild(p, e.counted0, e.counted1);
        _safeApprove(e.d0, eng, 0);
        _safeApprove(e.d1, eng, 0);

        if (!srcKept) _removePosition(key);
        EnvelopeSnapshot memory post;
        post.bal0 = _untrackedBalance(e.d0);
        post.bal1 = _untrackedBalance(e.d1);
        AnchorFacts memory af = _envFacts(p.family, toPool, destKey, post);
        post.positions = _trackOuts(p.family, e.pid, toPool, destKey, rB.outs);
        if (rB.outs.length > 0) {
            e.newTokenId = _outKey(p.family, rB.outs[0]);
            e.tickLower = post.positions[0].tickLower;
            e.tickUpper = post.positions[0].tickUpper;
        }
        _verify(pre, post, p, capBps, af, keccak256(abi.encode(rB.outs)));

        _remeshDust(e.pid, e.d0, e.d1, e.s0, e.s1, true);
        totalRebalances++;
        poolRebalanceCount[toPool]++;
        _bumpBooks();
    }

    function _approveSource(RemeshIntent3 calldata p, address venue, uint256 key, address eng, bool grant) internal {
        if (p.family == FAMILY_UNIV3) {
            if (grant) INonfungiblePositionManager(venue).approve(eng, key);
            else {
                try INonfungiblePositionManager(venue).approve(address(0), key) {} catch {}
            }
        } else {
            (, uint256 srcId, uint8 std) = _alienRef(p.positionRef);
            if (std == 4) {
                IERC6909MinRH(venue).approve(eng, srcId, grant ? IERC6909MinRH(venue).balanceOf(address(this), srcId) : 0);
            } else if (grant) {
                INonfungiblePositionManager(venue).approve(eng, srcId);
            } else {
                try INonfungiblePositionManager(venue).approve(address(0), srcId) {} catch {}
            }
        }
    }

    function _trackOuts(uint16 family, uint256 pid, address pool, bytes32 destKey, bytes[] memory outs)
        internal
        returns (PositionFacts[] memory facts)
    {
        facts = new PositionFacts[](outs.length);
        if (family == FAMILY_UNIV3) {
            address nfpm_ = ICLPool(pool).nft();
            if (nfpmEntry[nfpm_].clFactory == address(0)) revert NfpmNotApproved();
            for (uint256 i; i < outs.length; ++i) {
                uint256 nid = abi.decode(outs[i], (uint256));

                if (INonfungiblePositionManager(nfpm_).ownerOf(nid) != address(this)) revert PositionNotHome();
                (, address t0, address t1, int24 ts_, int24 tl, int24 tu, uint128 ml,,) = _lensRead(family, nfpm_, outs[i]);
                if (ICLFactory(nfpmEntry[nfpm_].clFactory).getPool(t0, t1, ts_) != pool) revert PoolMismatch();
                facts[i] = PositionFacts({tickLower: tl, tickUpper: tu, liquidity: ml});
                if (positionPools[nid] != address(0)) revert InvalidTokenId();
                positionNfpm[nid] = nfpm_;
                positionPools[nid] = pool;
                positionPortfolio[nid] = pid;
                _positions.push(nid);
                _wasTracked[_trackKey(nfpm_, nid)] = true;
                _portfolioPositions[pid].push(nid);
                _maybeStake(pool, nid);
            }
        } else {

            FamilyGate memory g = familyGate[family];
            for (uint256 i; i < outs.length; ++i) {
                (address venue, uint256 id, uint8 std, uint256 amount) = _alienOut(outs[i]);
                if (venue != g.venue || std != g.assetStandard) revert PoolMismatch();
                if (std == 4) {
                    if (amount == 0 || IERC6909MinRH(venue).balanceOf(address(this), id) < amount) revert PositionNotHome();
                } else if (IERC721Min(venue).ownerOf(id) != address(this)) {
                    revert PositionNotHome();
                }
                bytes memory ref = abi.encode(venue, id, std);
                (bytes32 poolId,,,, int24 tl, int24 tu, uint128 ml,,) = _lensRead(family, venue, ref);
                if (poolId != destKey) revert PoolMismatch();
                facts[i] = PositionFacts({tickLower: tl, tickUpper: tu, liquidity: ml});
                uint256 key = uint256(keccak256(ref));
                if (positionPools[key] != address(0)) revert InvalidTokenId();
                positionNfpm[key] = venue;
                positionPools[key] = venue;
                positionPoolKey[key] = destKey;
                alienRefOf[key] = ref;
                positionFamily[key] = family;
                positionPortfolio[key] = pid;
                _positions.push(key);
                _wasTracked[key] = true;
                _portfolioPositions[pid].push(key);
            }
        }
    }

    function executeIntent(RemeshIntent3 calldata p)
        external
        whenNotPaused
        nonReentrant
        onlyOperator
        opThrottled
        returns (bytes memory result)
    {
        _checkFamilyActive(p.family);
        address eng = _checkEngine(p.family);

        if (p.kind == KIND_MINT) return _intentMint(p, eng);
        if (p.kind == KIND_ABSORB) {
            return p.family == FAMILY_UNIV3 ? _intentAbsorb(p, eng) : _intentAbsorbAlien(p, eng);
        }
        if (p.kind == KIND_COLLECT) return _intentCollect(p, eng);
        if (p.kind == KIND_SWAP) return _intentSwap(p, eng);
        if (p.kind == KIND_SELL_REWARDS) return _intentSellRewards(p, eng);
        revert WrongKind();
    }

    function _intentMint(RemeshIntent3 calldata p, address eng) internal returns (bytes memory result) {
        (address pool, bytes32 destKey) = _destOf(p.family, p.destRef);
        if (p.pid >= portfolioCount) revert InvalidPortfolio();
        if (p.family != FAMILY_UNIV3) {
            if (!alienPool[destKey].allowed) revert PoolNotAllowed();
        } else {
            if (!poolAllowlist[pool]) revert PoolNotAllowed();
            address nfpm_ = ICLPool(pool).nft();
            NfpmEntry memory en = nfpmEntry[nfpm_];
            if (en.clFactory == address(0)) revert NfpmNotApproved();
            if (ICLFactory(en.clFactory).getPool(ICLPool(pool).token0(), ICLPool(pool).token1(), ICLPool(pool).tickSpacing()) != pool)
            {
                revert PoolMismatch();
            }
        }
        (address t0, address t1) = _destPair(p.family, pool, destKey);

        _releaseDust(p.pid, t0);
        _releaseDust(p.pid, t1);

        EnvelopeSnapshot memory pre;
        pre.bal0 = _untrackedBalance(t0);
        pre.bal1 = _untrackedBalance(t1);
        pre.positions = new PositionFacts[](0);
        _envFacts(p.family, pool, destKey, pre);

        _safeApprove(t0, eng, pre.bal0);
        _safeApprove(t1, eng, pre.bal1);
        (EnvelopeReceipt memory r, uint256[4] memory flows) = IManifoldEngine3(eng).execute(p);
        _safeApprove(t0, eng, 0);
        _safeApprove(t1, eng, 0);

        EnvelopeSnapshot memory post;
        post.bal0 = _untrackedBalance(t0);
        post.bal1 = _untrackedBalance(t1);
        AnchorFacts memory af = _envFacts(p.family, pool, destKey, post);
        post.positions = _trackOuts(p.family, p.pid, pool, destKey, r.outs);
        _verify(pre, post, p, maxSwapLossBps, af, keccak256(abi.encode(r.outs)));

        _creditDust(p.pid, t0);
        _creditDust(p.pid, t1);

        uint256 tokenId;
        int24 tl;
        int24 tu;
        if (r.outs.length > 0) {
            tokenId = _outKey(p.family, r.outs[0]);
            tl = post.positions[0].tickLower;
            tu = post.positions[0].tickUpper;
        }
        emit Minted(pool, tokenId, flows[2], flows[3], tl, tu, p.pid);
        result = abi.encode(tokenId);
    }

    function _intentAbsorb(RemeshIntent3 calldata p, address eng) internal returns (bytes memory result) {
        if (p.deadline != 0 && block.timestamp > p.deadline) revert SlippageExceeded();
        uint256 tokenId = abi.decode(p.positionRef, (uint256));
        address pool = positionPools[tokenId];
        if (pool == address(0)) revert InvalidTokenId();
        address t0 = ICLPool(pool).token0();
        address t1 = ICLPool(pool).token1();
        uint256 pid = positionPortfolio[tokenId];

        if (_available(pid, t0) == 0 && _available(pid, t1) == 0) revert ZeroAmount();

        _unstakeAndCaptureRewards(tokenId);

        _releaseDust(pid, t0);
        _releaseDust(pid, t1);

        uint256 avail0 = _untrackedBalance(t0);
        uint256 avail1 = _untrackedBalance(t1);

        (,,,,,,, uint128 liqBefore,,,,) = INonfungiblePositionManager(positionNfpm[tokenId]).positions(tokenId);

        uint128 addedLiquidity;
        uint256 used0;
        uint256 used1;
        if (avail0 > 0 || avail1 > 0) {
            _safeApprove(t0, eng, avail0);
            _safeApprove(t1, eng, avail1);
            (, uint256[4] memory flows) = IManifoldEngine3(eng).execute(p);
            used0 = flows[2];
            used1 = flows[3];
            _safeApprove(t0, eng, 0);
            _safeApprove(t1, eng, 0);

            (,,,,,,, uint128 liqAfter,,,,) = INonfungiblePositionManager(positionNfpm[tokenId]).positions(tokenId);
            if (liqAfter <= liqBefore) revert ZeroAmount();
            addedLiquidity = liqAfter - liqBefore;
            _bumpBooks();
        }

        _maybeStake(pool, tokenId);

        _creditDust(pid, t0);
        _creditDust(pid, t1);

        emit DustAbsorbed(tokenId, pid, addedLiquidity, used0, used1);
        result = abi.encode(addedLiquidity, used0, used1);
    }

    function _intentAbsorbAlien(RemeshIntent3 calldata p, address eng) internal returns (bytes memory result) {
        if (p.deadline != 0 && block.timestamp > p.deadline) revert SlippageExceeded();
        uint256 key = _positionKey(p.family, p.positionRef);
        address venue = positionPools[key];
        if (venue == address(0) || alienRefOf[key].length == 0) revert InvalidTokenId();
        bytes32 poolKey = positionPoolKey[key];
        AlienPool memory ap = alienPool[poolKey];
        if (ap.token0 == address(0)) revert AnchorUnavailable();
        uint256 pid = positionPortfolio[key];

        if (_available(pid, ap.token0) == 0 && _available(pid, ap.token1) == 0) revert ZeroAmount();

        _releaseDust(pid, ap.token0);
        _releaseDust(pid, ap.token1);

        uint256 avail0 = _untrackedBalance(ap.token0);
        uint256 avail1 = _untrackedBalance(ap.token1);

        (,,,,,, uint128 liqBefore,,) = _lensRead(p.family, positionNfpm[key], alienRefOf[key]);

        uint128 addedLiquidity;
        if (avail0 > 0 || avail1 > 0) {
            _approveSource(p, positionNfpm[key], key, eng, true);
            _safeApprove(ap.token0, eng, avail0);
            _safeApprove(ap.token1, eng, avail1);
            (EnvelopeReceipt memory r,) = IManifoldEngine3(eng).execute(p);
            _safeApprove(ap.token0, eng, 0);
            _safeApprove(ap.token1, eng, 0);
            _approveSource(p, positionNfpm[key], key, eng, false);

            (,,,,,, uint128 liqAfter,,) = _lensRead(p.family, positionNfpm[key], alienRefOf[key]);
            if (liqAfter <= liqBefore) revert ZeroAmount();
            addedLiquidity = liqAfter - liqBefore;
            _bumpBooks();
            _pinVerify(p, r);
        }

        _creditDust(pid, ap.token0);
        _creditDust(pid, ap.token1);

        emit DustAbsorbed(key, pid, addedLiquidity, 0, 0);
        result = abi.encode(addedLiquidity);
    }

    function _intentCollect(RemeshIntent3 calldata p, address eng) internal returns (bytes memory result) {
        uint256 key = _positionKey(p.family, p.positionRef);
        if (positionPools[key] == address(0)) revert InvalidTokenId();
        uint256 pid = positionPortfolio[key];
        address venue = positionNfpm[key];

        address t0;
        address t1;
        uint128 liqBefore;
        if (p.family == FAMILY_UNIV3) {
            (, t0, t1,,,, liqBefore,,) = _lensRead(p.family, venue, p.positionRef);
        } else {
            bytes32 poolKey = positionPoolKey[key];
            AlienPool memory ap = alienPool[poolKey];
            if (ap.token0 == address(0)) revert AnchorUnavailable();
            (t0, t1) = (ap.token0, ap.token1);
            (,,,,,, liqBefore,,) = _lensRead(p.family, venue, p.positionRef);
        }

        uint256 b0 = IERC20(t0).balanceOf(address(this));
        uint256 b1 = IERC20(t1).balanceOf(address(this));

        _approveSource(p, venue, key, eng, true);
        (EnvelopeReceipt memory r,) = IManifoldEngine3(eng).execute(p);
        _approveSource(p, venue, key, eng, false);

        (,,,,,, uint128 liqAfter,,) = _lensRead(p.family, venue, p.positionRef);
        if (liqAfter != liqBefore) revert EnvelopeRejected(5);

        uint256 got0 = IERC20(t0).balanceOf(address(this)) - b0;
        uint256 got1 = IERC20(t1).balanceOf(address(this)) - b1;
        if (got0 == 0 && got1 == 0) revert ZeroAmount();

        _bumpBooks();
        _creditDust(pid, t0);
        _creditDust(pid, t1);
        _pinVerify(p, r);

        emit FeesCollected(key, got0, got1);
        result = abi.encode(got0, got1);
    }

    function _intentSwap(RemeshIntent3 calldata p, address eng) internal returns (bytes memory result) {
        (address tokenIn, address tokenOut, uint256 amountIn, uint256 minAmountOut) =
            abi.decode(p.coreArgs, (address, address, uint256, uint256));
        if (p.pid >= portfolioCount) revert InvalidPortfolio();
        _releaseDust(p.pid, tokenIn);
        if (amountIn > _untrackedBalance(tokenIn)) revert NoSurplus();

        uint256 outBefore = IERC20(tokenOut).balanceOf(address(this));
        _safeApprove(tokenIn, eng, amountIn);
        IManifoldEngine3(eng).execute(p);
        _safeApprove(tokenIn, eng, 0);
        uint256 received = IERC20(tokenOut).balanceOf(address(this)) - outBefore;
        if (received < minAmountOut) revert SlippageExceeded();
        _checkSwapFloor(tokenIn, amountIn, tokenOut, received, minAmountOut);

        _creditDust(p.pid, tokenOut);
        _creditDust(p.pid, tokenIn);
        result = abi.encode(received);
    }

    function _checkSwapFloor(address tokenIn, uint256 amountIn, address tokenOut, uint256 received, uint256 minOut)
        internal
        view
    {
        if (maxSwapLossBps == 0) revert FloorDisabled();
        (uint256 inUSD, bool okIn) = _usdValue(tokenIn, amountIn);
        (uint256 outUSD, bool okOut) = _usdValue(tokenOut, received);
        if (!okIn || !okOut) revert FeedRequired();
        if (outUSD < FullMath.mulDiv(inUSD, 10_000 - maxSwapLossBps, 10_000)) {
            revert SlippageExceeded();
        }
        minOut;
    }

    function _intentSellRewards(RemeshIntent3 calldata p, address eng) internal returns (bytes memory result) {
        (address rt, uint256 amount, address tokenOut, uint256 amountOutMin) =
            abi.decode(p.coreArgs, (address, uint256, address, uint256));
        if (p.pid >= portfolioCount) revert InvalidPortfolio();
        if (p.deadline != 0 && block.timestamp > p.deadline) revert SlippageExceeded();
        if (amount == 0) revert ZeroAmount();
        if (amountOutMin == 0) revert SlippageExceeded();
        if (rewardBalance[rt] < amount) revert NoRewards();
        if (tokenOut == rt) revert InvalidPool();

        rewardBalance[rt] -= amount;

        uint256 rtBefore = IERC20(rt).balanceOf(address(this));
        uint256 outBefore = IERC20(tokenOut).balanceOf(address(this));
        _safeApprove(rt, eng, amount);
        IManifoldEngine3(eng).execute(p);
        _safeApprove(rt, eng, 0);
        uint256 received = IERC20(tokenOut).balanceOf(address(this)) - outBefore;
        if (received < amountOutMin) revert SlippageExceeded();

        uint256 rtAfter = IERC20(rt).balanceOf(address(this));
        uint256 spent = rtAfter >= rtBefore ? 0 : rtBefore - rtAfter;
        if (spent > amount) spent = amount;
        if (spent < amount) rewardBalance[rt] += amount - spent;

        _checkSwapFloor(rt, spent, tokenOut, received, amountOutMin);

        dust[p.pid][tokenOut] += received;
        totalDust[tokenOut] += received;
        emit RewardsSold(rt, spent, tokenOut, received);
        result = abi.encode(received);
    }

    function _checkEngine(uint16 family) internal view returns (address eng) {
        eng = engineForFamily[family];
        if (eng == address(0)) revert EngineNotGranted();
        if (!IManifoldFactory3(factory).moduleAllowed(eng.codehash)) revert ModuleHashRevoked();
    }

    function _checkFamilyActive(uint16 family) internal view {
        if (family == FAMILY_UNIV3) return;
        FamilyGate memory g = familyGate[family];
        if (lensForFamily[family] == address(0) || g.placementMode == 0 || g.venue == address(0)) {
            revert FamilyNotActivated();
        }
    }

    function _positionKey(uint16 family, bytes calldata ref) internal pure returns (uint256) {
        if (family == FAMILY_UNIV3) return abi.decode(ref, (uint256));
        return uint256(keccak256(ref));
    }

    function _outKey(uint16 family, bytes memory out) internal pure returns (uint256) {
        if (family == FAMILY_UNIV3) return abi.decode(out, (uint256));
        (address venue, uint256 id, uint8 std,) = _alienOut(out);
        return uint256(keccak256(abi.encode(venue, id, std)));
    }

    function _alienRef(bytes memory ref) internal pure returns (address venue, uint256 id, uint8 std) {
        (venue, id, std) = abi.decode(ref, (address, uint256, uint8));
    }

    function _alienOut(bytes memory out) internal pure returns (address venue, uint256 id, uint8 std, uint256 amount) {
        (venue, id, std, amount) = abi.decode(out, (address, uint256, uint8, uint256));
    }

    function _destOf(uint16 family, bytes calldata destRef) internal view returns (address pool, bytes32 destKey) {
        if (family == FAMILY_UNIV3) {
            pool = abi.decode(destRef, (address));
            if (pool == address(0)) revert InvalidPool();
        } else {
            destKey = abi.decode(destRef, (bytes32));
            if (destKey == bytes32(0)) revert InvalidPool();
            pool = familyGate[family].venue;
        }
    }

    function _destPair(uint16 family, address toPool, bytes32 destKey) internal view returns (address d0, address d1) {
        if (family == FAMILY_UNIV3) return (ICLPool(toPool).token0(), ICLPool(toPool).token1());
        AlienPool memory ap = alienPool[destKey];
        if (ap.token0 == address(0)) revert AnchorUnavailable();
        return (ap.token0, ap.token1);
    }

    function _verify(
        EnvelopeSnapshot memory pre,
        EnvelopeSnapshot memory post,
        RemeshIntent3 calldata p,
        uint16 capBps,
        AnchorFacts memory af,
        bytes32 outsHash
    ) internal {
        VerifyIntent memory vi;
        vi.kind = p.kind;
        vi.family = p.family;
        vi.capBps = capBps;
        vi.twapWindow = twapWindow;
        vi.maxTwapDeviationBps = maxTwapDeviationTicks;
        vi.hasSwap = p.hasSwap;
        vi.constraints = new Constraint[](0);
        (bool ok, uint256 code) = VerifierLibRH.check(pre, post, vi, af);
        if (!ok) revert EnvelopeRejected(code);
        emit EnvelopeVerified(keccak256(abi.encode(p)), outsHash);
    }

    function _envFacts(uint16 family, address pool, bytes32 destKey, EnvelopeSnapshot memory s)
        internal
        view
        returns (AnchorFacts memory af)
    {
        bool builtin = family == FAMILY_UNIV3;
        uint8 mode;
        if (builtin) {
            mode = poolAnchor[pool].mode == 2 ? 2 : 1;
        } else {
            mode = familyGate[family].placementMode;
        }

        if (mode == 1) {
            af.mode = 1;
            (uint160 sqrtPriceX96, int24 spotTick,,,,) = ICLPool(pool).slot0();
            s.sqrtPriceX96 = sqrtPriceX96;
            s.spotTick = spotTick;
            uint16 w = twapWindow;
            if (w > 0 && maxTwapDeviationTicks > 0) {
                uint32[] memory secondsAgos = new uint32[](2);
                secondsAgos[0] = w;
                secondsAgos[1] = 0;
                (int56[] memory tickCumulatives,) = ICLPool(pool).observe(secondsAgos);
                s.tickCumLo = tickCumulatives[0];
                s.tickCumHi = tickCumulatives[1];
            }
        } else {

            address feed0;
            address feed1;
            uint32 staleAfter;
            uint16 bandTicks;
            uint8 tokDec0;
            uint8 tokDec1;
            if (builtin) {
                AnchorConfig memory ac = poolAnchor[pool];
                (feed0, feed1, staleAfter, bandTicks, tokDec0, tokDec1) =
                    (ac.feed0, ac.feed1, ac.staleAfter, ac.bandTicks, ac.tokDec0, ac.tokDec1);
            } else {
                AlienPool memory ap = alienPool[destKey];
                (feed0, feed1, staleAfter, bandTicks, tokDec0, tokDec1) =
                    (ap.feed0, ap.feed1, ap.staleAfter, ap.bandTicks, ap.tokDec0, ap.tokDec1);
            }
            if (feed0 == address(0)) revert AnchorUnavailable();
            (, int256 a0,, uint256 u0,) = IChainlinkFeedMin(feed0).latestRoundData();
            (, int256 a1,, uint256 u1,) = IChainlinkFeedMin(feed1).latestRoundData();
            if (u0 + staleAfter < block.timestamp || u1 + staleAfter < block.timestamp) {
                revert AnchorUnavailable();
            }
            (bool okA, int24 anchorTick) = VerifierLibRH.anchorTickFromFeeds(
                a0, a1, IChainlinkFeedMin(feed0).decimals(), IChainlinkFeedMin(feed1).decimals(), tokDec0, tokDec1
            );
            if (!okA) revert AnchorUnavailable();
            af.mode = 2;
            af.anchorTick = anchorTick;
            af.bandTicks = bandTicks;
            s.spotTick = anchorTick;
            s.sqrtPriceX96 = TickMath.getSqrtRatioAtTick(anchorTick);
        }
    }

    function _lensRead(uint16 family, address venue, bytes memory positionRef)
        internal
        view
        returns (
            bytes32 poolId,
            address token0,
            address token1,
            int24 tickSpacing,
            int24 tickLower,
            int24 tickUpper,
            uint128 liquidity,
            uint128 owed0,
            uint128 owed1
        )
    {
        if (family == FAMILY_UNIV3) {
            uint256 tokenId = abi.decode(positionRef, (uint256));
            (,, token0, token1, tickSpacing, tickLower, tickUpper, liquidity,,, owed0, owed1) =
                INonfungiblePositionManager(venue).positions(tokenId);

        } else {
            address lens = lensForFamily[family];
            if (lens == address(0)) revert LensUnavailable();
            if (!IManifoldFactory3(factory).moduleAllowed(lens.codehash)) revert ModuleHashRevoked();
            (bool ok, bytes memory ret) = lens.staticcall(abi.encodeWithSelector(IVenueLensRH.decode.selector, venue, positionRef));
            if (!ok) revert LensUnavailable();
            (poolId, token0, token1, tickSpacing, tickLower, tickUpper, liquidity, owed0, owed1) =
                abi.decode(ret, (bytes32, address, address, int24, int24, int24, uint128, uint128, uint128));
        }
    }

    function presignCowOrder(GPv2Order.Data calldata order) external whenNotPaused nonReentrant onlyOperator opThrottled {
        _validateOrderShape(order);
        address sellToken = address(order.sellToken);

        uint256 amt = order.sellAmount + order.feeAmount;
        if (amt > _untrackedBalance(sellToken)) revert NoSurplus();
        uint256 newCap = presignedSellCap[sellToken] + amt;
        presignedSellCap[sellToken] = newCap;

        bytes memory uid = VerifierLibRH.deriveUid(order, cowDomainSeparator, address(this));
        ICowSettlement(cowSettlement).setPreSignature(uid, true);
        _safeApprove(sellToken, cowVaultRelayer, newCap);
        emit CowOrderPresigned(uid, sellToken, newCap);
    }

    function cancelCowOrder(GPv2Order.Data calldata order) external nonReentrant onlyOperator {

        bytes memory uid = VerifierLibRH.deriveUid(order, cowDomainSeparator, address(this));
        ICowSettlement(cowSettlement).setPreSignature(uid, false);

        address sellToken = address(order.sellToken);
        uint256 amt = order.sellAmount + order.feeAmount;
        uint256 cap = presignedSellCap[sellToken];
        cap = cap > amt ? cap - amt : 0;
        presignedSellCap[sellToken] = cap;
        _safeApprove(sellToken, cowVaultRelayer, cap);

        _bookCowProceeds(address(order.buyToken));
        emit CowOrderCancelled(uid, sellToken, cap);
    }

    function _bookCowProceeds(address token) internal {
        if (token.code.length == 0) return;

        if (!recognizedToken[token] && tokenFeed[token].feed == address(0)) return;
        uint256 bal = IERC20(token).balanceOf(address(this));
        uint256 res = _reserved(token);
        if (bal > res) {
            uint256 got = bal - res;
            dust[0][token] += got;
            totalDust[token] += got;
            emit CowProceedsBooked(token, got);
        }
    }

    function _validateOrderShape(GPv2Order.Data calldata order) internal view {
        if (order.receiver != address(this)) revert OrderShapeInvalid();
        if (uint256(order.validTo) > block.timestamp + 1 hours) revert OrderShapeInvalid();
        if (order.kind != GPv2Order.KIND_SELL) revert OrderShapeInvalid();
        if (order.sellTokenBalance != GPv2Order.BALANCE_ERC20 || order.buyTokenBalance != GPv2Order.BALANCE_ERC20) {
            revert OrderShapeInvalid();
        }
        if (!recognizedToken[address(order.buyToken)]) revert OrderShapeInvalid();

        if (address(order.sellToken) == address(order.buyToken)) revert OrderShapeInvalid();
    }

    function _unstakeAndCaptureRewards(uint256 tokenId) internal returns (uint256 claimed) {
        NfpmEntry memory en = nfpmEntry[positionNfpm[tokenId]];

        address gauge = _claimGauge(tokenId, positionPools[tokenId], en.gaugeKind);
        if (gauge == address(0)) return 0;
        address rt = en.rewardToken == address(0) ? defaultRewardToken : en.rewardToken;
        uint256 before = IERC20(rt).balanceOf(address(this));
        if (en.gaugeKind == 2) {
            try ICLGauge(gauge).getReward(tokenId) {} catch {}
            positionGauges[tokenId] = address(0);
        } else {

            try ICLGauge(gauge).withdraw(tokenId) {

                positionGauges[tokenId] = address(0);
            } catch {
                revert GaugeWithdrawFailed();
            }
        }
        uint256 got = IERC20(rt).balanceOf(address(this)) - before;
        if (got > 0) {
            claimed = got;
            rewardBalance[rt] += got;
            totalRewardClaimed[rt] += got;
            emit RewardsClaimed(tokenId, rt, got);
        }
    }

    function _removePosition(uint256 tokenId) internal {
        uint256 pid = positionPortfolio[tokenId];
        _rmArr(_positions, tokenId);
        _rmArr(_portfolioPositions[pid], tokenId);
        delete positionPools[tokenId];
        delete positionGauges[tokenId];
        delete positionPortfolio[tokenId];
        delete positionNfpm[tokenId];
        delete positionPoolKey[tokenId];
        delete alienRefOf[tokenId];
        delete positionFamily[tokenId];
    }

    function _rmArr(uint256[] storage arr, uint256 v) internal {
        uint256 len = arr.length;
        for (uint256 i; i < len; i++) {
            if (arr[i] == v) {
                arr[i] = arr[len - 1];
                arr.pop();
                return;
            }
        }
    }

    function _reserved(address token) internal view returns (uint256 r) {

        r = totalDust[token] + presignedSellCap[token] + rewardBalance[token] + feeOwed[token];
    }

    function _untrackedBalance(address token) internal view returns (uint256) {
        uint256 bal = IERC20(token).balanceOf(address(this));
        uint256 reserved = _reserved(token);
        return bal > reserved ? bal - reserved : 0;
    }

    function _available(uint256 pid, address token) internal view returns (uint256) {
        uint256 bal = IERC20(token).balanceOf(address(this));
        uint256 reserved = _reserved(token);
        uint256 surplus = bal > reserved ? bal - reserved : 0;
        return dust[pid][token] + surplus;
    }

    function _releaseDust(uint256 pid, address token) internal {
        uint256 d = dust[pid][token];
        if (d > 0) {
            dust[pid][token] = 0;
            totalDust[token] -= d;
        }
    }

    function _creditDust(uint256 pid, address token) internal {
        uint256 bal = IERC20(token).balanceOf(address(this));
        uint256 reserved = _reserved(token);
        if (bal > reserved) {
            uint256 leftover = bal - reserved;
            dust[pid][token] += leftover;
            totalDust[token] += leftover;
        }
    }

    function _remeshDust(uint256 pid, address p0, address p1, address q0, address q1, bool credit) internal {
        if (credit) {
            _creditDust(pid, p0);
            _creditDust(pid, p1);
        } else {
            _releaseDust(pid, p0);
            _releaseDust(pid, p1);
        }
        if (q0 != p0 && q0 != p1) {
            credit ? _creditDust(pid, q0) : _releaseDust(pid, q0);
        }
        if (q1 != p0 && q1 != p1) {
            credit ? _creditDust(pid, q1) : _releaseDust(pid, q1);
        }
    }

    function _maybeStake(address pool, uint256 tokenId) internal {
        address nfpm_ = ICLPool(pool).nft();
        NfpmEntry memory en = nfpmEntry[nfpm_];
        if (en.gaugeKind == 0 || en.voter == address(0)) return;
        if (poolStakeMode[pool] == 1) return;
        address gauge;
        try ICLPool(pool).gauge() returns (address g) {
            gauge = g;
        } catch {
            return;
        }
        if (gauge == address(0)) return;
        if (!IVoter(en.voter).isAlive(gauge)) return;
        if (en.gaugeKind == 1) {
            _ensureGaugeApproval(nfpm_, gauge);
            ICLGauge(gauge).deposit(tokenId);
        }

        positionGauges[tokenId] = gauge;
    }

    function _ensureGaugeApproval(address nfpm_, address gauge) internal {
        if (!_gaugeApproved[gauge]) {
            INonfungiblePositionManager(nfpm_).setApprovalForAll(gauge, true);
            _gaugeApproved[gauge] = true;
        }
    }

    function _claimGauge(uint256 tokenId, address pool, uint8 gaugeKind) internal view returns (address gauge) {
        gauge = positionGauges[tokenId];
        if (gauge == address(0) && gaugeKind == 2 && pool != address(0)) {
            try ICLPool(pool).gauge() returns (address g) {
                gauge = g;
            } catch {}
        }
    }

    function _safeTransfer(address token, address to, uint256 amt) internal {
        (bool ok, bytes memory d) = token.call(abi.encodeWithSelector(IERC20.transfer.selector, to, amt));
        if (!ok || (d.length > 0 && !abi.decode(d, (bool)))) revert TransferFailed();
    }

    function _tryTransfer(address token, address to, uint256 amt) internal returns (bool ok) {
        (bool s, bytes memory d) = token.call(abi.encodeWithSelector(IERC20.transfer.selector, to, amt));
        if (!s) return false;
        if (d.length == 0) return true;
        if (d.length < 32) return false;
        uint256 w;
        assembly ("memory-safe") {
            w := mload(add(d, 32))
        }
        return w == 1;
    }

    function _safeApprove(address token, address spender, uint256 amt) internal {
        (bool ok, bytes memory d) = token.call(abi.encodeWithSelector(IERC20.approve.selector, spender, amt));
        if (!ok || (d.length > 0 && !abi.decode(d, (bool)))) revert TransferFailed();
    }

    function _safeTransferFrom(address token, address from, address to, uint256 amt) internal {
        (bool ok, bytes memory d) = token.call(abi.encodeWithSelector(IERC20.transferFrom.selector, from, to, amt));
        if (!ok || (d.length > 0 && !abi.decode(d, (bool)))) revert TransferFailed();
    }

    function onERC721Received(address, address, uint256 tokenId, bytes calldata) external view override returns (bytes4) {

        if (nfpmEntry[msg.sender].clFactory == address(0) && positionNfpm[tokenId] != msg.sender) {
            revert NfpmNotApproved();
        }
        return this.onERC721Received.selector;
    }

    function onERC1155Received(address, address, uint256, uint256, bytes calldata) external pure returns (bytes4) {
        return this.onERC1155Received.selector;
    }

    function onERC1155BatchReceived(address, address, uint256[] calldata, uint256[] calldata, bytes calldata)
        external
        pure
        returns (bytes4)
    {
        return this.onERC1155BatchReceived.selector;
    }
}
