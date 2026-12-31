// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./CasinoGameBaseV6.sol";

/**
 * @title HiLoGameV6 — RABBIT HI-LO on the V6 base
 * @notice Infinite deck (every card A…K equally likely). `start` commits the bet; the reveal deals the
 *         first card. From a shown card the player commits a move (`guess`) BEFORE the entropy block:
 *           0 HI   — next card is higher OR the same (wins with (14 − r) / 13)
 *           1 LO   — next card is lower OR the same  (wins with r / 13)
 *           2 SKIP — replace the card, the multiplier stays
 *           3 AUTO — n guesses in one go, each on the likelier side (HI on a tie), n = 1…MAX_AUTO
 *         Each correct guess multiplies the streak by the fair odds 13 / count (floored to bp); a wrong
 *         one ends it. After ≥ 1 correct guess the player may `cashOut` for bet × multiplier × rtp.
 *         BIT-FOR-BIT mirror of the app's hiloEngine.ts.
 *
 * Card = mod(52): rank = c % 13 + 1 (A = 1 … K = 13), suit = c / 13 (cosmetic). A certain guess (HI on
 * an ace, LO on a king) is refused. The multiplier is capped at MAX_MULT_BP (only ever lowers a payout).
 *
 * Reserve grows with the streak: a move reserves the payout its best outcome can reach (AUTO: the
 * likelier side pays at most 13/7 per step), checked against the pool's max-win and solvency.
 *
 * Timeouts: a committed move never revealed inside the hash window is lost; a streak idling on a shown
 * card for IDLE_BLOCKS is cashed out TO THE PLAYER (at ×1 × rtp if no guess was won yet).
 *
 * RNG stream (shared with the other V6 engines): draw i = 64-bit chunk (i % 4) of
 * keccak256(seed ‖ uint32(i / 4)), lowest first. Seed nonce = (id << 16) | draws so far.
 */
