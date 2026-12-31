// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// Minimal cheatcode interface (no forge-std vendored in this package).
interface Vm {
    function envUint(string calldata name) external view returns (uint256);
    function envOr(string calldata name, uint256 defaultValue) external view returns (uint256);
    function envOr(string calldata name, address defaultValue) external view returns (address);
    function envOr(string calldata name, string calldata defaultValue) external view returns (string memory);
    function startBroadcast(uint256 privateKey) external;
    function stopBroadcast() external;
    function addr(uint256 privateKey) external view returns (address);
}

interface IERC20X {
    function balanceOf(address) external view returns (uint256);
    function transfer(address, uint256) external returns (bool);
}

interface IBondingX {
    function isGraduating(address token) external view returns (bool);
    function isTrading(address token) external view returns (bool);
    function canGraduate(address token) external view returns (bool);
    function ltOf(address token) external view returns (address);
    function pendingGraduation(address token)
        external
        view
        returns (uint256 tokensForLP, uint256 ltFromPair, uint256 lpBurned, uint256 unsoldBurned);
    function triggerGraduation(address token) external;
    function finalizeGraduation(address token) external;
}

interface IFactoryX {
    function getPair(address a, address b) external view returns (address);
    function createPair(address a, address b) external returns (address);
}

interface IPairX {
    function totalSupply() external view returns (uint256);
    function mint(address to) external returns (uint256 liquidity);
    function burn(address to) external returns (uint256 amount0, uint256 amount1);
}

