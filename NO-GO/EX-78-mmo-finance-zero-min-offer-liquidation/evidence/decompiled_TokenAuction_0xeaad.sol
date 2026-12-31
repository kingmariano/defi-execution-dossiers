// SPDX-License-Identifier: MIT
pragma solidity >=0.8.0;

/// @title            Decompiled Contract
/// @author           Jonathan Becker <jonathan@jbecker.dev>
/// @custom:version   heimdall-rs v0.9.2
///
/// @notice           This contract was decompiled using the heimdall-rs decompiler.
///                     It was generated directly by tracing the EVM opcodes from this contract.
///                     As a result, it may not compile or even be valid solidity code.
///                     Despite this, it should be obvious what each function does. Overall
///                     logic should have been preserved throughout decompiling.
///
/// @custom:github    You can find the open-source decompiler here:
///                       https://heimdall.rs

contract DecompiledContract {
    bytes32 store_b; // storage slot: 0x00
    uint8 store_a; // storage slot: 0x00
    address public unresolved_44c09b10; // storage slot: 0x01
    
    mapping(uint240 => bytes32) storage_map_d; // storage slot: 0x02
    mapping(address => uint256) public unresolved_bc3da535; // storage slot: 0x03
    
    event Event_1d89c063();
    event Event_a9e5fde2();
    event Event_f372aaff();
    
    /// @custom:selector    0x04d6a4ad
    /// @custom:signature   Unresolved_04d6a4ad(uint240 arg0, address arg1, uint256 arg2, uint256 arg3) public
    /// @param              arg0 ["uint240", "bytes30", "int240"]
    /// @param              arg1 ["address", "uint160", "bytes20", "int160"]
    /// @param              arg2 ["uint256", "bytes32", "int256"]
    /// @param              arg3 ["uint256", "bytes32", "int256"]
    function Unresolved_04d6a4ad(uint240 arg0, address arg1, uint256 arg2, uint256 arg3) public {
        require(store_a, "Reentrance not allowed");
        store_b = 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_b;
        require(unresolved_44c09b10.code.length);
        (bool success, bytes memory ret0) = address(unresolved_44c09b10).Unresolved_534ce5a1{ value: 0 }(var_g); // call
        require(success);
        require(ret0.length >= 0x20);
        require(var_e == 0, "Auction not allowed");
        require(unresolved_44c09b10.code.length);
        (bool success, bytes memory ret0) = address(unresolved_44c09b10).Unresolved_63d69e65(var_g); // staticcall
        require(success);
        require(ret0.length >= 0x60);
        uint240 var_b = var_g;
        require(address(var_f).code.length);
        (bool success, bytes memory ret0) = address(address(var_f)).Unresolved_6352211e(var_b); // staticcall
        require(success);
        require(ret0.length >= 0x20);
        require(0 > 0, "No valid offer found");
        var_g = storage_map_d[arg0].field_0.field_0;
        require(storage_map_d[arg0][storage_map_d[arg0].field_0.field_0], "No active offer found");
        var_g = storage_map_d[arg0].field_0.field_0;
        if (storage_map_d[arg0].field_1[storage_map_d[arg0].field_0.field_0].field_2) {
            if (type(uint256).max + storage_map_d[arg0].field_1[storage_map_d[arg0].field_0.field_0].field_2 == storage_map_d[arg0].field_1[storage_map_d[arg0].field_0.field_0]) {
                if (storage_map_d[arg0].field_2 && !storage_map_d[arg0][0]) {
                    storage_map_d[0][0] = 0;
                    uint256 var_g = type(uint256).max + storage_map_d[arg0].field_3[0].field_2;
                    uint256 var_g = type(uint256).max + storage_map_d[arg0].field_3[0].field_2;
                    storage_map_d[var_g].field_3[0][type(uint256).max + storage_map_d[var_g].field_3[0].field_2] = 0xffffffffffffffffffffffff0000000000000000000000000000000000000000 & storage_map_d[var_g].field_3[0][type(uint256).max + storage_map_d[var_g].field_3[0].field_2];
                    uint256 var_g = (type(uint256).max + storage_map_d[arg0].field_3[0x01].field_2) / 0x10;
                    if (0x10 * storage_map_d[arg0].field_3[0x01][(type(uint256).max + storage_map_d[arg0].field_3[0x01].field_2) / 0x10].field_2 >= 0x10) {
                        var_g = storage_map_d[arg0].field_0.field_0;
                        if (0 > storage_map_d[arg0][storage_map_d[arg0].field_0.field_0]) {
                            uint256 var_g = (type(uint256).max + storage_map_d[arg0].field_3[0].field_2) / 0x10 * 0x10;
                            var_g = storage_map_d[arg0].field_3[0][(type(uint256).max + storage_map_d[arg0].field_3[0].field_2) / 0x10 * 0x10].field_0;
                            uint256 var_g = 0x01 + (type(uint256).max + storage_map_d[arg0].field_3[0].field_2) / 0x10 * 0x10;
                            var_g = storage_map_d[arg0].field_3[0][0x01 + (type(uint256).max + storage_map_d[arg0].field_3[0].field_2) / 0x10 * 0x10].field_0;
                        } else {
                            var_g = storage_map_d[arg0].field_0.field_0;
                            storage_map_d[var_g][storage_map_d[var_g].field_0.field_0] = 0;
                            var_g = storage_map_d[arg0][storage_map_d[arg0].field_0.field_0].field_0.field_0;
                            storage_map_d[var_g][storage_map_d[var_g].field_0.field_0].field_1[storage_map_d[var_g][storage_map_d[var_g].field_0.field_0].field_0.field_0] = 0;
                            storage_map_d[arg0][storage_map_d[arg0].field_0.field_0].field_1[storage_map_d[arg0][storage_map_d[arg0].field_0.field_0].field_0.field_0].field_2 += type(uint256).max;
                            require(storage_map_d[arg0][storage_map_d[arg0].field_0.field_0].field_1[storage_map_d[arg0][storage_map_d[arg0].field_0.field_0].field_0.field_0] >= arg3, "Best offer too low");
                            if (address(var_e) != msg.sender) {
                                require(address(var_f) == msg.sender, "Not owner or token contract");
                                require(address(store_b / 0x0100).code.length);
                                (bool success, bytes memory ret0) = address(address(store_b / 0x0100)).Unresolved_0770a879(var_j); // staticcall
                                require(success);
                                require(ret0.length >= 0x20);
                                if (!var_e && (0 <= 0x03 && 0 <= 0x03)) {
                                    require(0 > 0x03, "Invalid protocol fee");
                                    require(0 > 0x03, "Invalid protocol fee");
                                }
                            } else {
                                var_j = storage_map_d[arg0][storage_map_d[arg0].field_0.field_0].field_1[storage_map_d[arg0][storage_map_d[arg0].field_0.field_0].field_0.field_0].field_0.field_0;
                                if (unresolved_44c09b10.code.length) {
                                    (bool success, bytes memory ret0) = address(unresolved_44c09b10).Unresolved_7b6889b7{ value: 0 }(arg0, address(var_e), var_j, 0x01, var_u); // call
                                    if (success && ret0.length >= 0x20) {
                                        require(var_e == 0, "Transfer not allowed");
                                        var_c = storage_map_d[arg0][storage_map_d[arg0].field_0.field_0].field_1[storage_map_d[arg0][storage_map_d[arg0].field_0.field_0].field_0.field_0].field_0.field_0;
                                        if (address(var_f).code.length) {
                                            (bool success, bytes memory ret0) = address(address(var_f)).Unresolved_42842e0e{ value: 0 }(address(var_e), var_c, arg0, 0x01); // call
                                        }
                                    }
                                }
                                revert();
                            }
                        }
                    }
                }
            } else {
                var_g = storage_map_d[arg0].field_3[0][type(uint256).max + storage_map_d[arg0].field_3[0].field_2].field_0;
                storage_map_d[arg0].field_3[0][type(uint256).max + storage_map_d[arg0].field_3[0].field_2].field_1[var_g] = storage_map_d[arg0].field_3[0][type(uint256).max + storage_map_d[arg0].field_3[0].field_2].field_1[var_g];
                if (storage_map_d[arg0].field_2 && !storage_map_d[arg0][0]) {
                    var_g = storage_map_d[arg0].field_0.field_0;
                    var_g = storage_map_d[arg0].field_0.field_0;
                    storage_map_d[var_g][storage_map_d[var_g].field_0.field_0] = storage_map_d[var_g][storage_map_d[var_g].field_0.field_0];
                    var_g = storage_map_d[arg0].field_3[0];
                    var_g = storage_map_d[arg0].field_3[0];
                    storage_map_d[var_g].field_3[0][storage_map_d[var_g].field_3[0]] = storage_map_d[var_g].field_3[0][storage_map_d[var_g].field_3[0]].field_0.field_0 | 0xffffffffffffffffffffffff0000000000000000000000000000000000000000 & storage_map_d[var_g].field_3[0][storage_map_d[var_g].field_3[0]];
                    uint256 var_g = storage_map_d[arg0].field_3[0x01] / 0x10;
                    if (0x10 * storage_map_d[arg0].field_3[0x01][storage_map_d[arg0].field_3[0x01] / 0x10].field_2 >= 0x10) {
                        var_g = storage_map_d[arg0].field_0.field_0;
                        uint256 var_g = storage_map_d[arg0].field_3[0] / 0x10 * 0x10;
                        var_g = storage_map_d[arg0].field_3[0][storage_map_d[arg0].field_3[0] / 0x10 * 0x10].field_0;
                        uint256 var_g = 0x01 + storage_map_d[arg0].field_3[0] / 0x10 * 0x10;
                        var_g = storage_map_d[arg0].field_3[0][0x01 + storage_map_d[arg0].field_3[0] / 0x10 * 0x10].field_0;
                    }
                }
            }
        }
    }
    
    /// @custom:selector    0x0bc5785c
    /// @custom:signature   Unresolved_0bc5785c(uint240 arg0) public view returns (uint256)
    /// @param              arg0 ["uint240", "bytes30", "int240"]
    function Unresolved_0bc5785c(uint240 arg0) public view returns (uint256) {
        return storage_map_d[arg0].field_2;
    }
    
    /// @custom:selector    0x18a99373
    /// @custom:signature   Unresolved_18a99373() public
    function Unresolved_18a99373() public {
        require(store_a, "Reentrance not allowed");
        store_b = 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_b;
        require(unresolved_bc3da535[msg.sender], "No outstanding refunds found");
        unresolved_bc3da535[msg.sender] = 0;
        payable(address(msg.sender)).transfer(unresolved_bc3da535[msg.sender]);
        require(success);
        emit Event_1d89c063(msg.sender, unresolved_bc3da535[msg.sender]);
        store_b = 0x01 | 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_b;
    }
    
    /// @custom:selector    0x3013ce29
    /// @custom:signature   Unresolved_3013ce29() public view returns (address)
    function Unresolved_3013ce29() public view returns (address) {
        return address(store_b / 0x0100);
    }
    
    /// @custom:selector    0x34827d08
    /// @custom:signature   Unresolved_34827d08(uint240 arg0) public
    /// @param              arg0 ["uint240", "bytes30", "int240"]
    function Unresolved_34827d08(uint240 arg0) public {
        require(store_a, "Reentrance not allowed");
        store_b = 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_b;
        require(storage_map_d[arg0][msg.sender], "No active offer found");
        if (storage_map_d[arg0].field_1[msg.sender].field_2) {
            if (type(uint256).max + storage_map_d[arg0].field_1[msg.sender].field_2 == storage_map_d[arg0].field_1[msg.sender]) {
                if (storage_map_d[arg0].field_2 && !storage_map_d[arg0][0]) {
                    storage_map_d[0][0] = 0;
                    uint256 var_a = type(uint256).max + storage_map_d[arg0].field_3[0].field_2;
                    uint256 var_a = type(uint256).max + storage_map_d[arg0].field_3[0].field_2;
                    storage_map_d[var_a].field_3[0][type(uint256).max + storage_map_d[var_a].field_3[0].field_2] = 0xffffffffffffffffffffffff0000000000000000000000000000000000000000 & storage_map_d[var_a].field_3[0][type(uint256).max + storage_map_d[var_a].field_3[0].field_2];
                    uint256 var_a = (type(uint256).max + storage_map_d[arg0].field_3[0x01].field_2) / 0x10;
                    if (0x10 * storage_map_d[arg0].field_3[0x01][(type(uint256).max + storage_map_d[arg0].field_3[0x01].field_2) / 0x10].field_2 >= 0x10) {
                        var_a = storage_map_d[arg0].field_0.field_0;
                        if (0 > storage_map_d[arg0][storage_map_d[arg0].field_0.field_0]) {
                            uint256 var_a = (type(uint256).max + storage_map_d[arg0].field_3[0].field_2) / 0x10 * 0x10;
                            var_a = storage_map_d[arg0].field_3[0][(type(uint256).max + storage_map_d[arg0].field_3[0].field_2) / 0x10 * 0x10].field_0;
                            uint256 var_a = 0x01 + (type(uint256).max + storage_map_d[arg0].field_3[0].field_2) / 0x10 * 0x10;
                            var_a = storage_map_d[arg0].field_3[0][0x01 + (type(uint256).max + storage_map_d[arg0].field_3[0].field_2) / 0x10 * 0x10].field_0;
                        } else {
                            storage_map_d[msg.sender][msg.sender] = 0;
                            storage_map_d[msg.sender][msg.sender].field_1[msg.sender] = 0;
                            storage_map_d[arg0][msg.sender].field_1[msg.sender].field_2 += type(uint256).max;
                            unresolved_bc3da535[msg.sender] += unresolved_bc3da535[msg.sender];
                            emit Event_f372aaff(msg.sender, msg.sender, unresolved_bc3da535[msg.sender]);
                            store_b = 0x01 | 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_b;
                            require(store_a, "Reentrance not allowed");
                            store_b = 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_b;
                            require(unresolved_bc3da535[msg.sender], "No outstanding refunds found");
                            unresolved_bc3da535[msg.sender] = 0;
                            payable(address(msg.sender)).transfer(unresolved_bc3da535[msg.sender]);
                            require(success);
                            emit Event_1d89c063(msg.sender, unresolved_bc3da535[msg.sender]);
                            store_b = 0x01 | 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_b;
                        }
                    }
                }
            } else {
                var_a = storage_map_d[arg0].field_3[0][type(uint256).max + storage_map_d[arg0].field_3[0].field_2].field_0;
                storage_map_d[arg0].field_3[0][type(uint256).max + storage_map_d[arg0].field_3[0].field_2].field_1[var_a] = storage_map_d[arg0].field_3[0][type(uint256).max + storage_map_d[arg0].field_3[0].field_2].field_1[var_a];
                if (storage_map_d[arg0].field_2 && !storage_map_d[arg0][0]) {
                    var_a = storage_map_d[arg0].field_0.field_0;
                    var_a = storage_map_d[arg0].field_0.field_0;
                    storage_map_d[var_a][storage_map_d[var_a].field_0.field_0] = storage_map_d[var_a][storage_map_d[var_a].field_0.field_0];
                    var_a = storage_map_d[arg0].field_3[0];
                    var_a = storage_map_d[arg0].field_3[0];
                    storage_map_d[var_a].field_3[0][storage_map_d[var_a].field_3[0]] = storage_map_d[var_a].field_3[0][storage_map_d[var_a].field_3[0]].field_0.field_0 | 0xffffffffffffffffffffffff0000000000000000000000000000000000000000 & storage_map_d[var_a].field_3[0][storage_map_d[var_a].field_3[0]];
                    uint256 var_a = storage_map_d[arg0].field_3[0x01] / 0x10;
                    if (0x10 * storage_map_d[arg0].field_3[0x01][storage_map_d[arg0].field_3[0x01] / 0x10].field_2 >= 0x10) {
                        var_a = storage_map_d[arg0].field_0.field_0;
                        uint256 var_a = storage_map_d[arg0].field_3[0] / 0x10 * 0x10;
                        var_a = storage_map_d[arg0].field_3[0][storage_map_d[arg0].field_3[0] / 0x10 * 0x10].field_0;
                        uint256 var_a = 0x01 + storage_map_d[arg0].field_3[0] / 0x10 * 0x10;
                        var_a = storage_map_d[arg0].field_3[0][0x01 + storage_map_d[arg0].field_3[0] / 0x10 * 0x10].field_0;
                    }
                }
            }
        }
    }
    
    /// @custom:selector    0x401c1d85
    /// @custom:signature   Unresolved_401c1d85(uint240 arg0, uint256 arg1) public view returns (bytes memory)
    /// @param              arg0 ["uint240", "bytes30", "int240"]
    /// @param              arg1 ["uint256", "bytes32", "int256"]
    function Unresolved_401c1d85(uint240 arg0, uint256 arg1) public view returns (bytes memory) {
        require(storage_map_d[arg0].field_2, "No valid offer");
        require(arg1 < storage_map_d[arg0].field_2, "Offer index out of range");
        return abi.encodePacked(storage_map_d[arg0].field_3[0][arg1][storage_map_d[arg0].field_3[0][arg1].field_0].field_0.field_0, storage_map_d[arg0].field_3[0][arg1][storage_map_d[arg0].field_3[0][arg1].field_0]);
    }
    
    /// @custom:selector    0x57064ccc
    /// @custom:signature   Unresolved_57064ccc(uint240 arg0, address arg1) public view returns (uint256)
    /// @param              arg0 ["uint240", "bytes30", "int240"]
    /// @param              arg1 ["address", "uint160", "bytes20", "int160"]
    function Unresolved_57064ccc(uint240 arg0, address arg1) public view returns (uint256) {
        return storage_map_d[arg0][arg1];
    }
    
    /// @custom:selector    0x705fbd08
    /// @custom:signature   Unresolved_705fbd08(uint240 arg0, uint256 arg1, uint256 arg2) public view returns (bytes memory)
    /// @param              arg0 ["uint240", "bytes30", "int240"]
    /// @param              arg1 ["uint256", "bytes32", "int256"]
    /// @param              arg2 ["uint256", "bytes32", "int256"]
    function Unresolved_705fbd08(uint240 arg0, uint256 arg1, uint256 arg2) public view returns (bytes memory) {
        if (0 >= 0x0a) {
            return ;
        }
    }
    
    /// @custom:selector    0x93ccb45f
    /// @custom:signature   Unresolved_93ccb45f(uint240 arg0) public payable
    /// @param              arg0 ["uint240", "bytes30", "int240"]
    function Unresolved_93ccb45f(uint240 arg0) public payable {
        require(store_a, "Reentrance not allowed");
        store_b = 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_b;
        require(msg.value, "No payment sent");
        require(unresolved_44c09b10.code.length);
        (bool success, bytes memory ret0) = address(unresolved_44c09b10).Unresolved_534ce5a1{ value: 0 }(arg0); // call
        require(success);
        require(ret0.length >= 0x20);
        require(var_e == 0, "Auction not allowed");
        if (storage_map_d[arg0][msg.sender]) {
            if (storage_map_d[arg0].field_2 && !storage_map_d[arg0][0]) {
                storage_map_d[arg0][msg.sender] += msg.value;
                if (!(0x10 * storage_map_d[arg0].field_2)) {
                    emit Event_a9e5fde2(arg0, msg.sender, storage_map_d[arg0] + msg.value);
                    store_b = 0x01 | 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_b;
                } else {
                    storage_map_d[arg0].field_3[0][storage_map_d[arg0].field_3[0]] = msg.sender | 0xffffffffffffffffffffffff0000000000000000000000000000000000000000 & storage_map_d[arg0].field_3[0][storage_map_d[arg0].field_3[0]];
                    if (0x10 * storage_map_d[arg0].field_3[0x01][storage_map_d[arg0].field_3[0x01] / 0x10].field_2 >= 0x10) {
                        emit Event_a9e5fde2(arg0, msg.sender, storage_map_d[arg0][storage_map_d[arg0].field_0.field_0] + msg.value);
                        store_b = 0x01 | 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_b;
                        if (storage_map_d[arg0][storage_map_d[arg0].field_0.field_0] + msg.value <= storage_map_d[arg0][storage_map_d[arg0].field_0.field_0]) {
                            emit Event_a9e5fde2(arg0, msg.sender, storage_map_d[arg0][storage_map_d[arg0].field_0.field_0] + msg.value);
                            store_b = 0x01 | 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_b;
                        }
                    } else {
                        if (storage_map_d[arg0].field_3[0x01][storage_map_d[arg0].field_3[0x01] / 0x10].field_0.field_0) {
                            storage_map_d[arg0].field_3[0x01][storage_map_d[arg0].field_3[0x01] / 0x10] = 0xffffffffffffffffffffffff0000000000000000000000000000000000000000 & storage_map_d[arg0].field_3[0x01][storage_map_d[arg0].field_3[0x01] / 0x10];
                        }
                        emit Event_a9e5fde2(arg0, msg.sender, storage_map_d[arg0].field_3[0x01][storage_map_d[arg0].field_3[0x01] / 0x10] + msg.value);
                        store_b = 0x01 | 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_b;
                    }
                }
            }
        } else {
            storage_map_d[arg0].field_1[msg.sender] = storage_map_d[arg0].field_1[msg.sender].field_2;
            storage_map_d[arg0].field_1[msg.sender].field_2 += 0x01;
        }
    }
    
    /// @custom:selector    0x9b427dcf
    /// @custom:signature   Unresolved_9b427dcf(uint240 arg0) public view returns (address)
    /// @param              arg0 ["uint240", "bytes30", "int240"]
    function Unresolved_9b427dcf(uint240 arg0) public view returns (address) {
        require(0 > 0, "No valid offer found");
        return storage_map_d[arg0].field_3[type(uint256).max][0].field_0.field_0;
    }
    
    /// @custom:selector    0xa62bdb03
    /// @custom:signature   Unresolved_a62bdb03(uint240 arg0) public view returns (uint256)
    /// @param              arg0 ["uint240", "bytes30", "int240"]
    function Unresolved_a62bdb03(uint240 arg0) public view returns (uint256) {
        require(storage_map_d[arg0][msg.sender], "No active offer");
        return storage_map_d[arg0].field_1[msg.sender];
    }
    
    /// @custom:selector    0xd644783c
    /// @custom:signature   Unresolved_d644783c(uint240 arg0) public
    /// @param              arg0 ["uint240", "bytes30", "int240"]
    function Unresolved_d644783c(uint240 arg0) public {
        require(store_a, "Reentrance not allowed");
        store_b = 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_b;
        require(storage_map_d[arg0][msg.sender], "No active offer found");
        if (storage_map_d[arg0].field_1[msg.sender].field_2) {
            if (type(uint256).max + storage_map_d[arg0].field_1[msg.sender].field_2 == storage_map_d[arg0].field_1[msg.sender]) {
                if (storage_map_d[arg0].field_2 && !storage_map_d[arg0][0]) {
                    storage_map_d[0][0] = 0;
                    if (!(0x10 * storage_map_d[arg0].field_2)) {
                        storage_map_d[msg.sender][msg.sender] = 0;
                        storage_map_d[msg.sender][msg.sender].field_1[msg.sender] = 0;
                        storage_map_d[arg0][msg.sender].field_1[msg.sender].field_2 += type(uint256).max;
                        unresolved_bc3da535[msg.sender] += unresolved_bc3da535[msg.sender];
                        emit Event_f372aaff(msg.sender, msg.sender, unresolved_bc3da535[msg.sender]);
                        store_b = 0x01 | 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_b;
                    } else {
                        uint256 var_a = type(uint256).max + storage_map_d[arg0].field_3[0].field_2;
                        uint256 var_a = type(uint256).max + storage_map_d[arg0].field_3[0].field_2;
                        storage_map_d[var_a].field_3[0][type(uint256).max + storage_map_d[var_a].field_3[0].field_2] = 0xffffffffffffffffffffffff0000000000000000000000000000000000000000 & storage_map_d[var_a].field_3[0][type(uint256).max + storage_map_d[var_a].field_3[0].field_2];
                        uint256 var_a = (type(uint256).max + storage_map_d[arg0].field_3[0x01].field_2) / 0x10;
                        if (0x10 * storage_map_d[arg0].field_3[0x01][(type(uint256).max + storage_map_d[arg0].field_3[0x01].field_2) / 0x10].field_2 >= 0x10) {
                            var_a = storage_map_d[arg0].field_0.field_0;
                            storage_map_d[msg.sender][msg.sender] = 0;
                            storage_map_d[msg.sender][msg.sender].field_1[msg.sender] = 0;
                            storage_map_d[arg0][msg.sender].field_1[msg.sender].field_2 += type(uint256).max;
                            unresolved_bc3da535[msg.sender] += unresolved_bc3da535[msg.sender];
                            emit Event_f372aaff(msg.sender, msg.sender, unresolved_bc3da535[msg.sender]);
                            store_b = 0x01 | 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_b;
                            if (0 > unresolved_bc3da535[msg.sender]) {
                                uint256 var_a = (type(uint256).max + storage_map_d[arg0].field_3[0].field_2) / 0x10 * 0x10;
                                var_a = storage_map_d[arg0].field_3[0][(type(uint256).max + storage_map_d[arg0].field_3[0].field_2) / 0x10 * 0x10].field_0;
                                uint256 var_a = 0x01 + (type(uint256).max + storage_map_d[arg0].field_3[0].field_2) / 0x10 * 0x10;
                                var_a = storage_map_d[arg0].field_3[0][0x01 + (type(uint256).max + storage_map_d[arg0].field_3[0].field_2) / 0x10 * 0x10].field_0;
                            } else {
                                storage_map_d[msg.sender][msg.sender] = 0;
                                storage_map_d[msg.sender][msg.sender].field_1[msg.sender] = 0;
                                storage_map_d[arg0][msg.sender].field_1[msg.sender].field_2 += type(uint256).max;
                                unresolved_bc3da535[msg.sender] += unresolved_bc3da535[msg.sender];
                                emit Event_f372aaff(msg.sender, msg.sender, unresolved_bc3da535[msg.sender]);
                                store_b = 0x01 | 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_b;
                            }
                        } else {
                            if (storage_map_d[arg0].field_3[0x01][(type(uint256).max + storage_map_d[arg0].field_3[0x01].field_2) / 0x10].field_0.field_0) {
                                uint256 var_a = (type(uint256).max + storage_map_d[arg0].field_3[0x01].field_2) / 0x10;
                                storage_map_d[var_a].field_3[0x01][(type(uint256).max + storage_map_d[var_a].field_3[0x01].field_2) / 0x10] = 0xffffffffffffffffffffffff0000000000000000000000000000000000000000 & storage_map_d[var_a].field_3[0x01][(type(uint256).max + storage_map_d[var_a].field_3[0x01].field_2) / 0x10];
                            }
                            storage_map_d[msg.sender][msg.sender] = 0;
                            storage_map_d[msg.sender][msg.sender].field_1[msg.sender] = 0;
                            storage_map_d[arg0][msg.sender].field_1[msg.sender].field_2 += type(uint256).max;
                            unresolved_bc3da535[msg.sender] += unresolved_bc3da535[msg.sender];
                            emit Event_f372aaff(msg.sender, msg.sender, unresolved_bc3da535[msg.sender]);
                            store_b = 0x01 | 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_b;
                        }
                    }
                }
            } else {
                var_a = storage_map_d[arg0].field_3[0][type(uint256).max + storage_map_d[arg0].field_3[0].field_2].field_0;
                storage_map_d[arg0].field_3[0][type(uint256).max + storage_map_d[arg0].field_3[0].field_2].field_1[var_a] = storage_map_d[arg0].field_3[0][type(uint256).max + storage_map_d[arg0].field_3[0].field_2].field_1[var_a];
                if (storage_map_d[arg0].field_2 && !storage_map_d[arg0][0]) {
                    var_a = storage_map_d[arg0].field_0.field_0;
                    var_a = storage_map_d[arg0].field_0.field_0;
                    storage_map_d[var_a][storage_map_d[var_a].field_0.field_0] = storage_map_d[var_a][storage_map_d[var_a].field_0.field_0];
                    var_a = storage_map_d[arg0].field_3[0];
                    var_a = storage_map_d[arg0].field_3[0];
                    storage_map_d[var_a].field_3[0][storage_map_d[var_a].field_3[0]] = storage_map_d[var_a].field_3[0][storage_map_d[var_a].field_3[0]].field_0.field_0 | 0xffffffffffffffffffffffff0000000000000000000000000000000000000000 & storage_map_d[var_a].field_3[0][storage_map_d[var_a].field_3[0]];
                    uint256 var_a = storage_map_d[arg0].field_3[0x01] / 0x10;
                    if (0x10 * storage_map_d[arg0].field_3[0x01][storage_map_d[arg0].field_3[0x01] / 0x10].field_2 >= 0x10) {
                        var_a = storage_map_d[arg0].field_0.field_0;
                        uint256 var_a = storage_map_d[arg0].field_3[0] / 0x10 * 0x10;
                        var_a = storage_map_d[arg0].field_3[0][storage_map_d[arg0].field_3[0] / 0x10 * 0x10].field_0;
                        uint256 var_a = 0x01 + storage_map_d[arg0].field_3[0] / 0x10 * 0x10;
                        var_a = storage_map_d[arg0].field_3[0][0x01 + storage_map_d[arg0].field_3[0] / 0x10 * 0x10].field_0;
                    }
                }
            }
        }
    }
    
    /// @custom:selector    0xe1015f08
    /// @custom:signature   Unresolved_e1015f08(uint240 arg0) public view returns (uint256)
    /// @param              arg0 ["uint240", "bytes30", "int240"]
    function Unresolved_e1015f08(uint240 arg0) public view returns (uint256) {
        return storage_map_d[arg0].field_2;
    }
    
    /// @custom:selector    0xf267f5d5
    /// @custom:signature   Unresolved_f267f5d5(uint240 arg0) public view returns (uint256)
    /// @param              arg0 ["uint240", "bytes30", "int240"]
    function Unresolved_f267f5d5(uint240 arg0) public view returns (uint256) {
        if (storage_map_d[arg0].field_2) {
            require(0 > 0, "No valid offer found");
            return storage_map_d[arg0].field_3[type(uint256).max][0][storage_map_d[arg0].field_3[type(uint256).max][0].field_0.field_0];
        } else {
            return 0;
        }
    }
}