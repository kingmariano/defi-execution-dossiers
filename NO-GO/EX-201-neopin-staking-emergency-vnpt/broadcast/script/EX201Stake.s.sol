// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "forge-std/console2.sol";

interface IERC20X {
    function balanceOf(address) external view returns (uint256);
    function totalSupply() external view returns (uint256);
    function increaseAllowance(address, uint256) external returns (bool);
    function transfer(address, uint256) external returns (bool);
}
interface IWKLAYX is IERC20X { function deposit() external payable; }
interface IPairX {
    function token0() external view returns (address);
    function token1() external view returns (address);
    function getReserves() external view returns (uint112, uint112, uint32);
    function swap(uint256, uint256, address, bytes calldata) external;
}
interface IStakeX {
    function enterStaking(uint256) external;
    function emergencyWithdraw(uint256) external;
    function poolLength() external view returns (uint256);
    function owner() external view returns (address);
    function userInfo(uint256, address) external view returns (uint256[4] memory);
}

/// @title EX-201 NEOPIN Staking staged executor (Kaia chain id 8217)
/// @notice NO-GO reproduction: emergencyWithdraw(0) restores NPT but does not burn vNPT.
/// Default stage=enter. Stage=exit requires block.number > unlockBlockNumber (172,800-block lockup).
contract EX201Stake is Script {
    address constant STAKE = 0x306ee01a6bA3b4a8e993fA2C1ADC7ea24462000c;
    address constant NPT   = 0xE06597D02A2C3AA7a9708DE2Cfa587B128bd3815;
    address constant VNPT  = 0xA3935a0A6546719502AA28BC32C623AB69bbE7b6;
    address constant WKLAY = 0x57D1a61e4fD09fBf16E35b04959e94DCF2032974;
    address constant PAIR  = 0x645Be3e348758559d7be2975e2ef4307CE50456b;
    uint256 constant LOCK_BLOCKS = 172800;

    function run() external {
        require(block.chainid == 8217, "wrong chain: expected Kaia 8217");
        bool dry = vm.envOr("EXECUTION_DRY_RUN", false);
        address sender;
        if (dry) {
            sender = vm.envOr("SENDER_ADDRESS", address(0x000000000000000000000000000000000000bEEF));
            vm.deal(sender, 50 ether);
            vm.startBroadcast(sender);
        } else {
            uint256 pk = vm.envUint("PRIVATE_KEY");
            sender = vm.addr(pk);
            require(sender != address(0), "bad sender");
            vm.startBroadcast(pk);
        }
        string memory stage = vm.envOr("STAGE", string("enter"));
        if (keccak256(bytes(stage)) == keccak256(bytes("enter"))) {
            _enter(sender);
        } else if (keccak256(bytes(stage)) == keccak256(bytes("exit"))) {
            _exit(sender);
        } else {
            revert("STAGE must be enter or exit");
        }
        vm.stopBroadcast();
    }

    function _enter(address sender) internal {
        require(IStakeX(STAKE).poolLength() == 2, "unexpected poolLength");
        if (IStakeX(STAKE).owner() == address(0)) revert("owner unset");
        uint256 amount = vm.envOr("NPT_AMOUNT_WEI", uint256(100e18));
        require(amount > 0, "zero amount");
        uint256 bal = IERC20X(NPT).balanceOf(sender);
        if (bal < amount) {
            uint256 needed = amount - bal;
            address t0 = IPairX(PAIR).token0();
            address t1 = IPairX(PAIR).token1();
            require(t0 == WKLAY && t1 == NPT, "unexpected pair orientation");
            (uint112 r0, uint112 r1, ) = IPairX(PAIR).getReserves();
            require(needed < uint256(r1), "NPT reserve too low");
            uint256 wkIn = (uint256(r0) * needed * 1000) / ((uint256(r1) - needed) * 997) + 1;
            require(sender.balance >= wkIn, "insufficient KAIA for NPT purchase");
            IWKLAYX(WKLAY).deposit{value: wkIn}();
            require(IERC20X(WKLAY).transfer(PAIR, wkIn), "WKLAY transfer failed");
            IPairX(PAIR).swap(0, needed, sender, "");
            console2.log("bought NPT with WKLAY", wkIn);
        }
        require(IERC20X(NPT).balanceOf(sender) >= amount, "NPT balance insufficient");
        require(IERC20X(NPT).increaseAllowance(STAKE, type(uint256).max), "increaseAllowance failed");
        IStakeX(STAKE).enterStaking(amount);
        uint256[4] memory ui = IStakeX(STAKE).userInfo(0, sender);
        require(ui[0] == amount, "stake accounting mismatch");
        console2.log("entered staking NPT", amount);
        console2.log("unlockBlockNumber", ui[3]);
        console2.log("vNPT minted balance", IERC20X(VNPT).balanceOf(sender));
        console2.log("vNPT totalSupply", IERC20X(VNPT).totalSupply());
    }

    function _exit(address sender) internal {
        uint256[4] memory ui = IStakeX(STAKE).userInfo(0, sender);
        require(ui[0] > 0, "no staked position for sender");
        require(block.number > ui[3], "withdraw locked: block.number <= unlockBlockNumber");
        uint256 nptBefore = IERC20X(NPT).balanceOf(sender);
        uint256 vnBefore = IERC20X(VNPT).balanceOf(sender);
        IStakeX(STAKE).emergencyWithdraw(0);
        uint256 nptAfter = IERC20X(NPT).balanceOf(sender);
        uint256 vnAfter = IERC20X(VNPT).balanceOf(sender);
        require(nptAfter == nptBefore + ui[0], "NPT principal not restored");
        require(vnAfter == vnBefore, "vNPT unexpectedly burned");
        console2.log("emergencyWithdraw restored NPT", ui[0]);
        console2.log("vNPT retained (unbacked)", vnAfter);
        console2.log("staking NPT balance", IERC20X(NPT).balanceOf(STAKE));
    }
}
