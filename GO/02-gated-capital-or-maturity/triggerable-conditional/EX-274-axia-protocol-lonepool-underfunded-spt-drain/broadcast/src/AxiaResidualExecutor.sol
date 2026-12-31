// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

interface IERC20x {
    function balanceOf(address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
    function transfer(address, uint256) external returns (bool);
}

interface IAxiaX is IERC20x {
    function nextDayTime() external view returns (uint256);
}

interface ILonePoolX {
    function totalFrozen() external view returns (uint256);
    function frozenOf(address) external view returns (uint256);
    function dividendsOf(address) external view returns (uint256);
    function MINIMUM_STAKE() external view returns (uint256);
    function stakingEnabled() external view returns (bool);
    function StakeTokens(uint256) external;
    function UnstakeTokens(uint256) external;
}

interface IUniV2PairX {
    function token0() external view returns (address);
    function token1() external view returns (address);
    function getReserves() external view returns (uint112, uint112, uint32);
    function swap(uint256, uint256, address, bytes calldata) external;
}

/// @notice Atomic stake + atomic claim executor for EX-274 (Axia Protocol, Polygon).
/// Deployed by the treasury EOA in PHASE=stake, funded with WETH, and later called
/// once in PHASE=claim so trigger + unstake + sell happen in a single transaction.
contract AxiaResidualExecutor {
    address public immutable owner;

    IAxiaX private constant AXIA = IAxiaX(0x49690541E3f6E933A9aa3cFFEe6010a7BB5B72d7);
    IERC20x private constant WETH = IERC20x(0x7ceB23fD6bC0adD59E62ac25578270cFf1b9f619);
    ILonePoolX private constant LONE = ILonePoolX(0x6c43CD84F2199eeF1e7FcF169357b6c7948EfE03);
    IUniV2PairX private constant PAIR = IUniV2PairX(0xFa447eeC17206c4948cba28a229346AF925C2B07);

    // LonePool receives 10% of token.pool1Amount per emission: 188,984.3427521806640625 AXIA.
    uint256 private constant LONE_EMISSION_SHARE = 188984342752180664062500;
    uint256 private constant STAKE_SAFETY_NUM = 999;
    uint256 private constant STAKE_SAFETY_DEN = 1000;

    uint256 public stakedAmount;
    uint256 public wethSpent;

    event Staged(uint256 axiaStaked, uint256 wethSpent);
    event Claimed(uint256 dividend, uint256 triggerReward, uint256 axiaSold, uint256 wethReturned);

    constructor() {
        owner = msg.sender;
    }

    function optimalStake() public view returns (uint256 x) {
        uint256 poolBal = AXIA.balanceOf(address(LONE));
        uint256 frozen = LONE.totalFrozen();
        require(poolBal > 0 && frozen > 0, "empty pool");
        require(LONE_EMISSION_SHARE > poolBal, "poolBal >= emission share; re-size manually");
        uint256 raw = (poolBal * frozen) / (LONE_EMISSION_SHARE - poolBal);
        x = (raw * STAKE_SAFETY_NUM) / STAKE_SAFETY_DEN;
        require(x >= LONE.MINIMUM_STAKE(), "below minimum stake");
    }

    function requiredWeth(uint256 x) public view returns (uint256) {
        require(PAIR.token0() == address(AXIA) && PAIR.token1() == address(WETH), "pair order");
        (uint112 rAxia, uint112 rWeth,) = PAIR.getReserves();
        require(x > 0 && x < uint256(rAxia), "size > reserve");
        return (uint256(rWeth) * x * 1000) / ((uint256(rAxia) - x) * 997) + 1;
    }

    /// @notice Buys the computed AXIA amount from the QuickSwap pair with WETH held by this contract and stakes it.
    function stage() external {
        require(msg.sender == owner, "only owner");
        require(LONE.stakingEnabled(), "staking disabled");
        uint256 x = optimalStake();
        uint256 wethIn = requiredWeth(x);
        require(WETH.balanceOf(address(this)) >= wethIn, "insufficient WETH in executor");
        require(WETH.transfer(address(PAIR), wethIn), "WETH transfer");
        PAIR.swap(x, 0, address(this), "");
        require(AXIA.balanceOf(address(this)) >= x, "bought short");
        require(AXIA.approve(address(LONE), type(uint256).max), "approve");
        LONE.StakeTokens(x);
        stakedAmount = x;
        wethSpent = wethIn;
        emit Staged(x, wethIn);
    }

    /// @notice Atomically triggers the daily emission if open, unstakes principal + dividend, sells all AXIA, returns WETH.
    function claimAndSell() external {
        require(msg.sender == owner, "only owner");
        uint256 x = LONE.frozenOf(address(this));
        require(x > 0, "no stake");
        uint256 trig;
        if (block.timestamp >= AXIA.nextDayTime()) {
            uint256 b0 = AXIA.balanceOf(address(this));
            require(AXIA.transfer(address(this), 0), "trigger transfer");
            trig = AXIA.balanceOf(address(this)) - b0;
        }
        uint256 divs = LONE.dividendsOf(address(this));
        require(divs > 0, "not matured or emission not credited");
        uint256 beforeBal = AXIA.balanceOf(address(this));
        LONE.UnstakeTokens(x);
        uint256 received = AXIA.balanceOf(address(this)) - beforeBal;
        require(received >= x, "principal short");
        divs = received - x;

        uint256 all = AXIA.balanceOf(address(this));
        (uint112 rAxia, uint112 rWeth,) = PAIR.getReserves();
        uint256 a = all * 997;
        uint256 out = uint256(rWeth) * a / (uint256(rAxia) * 1000 + a);
        require(AXIA.transfer(address(PAIR), all), "AXIA transfer");
        PAIR.swap(0, out, address(this), "");
        uint256 wethBal = WETH.balanceOf(address(this));
        require(WETH.transfer(owner, wethBal), "WETH return");
        emit Claimed(divs, trig, all, wethBal);
    }
}