contract HiLoGameV6 is CasinoGameBaseV6 {
    uint256 public constant IDLE_BLOCKS = 36000;          // ≈ 1 h on Robinhood (~10 blocks/s)
    uint256 public constant MAX_AUTO = 20;
    uint256 public constant MAX_MULT_BP = 10000 * 10000;  // 10 000×

    enum Status { NONE, DEAL_COMMITTED, SAFE, COMMITTED, LOST, CASHED }
    struct Streak {
        address player; uint48 commitBlock; uint48 lastBlock; uint16 rtpBP; Status status;
        uint8 card; uint8 mode; uint8 pendingN; bool cashAtEnd; uint16 steps; uint16 draws;
        uint128 bet; uint128 reserved;
        uint128 payout; uint64 multBP;
    }
    mapping(uint256 => Streak) internal _streaks;
    uint256 public totalStreaks;

    event StreakStarted(uint256 indexed id, address indexed player, uint256 bet);
    event CardDealt(uint256 indexed id, address indexed player, bytes32 seed, uint8 card);
    event GuessCommitted(uint256 indexed id, address indexed player, uint16 fromStep, uint8 mode, uint8 n, bool cashAtEnd);
    event GuessRevealed(uint256 indexed id, address indexed player, bytes32 seed, uint16 fromStep, uint256 cards, uint8 drawn, bool survived, uint256 multBP, uint256 payout);
    event StreakCashedOut(uint256 indexed id, address indexed player, uint16 steps, uint256 payout);
    event StreakForfeited(uint256 indexed id, address indexed player);

    error WrongState();

    constructor(InitArgs memory a) CasinoGameBaseV6(a) {}

    function _betCount() internal view override returns (uint256) { return totalStreaks; }
    function _scanPastLive() internal pure override returns (bool) { return true; }   // streaks can stand for a while

    // ── odds ─────────────────────────────────────────────────
    function rankOf(uint8 card) public pure returns (uint256) { return uint256(card) % 13 + 1; }
    /// @notice winning outcomes (of 13) for HI (0) / LO (1) on rank r
    function countOf(uint256 r, uint8 side) public pure returns (uint256) { return side == 0 ? 14 - r : r; }
    /// @notice the side AUTO takes on rank r: the likelier one, HI on a tie
    function autoSide(uint256 r) public pure returns (uint8) { return 14 - r >= r ? 0 : 1; }
    /// @notice multiplier after a won guess: floor(m · 13 / count), capped
    function stepMult(uint256 m, uint256 count) public pure returns (uint256 n) {
        n = (m * 13) / count;
        if (n > MAX_MULT_BP) n = MAX_MULT_BP;
    }
    function _pay(Streak storage s, uint256 m) private view returns (uint256) {
        return (uint256(s.bet) * m * s.rtpBP) / (BP * BP);
    }

    // ── RNG ──────────────────────────────────────────────────
    struct Rng { bytes32 seed; uint256 i; uint256 word; }
    function _mod(Rng memory r, uint256 n) private pure returns (uint256) {
        uint256 i = r.i;
        uint256 k = i & 3;
        uint256 w;
        if (k == 0) {
            bytes32 s = r.seed;
            assembly ("memory-safe") {
                mstore(0x00, s)
                mstore(0x20, shl(224, shr(2, i)))
                w := keccak256(0x00, 0x24)
            }
            r.word = w;
        } else {
            w = r.word;
        }
        unchecked { r.i = i + 1; }
        return ((w >> (64 * k)) & 0xFFFFFFFFFFFFFFFF) % n;
    }

    // ── play ─────────────────────────────────────────────────
    /// @notice New streak: stake `bet`; the reveal deals the first card.
    function start(uint256 bet) external nonReentrant whenNotPaused returns (uint256 id) {
        if (bet == 0 || bet >= MAX_AMOUNT) revert BadInput();
        uint256 nowB = _beginBet();
        uint16 rtp = config.rtpBP;
        uint256 reserve = (bet * rtp) / BP;                 // an idle streak is paid ×1 × rtp
        _openBet(bet, reserve);
        _pullAndFee(bet);
        id = totalStreaks++;
        Streak storage s = _streaks[id];
        s.player = msg.sender; s.rtpBP = rtp; s.bet = uint128(bet); s.reserved = uint128(reserve); s.multBP = uint64(BP);
        s.commitBlock = uint48(nowB); s.lastBlock = uint48(nowB); s.status = Status.DEAL_COMMITTED;
        _recordBet(msg.sender, id);
        emit StreakStarted(id, msg.sender, bet);
    }

    /// @notice From a shown card: commit a move (see modes above). Reserves what its best outcome can pay.
    function guess(uint256 id, uint8 mode, uint8 n, bool cashAtEnd) external nonReentrant {
        Streak storage s = _streaks[id];
        if (s.player != msg.sender) revert NotFound();
        if (s.status != Status.SAFE) revert WrongState();
        if (mode > 3 || n == 0 || (mode != 3 && n != 1) || n > MAX_AUTO) revert BadInput();
        uint256 r = rankOf(s.card);
        uint256 m = s.multBP;
        if (mode < 2) {
            uint256 c = countOf(r, mode);
            if (c >= 13) revert BadInput();                 // certain guess
            m = stepMult(m, c);
        } else if (mode == 3) {
            for (uint256 i = 0; i < n; ++i) m = stepMult(m, 7);   // likelier side pays at most 13/7
        }
        uint256 target = _pay(s, m);
        uint256 extra = target > s.reserved ? target - s.reserved : 0;
        if (extra > 0) {
            Config memory c = config;
            uint256 avail = availableLiquidity();
            // same max-win rule as a new bet: the whole streak's payout vs the free pool (+ its stake)
            if (target > ((avail + s.reserved) * c.maxWinBP) / BP + s.bet) revert WinExceedsMax();
            _reserveMore(extra);
            s.reserved = uint128(target);
        }
        uint256 nowB = _l2();
        s.mode = mode; s.pendingN = n; s.cashAtEnd = cashAtEnd;
        s.commitBlock = uint48(nowB); s.lastBlock = uint48(nowB); s.status = Status.COMMITTED;
        emit GuessCommitted(id, msg.sender, s.steps, mode, n, cashAtEnd);
    }

    /// @notice Permissionless: reveal the pending deal or move (payouts always go to the streak's player).
    function reveal(uint256 id) external nonReentrant returns (uint256 payout) {
        Streak storage s = _streaks[id];
        if (s.player == address(0)) revert NotFound();
        Status st = s.status;
        if (st != Status.DEAL_COMMITTED && st != Status.COMMITTED) revert AlreadySettled();
        bytes32 seed = _seed(s.commitBlock, s.player, (id << 16) | s.draws);
        Rng memory rng = Rng(seed, 0, 0);
        s.lastBlock = uint48(_l2());
        if (st == Status.DEAL_COMMITTED) {
            uint8 c0 = uint8(_mod(rng, 52));
            s.card = c0; s.draws += 1; s.status = Status.SAFE;
            emit CardDealt(id, s.player, seed, c0);
            return 0;
        }
        uint16 from = s.steps;
        uint256 m = s.multBP;
        uint8 card = s.card;
        uint8 mode = s.mode;
        uint8 n = s.pendingN;
        uint256 cards;
        uint8 drawn;
        bool dead;
        for (uint8 i = 0; i < n; ++i) {
            uint8 nc = uint8(_mod(rng, 52));
            cards |= uint256(nc) << (6 * i);
            drawn++;
            if (mode == 2) { card = nc; break; }            // skip: new card, same multiplier
            uint256 r = rankOf(card); uint256 nr = rankOf(nc);
            uint8 side = mode == 3 ? autoSide(r) : mode;
            bool ok = side == 0 ? nr >= r : nr <= r;
            card = nc;
            if (!ok) { dead = true; break; }
            m = stepMult(m, countOf(r, side));
            s.steps += 1;
        }
        s.card = card; s.draws += drawn; s.multBP = uint64(m);
        if (dead) {
            s.status = Status.LOST;
            _closeBet(s.player, s.reserved, 0);
        } else if (s.cashAtEnd && s.steps > 0) payout = _cash(s);
        else s.status = Status.SAFE;
        emit GuessRevealed(id, s.player, seed, from, cards, drawn, !dead, m, payout);
        if (payout > 0) emit StreakCashedOut(id, s.player, s.steps, payout);
    }

    function _cash(Streak storage s) private returns (uint256 payout) {
        payout = _pay(s, s.multBP);
        if (payout > s.reserved) payout = s.reserved;       // unreachable by construction
        s.status = Status.CASHED; s.payout = uint128(payout);
        _closeBet(s.player, s.reserved, payout);
    }

    /// @notice Take the money after at least one won guess (only the player).
    function cashOut(uint256 id) external nonReentrant returns (uint256 payout) {
        Streak storage s = _streaks[id];
        if (s.player != msg.sender) revert NotFound();
        if (s.status != Status.SAFE || s.steps == 0) revert WrongState();
        payout = _cash(s);
        emit StreakCashedOut(id, s.player, s.steps, payout);
    }

    function forfeit(uint256 id) external nonReentrant {
        Streak storage s = _streaks[id];
        if (s.player == address(0)) revert NotFound();
        Status st = s.status;
        if (st == Status.LOST || st == Status.CASHED) revert AlreadySettled();
        if (!_expireBet(id, _l2())) revert TooEarly();
    }

    /// @dev A missed reveal is lost (stake stays with the pool); a streak idling on a shown card is cashed out to its player.
    function _expireBet(uint256 id, uint256 nowB) internal override returns (bool) {
        Streak storage s = _streaks[id];
        Status st = s.status;
        if (st == Status.LOST || st == Status.CASHED || st == Status.NONE) return true;
        if (st == Status.DEAL_COMMITTED || st == Status.COMMITTED) {
            if (!_isExpired(s.commitBlock, nowB)) return false;
            s.status = Status.LOST;
            _closeBet(s.player, s.reserved, 0);
            _countExpired();
            emit StreakForfeited(id, s.player);
            return true;
        }
        // SAFE: idle too long → pay the player what they have
        if (nowB <= uint256(s.lastBlock) + IDLE_BLOCKS) return false;
        uint256 payout = _cash(s);
        emit StreakCashedOut(id, s.player, s.steps, payout);
        return true;
    }

    // ── views ────────────────────────────────────────────────
    /// @notice Replay a move: from `card` with `mode`/`n`, the cards a seed draws (6 bits each), how many were drawn, whether it survived and the multiplier reached from `multBP`.
    function previewGuess(bytes32 seed, uint8 card, uint8 mode, uint8 n, uint256 multBP) external pure returns (uint256 cards, uint8 drawn, bool survived, uint256 mOut) {
        Rng memory rng = Rng(seed, 0, 0);
        mOut = multBP; survived = true;
        for (uint8 i = 0; i < n; ++i) {
            uint8 nc = uint8(_mod(rng, 52));
            cards |= uint256(nc) << (6 * i);
            drawn++;
            if (mode == 2) break;
            uint256 r = rankOf(card); uint256 nr = rankOf(nc);
            uint8 side = mode == 3 ? autoSide(r) : mode;
            bool ok = side == 0 ? nr >= r : nr <= r;
            card = nc;
            if (!ok) { survived = false; break; }
            mOut = stepMult(mOut, countOf(r, side));
        }
    }
    function previewDeal(bytes32 seed) external pure returns (uint8) { Rng memory rng = Rng(seed, 0, 0); return uint8(_mod(rng, 52)); }

    function streaks(uint256 id) external view returns (
        address player, uint8 status, uint8 card, uint16 steps, uint256 multBP, uint256 bet, uint256 reserved, uint256 payout,
        uint256 rtpBP, uint256 commitBlock, uint8 mode, uint8 pendingN, bool settled
    ) {
        Streak storage s = _streaks[id];
        return (s.player, uint8(s.status), s.card, s.steps, s.multBP, s.bet, s.reserved, s.payout, s.rtpBP, s.commitBlock, s.mode, s.pendingN,
            s.status == Status.LOST || s.status == Status.CASHED);
    }
    function userStreaks(address u, uint256 i) external view returns (uint256) { return _userBetAt(u, i); }
    function getUserStreakCount(address u) external view returns (uint256) { return _userBetCount(u); }
}
