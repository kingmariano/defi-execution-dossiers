// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

interface Vm {
    function createSelectFork(string calldata urlOrAlias, uint256 blockNumber) external returns (uint256);
    function createSelectFork(string calldata urlOrAlias) external returns (uint256);
    function warp(uint256) external;
    function deal(address who, uint256 newBalance) external;
    function prank(address msgSender) external;
    function envOr(string calldata name, string calldata defaultValue) external returns (string memory);
}
struct Price { uint256 base; uint256 premium; }
struct DiscountDetails { bool active; address discountValidator; bytes32 key; uint256 discount; }
interface IBaseRegistrar {
    function controllers(address) external view returns (bool);
    function nameExpires(uint256) external view returns (uint256);
    function isAvailable(uint256) external view returns (bool);
    function ownerOf(uint256) external view returns (address);
}
interface IPriceOracle {
    function startPremium() external view returns (uint256);
    function endValue() external view returns (uint256);
    function price5Letter() external view returns (uint256);
    function price3Letter() external view returns (uint256);
    function price4Letter() external view returns (uint256);
}
interface IEA {
    struct RegisterRequest { string name; address owner; uint256 duration; address resolver; bytes[] data; bool reverseRecord; }
    function prices() external view returns (address);
    function discounts(bytes32) external view returns (DiscountDetails memory);
    function discountedRegisterPrice(string calldata,uint256,bytes32) external view returns (uint256);
    function registerPrice(string calldata,uint256) external view returns (uint256);
    function discountedRegister(RegisterRequest calldata, bytes32, bytes calldata) external payable;
    function discountedRegistrants(address) external view returns (bool);
}
interface IURC {
    function prices() external view returns (address);
    function registerPrice(string calldata,uint256) external view returns (uint256);
}
interface IValidator {
    function root() external view returns (bytes32);
    function isValidDiscountRegistration(address,bytes calldata) external view returns (bool);
}
contract Ex384Test {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant BASE_REG = 0x03c4738Ee98aE44591e1A4A4F3CaB6641d95DD9a;
    address constant EA = 0xd3e6775Ed9B7dC12B205C8E608Dc3767B9e5eFdA;
    address constant URC = 0xa7d2607c6BD39Ae9521e514026CBB078405Ab322;
    address constant OLD_OR = 0x46114792Cc08Baf79006f25Ec9eE23AC64e119ca;
    address constant NEW_OR = 0x508CFE43aa84b8048cB6d39037cE0dc96d8aDc75;
    address constant CBID_OLD = 0x6E89d99643DB1223697C77A9F8B2Cb07E898e743;
    address constant HIST_CLAIMER = 0x115aBfDa6b101bDC813B90c2780952E89E185F54;
    bytes32 constant KEY = 0xf5f55dcafd77c74cf5ff621cd6531daacd008302c7462bf9e7cda1cf2df6ed42;
    bytes constant EA_VALIDATION_DATA = hex"00000000000000000000000000000000000000000000000000000000000000200000000000000000000000000000000000000000000000000000000000000009428c5e180df1eae8585811f8645e0eb9480ba00542133da6502113646975bd0584049be83705b973469e7d46308df75b2194a49a256a178c7d9ace2071757d4df4c55496d24835a2370214c6565f389f82b305b933b199e2bd919950ce3c1ce47ca3b23b2d7e7ba1ba1bb42f5f1a86a8f5e61a5b5d238eb4f85cf0d7b27622544502da8cf849e2a886c504f183d47b70a8a76bd88b2d6fa3b036fbabc30a25dafb9e8883536d0a165b5ade20dcb0c0991e2530ded2635f71e71aad1d88acdd36ef50acbd574bf6e1cbd12c818a66f727883918144c9fb4f73b8825737e2865b1470ff45bd4756b3a8b32d1c8200537364c665b4755feba0db975dab69ea0fbf3fcd6851226ea62db59b439754816ba50b1b35f25f82e8902713ed0929d0c7a50";
    event log_named_uint(string key, uint256 val);
    event log_named_bool(string key, bool val);

    function _fork() internal {
        vm.createSelectFork(vm.envOr("BASE_FORK_RPC", string("https://mainnet.base.org")));
    }
    function test_live_current_state_blocks_proof() public {
        _fork();
        uint256 ts = block.timestamp;
        emit log_named_uint("block_timestamp", ts);
        require(IBaseRegistrar(BASE_REG).controllers(EA), "EA no longer controller");
        require(IEA(EA).prices() == OLD_OR, "EA oracle changed");
        require(IURC(URC).prices() == NEW_OR, "URC oracle changed");
        require(IValidator(CBID_OLD).root() == 0x6e991f8bf610d9b4bf3f711184fb8fd32c459b2fdbf4a4b7082ff1c9d1771685, "root changed");
        bytes32 label = keccak256(bytes("cliche"));
        emit log_named_uint("cliche_expiry", IBaseRegistrar(BASE_REG).nameExpires(uint256(label)));
        emit log_named_bool("cliche_available", IBaseRegistrar(BASE_REG).isAvailable(uint256(label)));
        require(IBaseRegistrar(BASE_REG).isAvailable(uint256(label)), "cliche not available");
        uint256 eaPrice = IEA(EA).discountedRegisterPrice("cliche", 365 days, KEY);
        uint256 urcPrice = IURC(URC).registerPrice("cliche", 365 days);
        emit log_named_uint("cliche_ea_discounted_price", eaPrice);
        emit log_named_uint("cliche_urc_price", urcPrice);
        require(eaPrice == 0, "EA price not zero");
        require(urcPrice > 90 ether, "URC premium not material");
        bool histOk = IValidator(CBID_OLD).isValidDiscountRegistration(HIST_CLAIMER, EA_VALIDATION_DATA);
        emit log_named_bool("historical_proof_valid_now", histOk);
        require(!histOk, "historical proof unexpectedly valid");
        // proof-gated call fails from non-eligible attacker
        address attacker = address(0xA11CE);
        IEA.RegisterRequest memory req = IEA.RegisterRequest({
            name: "cliche", owner: attacker, duration: 365 days, resolver: address(0), data: new bytes[](0), reverseRecord: false
        });
        vm.prank(attacker);
        (bool ok,) = EA.call(abi.encodeWithSignature(
            "discountedRegister((string,address,uint256,address,bytes[],bool),bytes32,bytes)",
            req, KEY, EA_VALIDATION_DATA
        ));
        emit log_named_bool("attacker_with_old_proof_succeeds", ok);
        require(!ok, "old proof accepted");
    }
    function test_historical_proof_path() public {
        vm.createSelectFork(vm.envOr("BASE_FORK_RPC", string("https://mainnet.base.org")), 18_473_571);
        uint256 id = uint256(keccak256(bytes("jesse")));
        uint256 exp = IBaseRegistrar(BASE_REG).nameExpires(id);
        vm.warp(exp + 90 days + 1);
        require(IBaseRegistrar(BASE_REG).isAvailable(id), "jesse not available");
        require(IValidator(CBID_OLD).isValidDiscountRegistration(HIST_CLAIMER, EA_VALIDATION_DATA), "historical proof invalid");
        uint256 p = IEA(EA).discountedRegisterPrice("jesse", 365 days, KEY);
        emit log_named_uint("historical_ea_price", p);
        vm.deal(HIST_CLAIMER, p);
        IEA.RegisterRequest memory req = IEA.RegisterRequest({
            name: "jesse", owner: HIST_CLAIMER, duration: 365 days, resolver: address(0), data: new bytes[](0), reverseRecord: false
        });
        vm.prank(HIST_CLAIMER);
        IEA(EA).discountedRegister{value: p}(req, KEY, EA_VALIDATION_DATA);
        require(IBaseRegistrar(BASE_REG).ownerOf(id) == HIST_CLAIMER, "historical register failed");
        require(IEA(EA).discountedRegistrants(HIST_CLAIMER), "discount not recorded");
    }
}
