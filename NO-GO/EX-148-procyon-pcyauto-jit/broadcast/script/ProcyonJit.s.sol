// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

interface Vm {
    function startBroadcast(uint256 privateKey) external;
    function stopBroadcast() external;
    function startPrank(address msgSender, address txOrigin) external;
    function stopPrank() external;
    function store(address target, bytes32 slot, bytes32 value) external;
    function addr(uint256 privateKey) external returns (address);
    function envUint(string calldata name) external view returns (uint256);
    function envOr(string calldata name, uint256 defaultValue) external view returns (uint256);
    function envOr(string calldata name, bool defaultValue) external view returns (bool);
    function envOr(string calldata name, address defaultValue) external view returns (address);
}

interface IERC20 {
    function balanceOf(address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
    function transfer(address, uint256) external returns (bool);
}

interface IPair is IERC20 {
    function getReserves() external view returns (uint112, uint112, uint32);
    function swap(uint256 amount0Out, uint256 amount1Out, address to, bytes calldata data) external;
}

interface IVault {
    function paused() external view returns (bool);
    function deposit(uint256 amount) external;
    function withdraw(uint256 shares) external;
    function userInfo(address) external view returns (uint256, uint256, uint256, uint256);
    function balanceOf() external view returns (uint256);
    function totalShares() external view returns (uint256);
}

interface IMC {
    function pendingPCY(uint256 pid, address user) external view returns (uint256);
}

/// @notice EX-148 Procyon PCYAutoCompound JIT share-inflation execution script.
/// Dry-run default (DRY_RUN=true) uses cheatcodes only in local simulation. Broadcast requires
/// PRIVATE_KEY in env and the EOA to already hold CAPITAL_WEI WCRO (wrap CRO first).
contract ProcyonJit {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    address constant WCRO = 0x5C7F8A570d578ED84E63fdFA7b1eE72dEae1AE23;
    address constant PCY  = 0xAd421C4F5F091f597361080d47B6f44ED44F155a;
    address constant USDC = 0xc21223249CA28397B4B6541dfFaEcC539BfF0c59;
    address constant PAIR_A = 0xFa7Eb59bf6c92796d897e6C252BD6a2a862A408b; // WCRO/PCY
    address constant PAIR_B = 0xf0AE7f424d0ef955C38B613df5cadB2A64288E6A; // PCY/USDC
    address constant VAULT = 0x63A3F0a1DC1944FfA8C8fA7cc1F9fb212ce69E9D;
    address constant MC = 0x27e85F98B48D447D0148AFeCa7b149b0E69c2c2e;

    event Result(
        address who,
        uint256 capitalIn,
        uint256 pcyBought,
        uint256 shares,
        uint256 pcyReceived,
        uint256 finalWcro,
        uint256 finalUsdc,
        uint256 pendingBefore
    );

    function getAmountOut(uint256 amountIn, uint256 reserveIn, uint256 reserveOut) internal pure returns (uint256) {
        uint256 a = amountIn * 997;
        return a * reserveOut / (reserveIn * 1000 + a);
    }

    function run() external {
        bool dry = vm.envOr("DRY_RUN", true);
        uint256 capital = vm.envOr("CAPITAL_WEI", uint256(8 ether));
        uint256 splitBps = vm.envOr("SPLIT_BPS", uint256(2800));
        address sender = vm.envOr("SENDER", address(0xBEEF));
        address who;

        require(!IVault(VAULT).paused(), "ABORT: vault paused");
        uint256 pendingBefore = IMC(MC).pendingPCY(0, VAULT);
        require(pendingBefore > 1_000e18, "ABORT: pending PCY below 1,000 PCY threshold");
        require(splitBps <= 10000, "ABORT: bad split");
        require(capital > 0, "ABORT: zero capital");

        if (dry) {
            who = sender;
            vm.store(WCRO, keccak256(abi.encode(who, uint256(3))), bytes32(capital));
            vm.startPrank(who, who);
        } else {
            uint256 pk = vm.envUint("PRIVATE_KEY");
            who = vm.addr(pk);
            require(IERC20(WCRO).balanceOf(who) >= capital, "ABORT: wrap CRO to WCRO first (balance < CAPITAL_WEI)");
            vm.startBroadcast(pk);
        }

        IERC20 wcro = IERC20(WCRO);
        IERC20 pcy = IERC20(PCY);
        IPair pairA = IPair(PAIR_A);
        IPair pairB = IPair(PAIR_B);
        IVault vault = IVault(VAULT);

        (uint112 rA0, uint112 rA1, ) = pairA.getReserves();
        uint256 pcyBought = getAmountOut(capital, uint256(rA0), uint256(rA1));
        require(pcyBought > 0, "ABORT: zero PCY out");
        wcro.transfer(PAIR_A, capital);
        pairA.swap(0, pcyBought, who, "");

        pcy.approve(VAULT, type(uint256).max);
        vault.deposit(pcyBought);
        (uint256 shares, , , ) = vault.userInfo(who);
        require(shares > 0, "ABORT: zero shares minted");
        vault.withdraw(shares);

        uint256 pcyReceived = pcy.balanceOf(who);
        require(pcyReceived > 0, "ABORT: zero PCY withdrawn");
        uint256 pcyToA = pcyReceived * splitBps / 10000;
        uint256 pcyToB = pcyReceived - pcyToA;

        (uint112 rA0b, uint112 rA1b, ) = pairA.getReserves();
        uint256 wcroOut = getAmountOut(pcyToA, uint256(rA1b), uint256(rA0b));
        pcy.transfer(PAIR_A, pcyToA);
        pairA.swap(wcroOut, 0, who, "");

        (uint112 rB0, uint112 rB1, ) = pairB.getReserves();
        uint256 usdcOut = getAmountOut(pcyToB, uint256(rB0), uint256(rB1));
        pcy.transfer(PAIR_B, pcyToB);
        pairB.swap(0, usdcOut, who, "");

        uint256 finalWcro = wcro.balanceOf(who);
        uint256 finalUsdc = IERC20(USDC).balanceOf(who);
        emit Result(who, capital, pcyBought, shares, pcyReceived, finalWcro, finalUsdc, pendingBefore);

        if (dry) vm.stopPrank();
        else vm.stopBroadcast();
    }
}