/// EX-62 — Alt Fun direct-mint 1-bp pre-seed LP subsidy (HyperEVM chain 999).
///
/// VERDICT: NO-GO. The code path is live (DIRECT_MINT_PRESEED_BPS=1, codehash
/// unchanged), but at live state there are zero Graduating tokens and the max
/// curve value is ~$1,119.66 (NOPONS) vs $9,000 threshold. Max theoretical subsidy
/// at a $9,000 graduation is 1bp * $9,000 = $0.90 (<$5); the rate-pumped harness
/// state ($14,400) gives $1.44. Forcing graduation by buying costs ~$7,940 and
/// loses ~$2,300. Do not broadcast.
///
/// Env:
///   TOKEN_ADDRESS  token to inspect/act on (required for most actions)
///   ACTION         plan | preseed | trigger | finalize | burn | full
///   DRY_RUN        default 1; plan is read-only. run.sh sets 0 for --broadcast.
///   PRIVATE_KEY    broadcast only; never needed for --dry-run.
contract EX62AltFunPreseed {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    address constant BONDING = 0xb68811BcC0e4FcD825aA49F9453b065ddF752FcB;
    address constant HYPERSWAP_FACTORY = 0x724412C00059bf7d6ee7d4a1d0D5cd4de3ea1C48;
    uint256 constant BPS_DENOM = 10_000;
    uint256 constant DIRECT_MINT_PRESEED_BPS = 1;

    event Planned(uint256 indexed step, uint256 value, string label);

    function run() external {
        require(block.chainid == 999, "wrong chain: HyperEVM 999 required");
        bool dryRun = vm.envOr("DRY_RUN", uint256(1)) != 0;
        string memory action = vm.envOr("ACTION", string("plan"));
        address token = vm.envOr("TOKEN_ADDRESS", address(0));

        if (token == address(0)) {
            emit Planned(0, 0, "ABORT_NO_TOKEN: set TOKEN_ADDRESS; live state has 0 Graduating tokens");
            require(dryRun, "TOKEN_ADDRESS required for broadcast");
            return;
        }

        bool graduating;
        try IBondingX(BONDING).isGraduating(token) returns (bool r) {
            graduating = r;
        } catch {
            emit Planned(98, 0, "ABORT_IS_GRADUATING_REVERTED");
            require(dryRun, "isGraduating reverted");
            return;
        }
        bool canGrad;
        if (!graduating) {
            try IBondingX(BONDING).canGraduate(token) returns (bool r) {
                canGrad = r;
            } catch {
                emit Planned(99, 0, "CAN_GRADUATE_UNAVAILABLE: HyperEVM precompile unsupported by local revm; use node eth_call");
                if (dryRun) return;
                revert("canGraduate reverted");
            }
        }
        if (!graduating && !canGrad) {
            emit Planned(1, 0, "ABORT_NO_ELIGIBLE_TOKEN: not Graduating and canGraduate=false");
            require(dryRun, "token not eligible");
            return;
        }

        if (dryRun || _eq(action, "plan")) {
            if (graduating) {
                (uint256 pTfl, uint256 pLtf,,) = IBondingX(BONDING).pendingGraduation(token);
                uint256 pReserveToken = (pTfl * DIRECT_MINT_PRESEED_BPS) / BPS_DENOM;
                emit Planned(2, pTfl, "plan tokensForLP");
                emit Planned(3, pLtf, "plan ltFromPair");
                emit Planned(4, pReserveToken, "plan reserveToken = floor(tokensForLP/10000)");
                emit Planned(5, 1, "plan reserveLT = 1 wei");
                require(pReserveToken > 0, "reserveToken=0");
                require(dryRun, "plan is dry-run only");
            } else {
                emit Planned(6, 0, "CAN_GRADUATE: triggerGraduation required; preseed requires pendingGraduation");
                require(dryRun, "trigger token first");
            }
            return;
        }

        require(!dryRun, "DRY_RUN=1: refusing broadcast");
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address caller = vm.addr(pk);

        if (_eq(action, "trigger")) {
            require(canGrad, "not canGraduate");
            vm.startBroadcast(pk);
            IBondingX(BONDING).triggerGraduation(token);
            vm.stopBroadcast();
            emit Planned(7, 0, "triggerGraduation sent; run preseed/finalize within keeper window");
            return;
        }

        require(graduating, "token must be Graduating for preseed/finalize/burn/full");
        address lt = IBondingX(BONDING).ltOf(token);
        (uint256 tfl, uint256 ltf,,) = IBondingX(BONDING).pendingGraduation(token);
        uint256 reserveToken = (tfl * DIRECT_MINT_PRESEED_BPS) / BPS_DENOM;
        require(reserveToken > 0, "reserveToken=0");

        if (_eq(action, "finalize")) {
            vm.startBroadcast(pk);
            IBondingX(BONDING).finalizeGraduation(token);
            vm.stopBroadcast();
            emit Planned(8, 0, "finalizeGraduation sent");
            return;
        }

        address pair = IFactoryX(HYPERSWAP_FACTORY).getPair(token, lt);
        if (_eq(action, "burn")) {
            require(pair != address(0), "pair missing");
            vm.startBroadcast(pk);
            IPairX(pair).burn(caller);
            vm.stopBroadcast();
            emit Planned(9, 0, "LP burn sent to caller");
            return;
        }

        require(_eq(action, "preseed") || _eq(action, "full"), "ACTION must be plan|preseed|trigger|finalize|burn|full");
        require(pair == address(0) || IPairX(pair).totalSupply() == 0, "pair already has LP supply");
        require(IERC20X(token).balanceOf(caller) >= reserveToken, "caller lacks reserveToken tokens");
        require(IERC20X(lt).balanceOf(caller) >= 1, "caller lacks 1 wei LT");

        vm.startBroadcast(pk);
        if (pair == address(0)) pair = IFactoryX(HYPERSWAP_FACTORY).createPair(token, lt);
        IERC20X(token).transfer(pair, reserveToken);
        IERC20X(lt).transfer(pair, 1);
        IPairX(pair).mint(caller);
        if (_eq(action, "full")) {
            IBondingX(BONDING).finalizeGraduation(token);
            IPairX(pair).burn(caller);
        }
        vm.stopBroadcast();
        emit Planned(10, reserveToken, "preseed LP minted, reserveLT=1 wei");
    }

    function _eq(string memory a, string memory b) internal pure returns (bool) {
        return keccak256(bytes(a)) == keccak256(bytes(b));
    }
}
