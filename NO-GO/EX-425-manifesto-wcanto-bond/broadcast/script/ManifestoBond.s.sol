// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.20;

interface Vm {
    function envUint(string calldata) external view returns (uint256);
    function envOr(string calldata, uint256) external view returns (uint256);
    function addr(uint256) external view returns (address);
    function startBroadcast(uint256 privateKey) external;
    function stopBroadcast() external;
}
interface IERC20Min {
    function balanceOf(address) external view returns (uint256);
    function approve(address, uint256) external returns (bool);
    function transfer(address, uint256) external returns (bool);
}
interface IUniPairMin {
    function getReserves() external view returns (uint112, uint112, uint32);
    function swap(uint256, uint256, address, bytes calldata) external;
}
interface IBondMin {
    function available() external view returns (bool);
    function assetPrice() external view returns (uint256);
    function bondPrice() external view returns (uint256);
    function deposit(uint256, uint256, address) external returns (uint256);
    function redeem(address, bool) external returns (uint256);
}

/// Two-stage permissionless deposit/redeem for the frozen-state Manifesto WCANTO bond.
/// STAGE=1: buy WCANTO with NOTE via NOTE/WCANTO pair, approve and deposit (pulls 2x amount).
/// STAGE=2: after >=259,200s vest, redeem MNF and sell into NOTE/MNF pair for NOTE.
/// NEVER runs unless CONFIRM_BROADCAST=1 and PRIVATE_KEY env var is provided by operator.
contract ManifestoBond {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    IERC20Min constant NOTE = IERC20Min(0x4e71A2E537B7f9D9413D3991D37958c0b5e1e503);
    IERC20Min constant MNF = IERC20Min(0xfC65316f26949B268f82519256C159B23ACC938F);
    IERC20Min constant WCANTO = IERC20Min(0x826551890Dc65655a0Aceca109aB11AbDbD7a07B);
    IERC20Min constant NOTE_MNF_PAIR_TOKEN = IERC20Min(0xF65af1E61D7aC87d73E347D17E369Dc2118E9517);
    IUniPairMin constant PAIR_WCANTO = IUniPairMin(0x23791848Af6AE25e1Bcd583a93812E918969753C);
    IUniPairMin constant PAIR_MNF = IUniPairMin(0xF65af1E61D7aC87d73E347D17E369Dc2118E9517);
    IBondMin constant BOND = IBondMin(0xb6FdEd38434BC74d281210F2D2e0BA8bDD833FDa);

    function run() external {
        require(block.chainid == 7700, "wrong chain: Canto 7700 required");
        require(vm.envOr("CONFIRM_BROADCAST", uint256(0)) == 1, "set CONFIRM_BROADCAST=1 to broadcast");
        require(BOND.available(), "bond unavailable");
        require(BOND.assetPrice() == 73599700, "oracle changed");
        require(BOND.bondPrice() == 271740, "bond price changed");
        uint256 stage = vm.envUint("STAGE"); // 1=deposit, 2=redeem/sell
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address owner = vm.addr(pk);
        vm.startBroadcast(pk);
        if (stage == 1) {
            uint256 wcantoOut = vm.envOr("WCANTO_OUT", uint256(400 ether));
            require(wcantoOut % 2 == 0 && wcantoOut >= 4 ether, "bad WCANTO_OUT");
            (uint112 rNote, uint112 rWcanto,) = PAIR_WCANTO.getReserves();
            uint256 amountIn = (uint256(rNote) * wcantoOut * 1000) / ((uint256(rWcanto) - wcantoOut) * 997) + 1;
            require(NOTE.balanceOf(owner) >= amountIn, "insufficient NOTE balance for WCANTO purchase");
            NOTE.transfer(address(PAIR_WCANTO), amountIn);
            PAIR_WCANTO.swap(0, wcantoOut, owner, hex"");
            require(WCANTO.balanceOf(owner) >= wcantoOut, "WCANTO acquisition failed");
            WCANTO.approve(address(BOND), type(uint256).max);
            uint256 payout = BOND.deposit(wcantoOut / 2, type(uint256).max, owner);
            require(payout > 0, "zero payout");
        } else if (stage == 2) {
            BOND.redeem(owner, false);
            uint256 mnfBal = MNF.balanceOf(owner);
            require(mnfBal > 0, "nothing to redeem or still vesting");
            (uint112 rNote, uint112 rMnf,) = PAIR_MNF.getReserves();
            uint256 amtInWithFee = mnfBal * 997;
            uint256 noteOut = (uint256(rNote) * amtInWithFee) / (uint256(rMnf) * 1000 + amtInWithFee);
            require(noteOut > 0, "zero NOTE quote");
            MNF.transfer(address(PAIR_MNF), mnfBal);
            PAIR_MNF.swap(noteOut, 0, owner, hex"");
        } else {
            revert("STAGE must be 1 or 2");
        }
        vm.stopBroadcast();
    }
}
