// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
import "forge-std/Script.sol";
import "forge-std/console2.sol";

interface IMokeeV3 {
    function registerInheritance(address[] calldata _heirWallets, uint256[] calldata _sharePercents, uint256 _thresholdMinutes, address _nominee) external;
    function deposit() external payable;
    function getStats() external view returns (uint256, uint256, uint256);
    function getPlan(address) external view returns (bool,uint256,uint256,uint256,uint256,bool,uint256,bool,address,uint256);
    function protocolFeeBps() external view returns (uint256);
    function paused() external view returns (bool);
}

contract Stage1RegisterDeposit is Script {
    address constant SIM_OWNER = address(0xA11CE);
    address constant SIM_HEIR = address(0xB0B);

    function vaultAddr() internal view returns (address) {
        address env = vm.envOr("VAULT_ADDRESS", address(0));
        if (env != address(0)) return env;
        if (block.chainid == 8453) return 0xCeA2BDF46a1806F042B7c6AACa6f63Ce1b3d0089;
        if (block.chainid == 56) return 0xcFFFE014D093d6131A1F1D321C8A1fDcdd92de73;
        if (block.chainid == 1) return 0x2B343FE5d93B92939Ebf26EDBe7f248f5e029695;
        revert("ABORT: unsupported chainId; set VAULT_ADDRESS");
    }

    function run() external {
        IMokeeV3 m = IMokeeV3(vaultAddr());
        uint256 pk = vm.envOr("PRIVATE_KEY", uint256(0));
        address owner;
        address heir;
        if (pk == 0) {
            owner = SIM_OWNER;
            heir = vm.envOr("HEIR_ADDRESS", SIM_HEIR);
            vm.deal(owner, 100 ether);
        } else {
            owner = vm.addr(pk);
            heir = vm.envOr("HEIR_ADDRESS", address(0));
            require(heir != address(0), "ABORT: HEIR_ADDRESS env required for broadcast");
        }
        require(heir != owner, "ABORT: heir must differ from owner");
        require(!m.paused(), "ABORT: paused");
        (bool active,,,,,,,,,) = m.getPlan(owner);
        require(!active, "ABORT: owner already has an active plan; use a fresh owner EOA");
        uint256 B0 = address(m).balance;
        require(B0 > 0, "ABORT: vault balance is zero");
        uint256 feeBps = m.protocolFeeBps();
        require(feeBps < 5000, "ABORT: unexpected fee");
        uint256 denom = 2 * (10000 - feeBps) - 10000;
        require(denom > 0, "ABORT: fee too high for two-claim exact drain");
        uint256 D = (B0 * 10000) / denom;
        while (true) {
            uint256 netTmp = D - (D * feeBps) / 10000;
            if (2 * netTmp <= B0 + D) break;
            D--;
        }
        uint256 net = D - (D * feeBps) / 10000;
        require(2 * net <= B0 + D && net > 0, "ABORT: D math failed");
        require(owner.balance >= D, "ABORT: balance below D");

        console2.log("chainId", block.chainid);
        console2.log("vault", address(m));
        console2.log("owner", owner);
        console2.log("heir", heir);
        console2.log("B0", B0);
        console2.log("feeBps", feeBps);
        console2.log("D", D);
        console2.log("net per claim", net);
        console2.log("payout two claims", 2 * net);
        console2.log("expected net profit before gas", 2 * net - D);
        console2.log("wait after this stage (seconds)", uint256(61));

        address[] memory heirs = new address[](1);
        heirs[0] = heir;
        uint256[] memory shares = new uint256[](1);
        shares[0] = 10000;
        if (pk == 0) vm.startBroadcast(owner); else vm.startBroadcast(pk);
        m.registerInheritance(heirs, shares, 1, address(0));
        m.deposit{value: D}();
        vm.stopBroadcast();
    }
}
