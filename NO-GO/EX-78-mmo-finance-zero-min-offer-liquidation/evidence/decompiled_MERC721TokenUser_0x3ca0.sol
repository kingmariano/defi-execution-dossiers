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
    bool public constant unresolved_5f41b85d = 0xBool(true);
    uint256 public constant unresolved_612cd875 = 200000000000000000;
    uint256 public constant unresolved_85a1f682 = 50000;
    uint256 public constant unresolved_a8189fef = 500;
    uint256 public constant unresolved_cd9f132f = 10000;
    uint256 public constant unresolved_e55023e9 = 100000000000000000;
    uint256 public constant unresolved_eb353e0b = 800000000000000000;
    uint256 public constant unresolved_fcab1819 = 2;
    
    bytes32[] store_t; // storage slot: 0x00
    bytes store_g; // storage slot: 0x01
    uint8 store_k; // storage slot: 0x01
    address public unresolved_f3fdb15a; // storage slot: 0x02
    address public unresolved_4fb0ed3d; // storage slot: 0x03
    address public unresolved_44c09b10; // storage slot: 0x04
    address store_y; // storage slot: 0x04
    bytes public unresolved_9069195b; // storage slot: 0x05
    bytes public unresolved_803ab8d4; // storage slot: 0x06
    uint8 store_aj; // storage slot: 0x07
    bytes store_v; // storage slot: 0x08
    bytes32 store_i; // storage slot: 0x09
    bytes store_ae; // storage slot: 0x0a
    bytes32 store_j; // storage slot: 0x0b
    bytes32 store_ah; // storage slot: 0x0c
    bytes store_ab; // storage slot: 0x0d
    bytes store_ac; // storage slot: 0x0e
    bytes32 store_am; // storage slot: 0x0f
    uint256 public unresolved_0f06a972; // storage slot: 0x12
    uint72 store_w; // storage slot: 0x12
    uint240 public unresolved_b4d443b3; // storage slot: 0x1b
    address store_af; // storage slot: keccak256(memory[var_a:var_a + (0x28 + (var_a - var_a))])
    address store_al; // storage slot: keccak256(memory[var_e:var_e + (0x28 + (var_e - var_e))])
    
    mapping(uint240 => uint256) public unresolved_5553d7b6; // storage slot: 0x10
    mapping(uint256 => bytes32) storage_map_u; // storage slot: 0x11
    mapping(uint240 => bytes32) storage_map_o; // storage slot: 0x13
    mapping(uint240 => bytes) storage_map_r; // storage slot: 0x14
    mapping(uint240 => mapping(address => bytes)) storage_map_m; // storage slot: 0x15
    mapping(uint240 => bytes32) storage_map_p; // storage slot: 0x17
    mapping(uint240 => bytes32) storage_map_q; // storage slot: 0x18
    mapping(uint240 => bytes32) storage_map_e; // storage slot: 0x19
    mapping(uint240 => bytes) storage_map_s; // storage slot: 0x1a
    mapping(uint240 => bytes) storage_map_z; // storage slot: 0x1d
    mapping(uint240 => bytes) storage_map_aa; // storage slot: 0x1e
    mapping(bytes32 => uint8) storage_map_a; // storage slot: 0x1f
    mapping(uint240 => bytes) storage_map_b; // storage slot: 0x22
    mapping(uint240 => bytes) storage_map_c; // storage slot: 0x23
    mapping(address => bytes) storage_map_n; // storage slot: 0x24
    mapping(address => mapping(address => bytes32)) storage_map_d; // storage slot: 0x25
    
    event Event_17307eab();
    event Event_3d961c91();
    event Event_45b96fe4();
    event Event_66ed29ae();
    event Event_8c5be1e5();
    event Event_d47499ec();
    event Event_ddf252ad();
    
    /// @custom:selector    0x01ffc9a7
    /// @custom:signature   Unresolved_01ffc9a7(uint32 arg0) public view returns (bool)
    /// @param              arg0 ["uint32", "bytes4", "int32"]
    function Unresolved_01ffc9a7(uint32 arg0) public view returns (bool) {
        return storage_map_a[0xffffffff00000000000000000000000000000000000000000000000000000000 & arg0 & 0xffffffff00000000000000000000000000000000000000000000000000000000].field_0;
    }
    
    /// @custom:selector    0x081812fc
    /// @custom:signature   Unresolved_081812fc(uint256 arg0) public view returns (address)
    /// @param              arg0 ["uint256", "bytes32", "int256"]
    function Unresolved_081812fc(uint256 arg0) public view returns (address) {
        require(storage_map_b[arg0].field_0, "ERC721: approved query for nonexistent token");
        return storage_map_c[arg0].field_0.field_0;
    }
    
    /// @custom:selector    0x095ea7b3
    /// @custom:signature   Unresolved_095ea7b3(address arg0, uint256 arg1) public
    /// @param              arg0 ["address", "uint160", "bytes20", "int160"]
    /// @param              arg1 ["uint256", "bytes32", "int256"]
    function Unresolved_095ea7b3(address arg0, uint256 arg1) public {
        require(storage_map_b[arg1].field_0, "ERC721: owner query for nonexistent token");
        require(arg0 != storage_map_b[arg1].field_0.field_0, "ERC721: approval to current owner");
        if (msg.sender == storage_map_b[arg1].field_0.field_0) {
            require(msg.sender == storage_map_b[arg1].field_0.field_0, "ERC721: approve caller is not owner nor approved for all");
        } else {
            require(storage_map_d[storage_map_b[arg1].field_0.field_0][msg.sender].field_0, "ERC721: approve caller is not owner nor approved for all");
        }
        storage_map_c[arg1] = arg0 | 0xffffffffffffffffffffffff0000000000000000000000000000000000000000 & storage_map_c[arg1];
        emit Event_8c5be1e5(storage_map_c[arg1].field_0.field_0, arg0, arg1);
    }
    
    /// @custom:selector    0x0bc90ee0
    /// @custom:signature   Unresolved_0bc90ee0(uint240 arg0) public view returns (uint256)
    /// @param              arg0 ["uint240", "bytes30", "int240"]
    function Unresolved_0bc90ee0(uint240 arg0) public view returns (uint256) {
        return storage_map_e[arg0];
    }
    
    /// @custom:selector    0x0e752702
    /// @custom:signature   Unresolved_0e752702(uint256 arg0) public pure returns (uint256)
    /// @param              arg0 ["uint256", "bytes32", "int256"]
    function Unresolved_0e752702(uint256 arg0) public pure returns (uint256) {
        if (0x03 <= 0x11 && 0x0f <= 0x5e) {
            emit Event_45b96fe4(0x03, 0x0f, 0);
            if (0x03 <= 0x11) {
                uint256 var_d = var_d + (0x20 + (0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe0 & 0x1f + (0x05 + var_e)));
                if (0 >= var_e && (0 < var_e && (0x01 < var_e && (0x02 < var_e && (0x03 < var_e && 0x04 < var_e))))) {
                    if (!0x03) {
                        return 0;
                    } else {
                        require(0 < var_e, "\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0");
                    }
                }
                return 0;
            }
        }
    }
    
    /// @custom:selector    0x10cfe906
    /// @custom:signature   Unresolved_10cfe906() public view returns (address)
    function Unresolved_10cfe906() public view returns (address) {
        return address(store_g / 0x0100);
    }
    
    /// @custom:selector    0x11f633d5
    /// @custom:signature   Unresolved_11f633d5(uint240 arg0) public returns (uint256)
    /// @param              arg0 ["uint240", "bytes30", "int240"]
    function Unresolved_11f633d5(uint240 arg0) public returns (uint256) {
        var_d = storage_map_e[arg0];
        require(unresolved_f3fdb15a.code.length);
        (bool success, bytes memory ret0) = address(unresolved_f3fdb15a).Unresolved_15f24053(var_d); // staticcall
        require(success);
        require(ret0.length >= 0x20);
        return var_h;
    }
    
    /// @custom:selector    0x150b7a02
    /// @custom:signature   Unresolved_150b7a02(address arg0, address arg1, uint256 arg2, uint256 arg3) public pure returns (uint256)
    /// @param              arg0 ["address", "uint160", "bytes20", "int160"]
    /// @param              arg1 ["address", "uint160", "bytes20", "int160"]
    /// @param              arg2 ["uint256", "bytes32", "int256"]
    /// @param              arg3 ["uint256", "bytes32", "int256"]
    function Unresolved_150b7a02(address arg0, address arg1, uint256 arg2, uint256 arg3) public pure returns (uint256) {
        require(arg3 <= 0x0100000000);
        require(0x04 + arg3 + 0x20 <= 0x04 + (msg.data.length - 0x04));
        require(!(msg.data[0x04 + arg3] > 0x0100000000 | 0x20 + (0x04 + arg3) + msg.data[0x04 + arg3] > 0x04 + (msg.data.length - 0x04)));
        uint256 var_a = var_a + (0x20 + (0x1f + msg.data[0x04 + arg3]) / 0x20 * 0x20);
        require(address(this) == arg0, "Cannot accept token directly - use mint() or redeem()");
        return 0x150b7a0200000000000000000000000000000000000000000000000000000000;
    }
    
    /// @custom:selector    0x173b9904
    /// @custom:signature   Unresolved_173b9904() public view returns (uint256)
    function Unresolved_173b9904() public view returns (uint256) {
        return store_i;
    }
    
    /// @custom:selector    0x1b684a5e
    /// @custom:signature   Unresolved_1b684a5e() public view returns (uint256)
    function Unresolved_1b684a5e() public view returns (uint256) {
        return store_j;
    }
    
    /// @custom:selector    0x23b872dd
    /// @custom:signature   Unresolved_23b872dd(address arg0, address arg1, uint240 arg2) public
    /// @param              arg0 ["address", "uint160", "bytes20", "int160"]
    /// @param              arg1 ["address", "uint160", "bytes20", "int160"]
    /// @param              arg2 ["uint240", "bytes30", "int240"]
    function Unresolved_23b872dd(address arg0, address arg1, uint240 arg2) public {
        require(storage_map_b[arg2].field_0, "ERC721: operator query for nonexistent token");
        require(storage_map_b[arg2].field_0, "ERC721: owner query for nonexistent token");
        require(storage_map_b[arg2].field_0, "ERC721: approved query for nonexistent token");
        require(storage_map_c[arg2].field_0.field_0 != msg.sender, "ERC721: transfer caller is not owner nor approved");
        require(storage_map_d[storage_map_c[arg2].field_0.field_0][msg.sender].field_0, "ERC721: transfer caller is not owner nor approved");
        require(store_k, "re-entered");
        store_g = 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_g;
        require(arg2 <= 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff, "Invalid tokenId");
        require(unresolved_44c09b10.code.length);
        (bool success, bytes memory ret0) = address(unresolved_44c09b10).Unresolved_df83bb55{ value: 0 }(arg2); // call
        require(success);
        require(ret0.length >= 0x20);
        require(unresolved_44c09b10.code.length);
        (bool success, bytes memory ret0) = address(unresolved_44c09b10).Unresolved_7b6889b7{ value: 0 }(arg2); // call
        require(success);
        require(ret0.length >= 0x20);
        if (!var_n) {
            if (0x03 <= 0x03 && (0x03 == 0 && 0x02 <= 0x03)) {
                if (0x02 == 0) {
                    storage_map_m[arg2][arg0] = 0;
                    storage_map_m[arg2][arg1] = 0;
                    emit Event_66ed29ae(arg0, arg1, arg2, storage_map_m[arg2][arg1]);
                    if (0 >= var_n && (0 < var_n && (0x01 < var_n && (0x02 < var_n && (0x03 < var_n && 0x04 < var_n))))) {
                        if (!0) {
                            require(storage_map_b[arg2].field_0, "ERC721: owner query for nonexistent token");
                            require(storage_map_b[arg2].field_0.field_0 == arg0, "ERC721: transfer of token that is not own");
                            require(arg1, "ERC721: transfer to the zero address");
                            storage_map_c[arg2] = 0xffffffffffffffffffffffff0000000000000000000000000000000000000000 & storage_map_c[arg2];
                            uint256 var_e = 0x40 + var_e;
                            if (0x01 <= storage_map_n[arg0]) {
                                storage_map_n[arg0] -= 0x01;
                                storage_map_n[arg1] += 0x01;
                                storage_map_b[arg2] = arg1 | 0xffffffffffffffffffffffff0000000000000000000000000000000000000000 & storage_map_b[arg2];
                                emit Event_ddf252ad(arg0, arg1, arg2);
                                store_g = 0x01 | 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_g;
                            } else {
                                require(var_n, "\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0");
                            }
                        } else {
                            require(0 < var_n, "\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0");
                        }
                    }
                } else {
                    if (0x0a <= 0x11 && 0x59 <= 0x5e) {
                        emit Event_45b96fe4(0x0a, 0x59, 0);
                    }
                }
            }
        } else {
            if (0x03 <= 0x11 && 0x56 <= 0x5e) {
                emit Event_45b96fe4(0x03, 0x56, var_n);
            }
        }
    }
    
    /// @custom:selector    0x2608f818
    /// @custom:signature   Unresolved_2608f818(address arg0, uint256 arg1) public pure returns (uint256)
    /// @param              arg0 ["address", "uint160", "bytes20", "int160"]
    /// @param              arg1 ["uint256", "bytes32", "int256"]
    function Unresolved_2608f818(address arg0, uint256 arg1) public pure returns (uint256) {
        if (0x03 <= 0x11 && 0x0f <= 0x5e) {
            emit Event_45b96fe4(0x03, 0x0f, 0);
            if (0x03 <= 0x11) {
                uint256 var_d = var_d + (0x20 + (0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe0 & 0x1f + (0x05 + var_e)));
                if (0 >= var_e && (0 < var_e && (0x01 < var_e && (0x02 < var_e && (0x03 < var_e && 0x04 < var_e))))) {
                    if (!0x03) {
                        return 0;
                    } else {
                        require(0 < var_e, "\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0");
                    }
                }
                return 0;
            }
        }
    }
    
    /// @custom:selector    0x30dc5b5a
    /// @custom:signature   Unresolved_30dc5b5a(uint240 arg0) public returns (uint256)
    /// @param              arg0 ["uint240", "bytes30", "int240"]
    function Unresolved_30dc5b5a(uint240 arg0) public returns (uint256) {
        var_d = storage_map_e[arg0];
        require(unresolved_f3fdb15a.code.length);
        (bool success, bytes memory ret0) = address(unresolved_f3fdb15a).Unresolved_b8168816(var_d); // staticcall
        require(success);
        require(ret0.length >= 0x20);
        return var_i;
    }
    
    /// @custom:selector    0x33492859
    /// @custom:signature   Unresolved_33492859(address arg0, uint240 arg1) public
    /// @param              arg0 ["address", "uint160", "bytes20", "int160"]
    /// @param              arg1 ["uint240", "bytes30", "int240"]
    function Unresolved_33492859(address arg0, uint240 arg1) public {
        require(store_k, "re-entered");
        store_g = 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_g;
        require(store_k, "re-entered");
        store_g = 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_g;
        if (var_k != storage_map_o[arg1]) {
            require(unresolved_f3fdb15a.code.length);
            (bool success, bytes memory ret0) = address(unresolved_f3fdb15a).Unresolved_15f24053(var_n); // staticcall
            require(success);
            require(ret0.length < 0x20, "borrow rate is absurdly high");
        } else {
            if (0x02 <= 0x03 && (0x03 <= 0x03 && 0 <= 0x03)) {
                uint256 var_a = var_a + 0x20;
                if (0 <= 0x03) {
                    require(0 > 0x03, "exchangeRateStored: exchangeRateStoredInternal failed");
                    require(0 > 0x03, "exchangeRateStored: exchangeRateStoredInternal failed");
                }
            }
            revert("accrue interest failed");
        }
    }
    
    /// @custom:selector    0x38c4e18a
    /// @custom:signature   Unresolved_38c4e18a(uint240 arg0) public view returns (uint256)
    /// @param              arg0 ["uint240", "bytes30", "int240"]
    function Unresolved_38c4e18a(uint240 arg0) public view returns (uint256) {
        return storage_map_s[arg0];
    }
    
    /// @custom:selector    0x3b954128
    /// @custom:signature   Unresolved_3b954128(uint240 arg0) public view returns (uint256)
    /// @param              arg0 ["uint240", "bytes30", "int240"]
    function Unresolved_3b954128(uint240 arg0) public view returns (uint256) {
        return storage_map_p[arg0];
    }
    
    /// @custom:selector    0x3ce7d72c
    /// @custom:signature   Unresolved_3ce7d72c() public view returns (uint256)
    function Unresolved_3ce7d72c() public view returns (uint256) {
        return store_t;
    }
    
    /// @custom:selector    0x3d0baaf4
    /// @custom:signature   Unresolved_3d0baaf4(address arg0, uint240 arg1) public returns (uint256)
    /// @param              arg0 ["address", "uint160", "bytes20", "int160"]
    /// @param              arg1 ["uint240", "bytes30", "int240"]
    function Unresolved_3d0baaf4(address arg0, uint240 arg1) public returns (uint256) {
        require(store_k, "re-entered");
        store_g = 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_g;
        if (var_j != storage_map_o[arg1]) {
            require(unresolved_f3fdb15a.code.length);
            (bool success, bytes memory ret0) = address(unresolved_f3fdb15a).Unresolved_15f24053(var_m); // staticcall
            require(success);
            require(ret0.length >= 0x20);
            require(var_j <= 0x048c27395000, "borrow rate is absurdly high");
            if (0x03 <= 0x03) {
                require(0x03 == 0, "could not calculate block delta");
                if (0 <= 0x03 && (0 <= 0x03 && (0 <= 0x03 && (0x0a <= 0x11 && 0x06 <= 0x5e)))) {
                    emit Event_45b96fe4(0x0a, 0x06, 0);
                    require(0x0a > 0x11, "accrue interest failed");
                }
            }
        } else {
            if (storage_map_r[arg1] && (0x02 <= 0x03 && (storage_map_r[arg1].field_1 && (0 <= 0x03 && 0 <= 0x03)))) {
                store_g = 0x01 | 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_g;
                return 0 / storage_map_r[arg1].field_1;
            }
            revert("accrue interest failed");
        }
    }
    
    /// @custom:selector    0x3d82685d
    /// @custom:signature   Unresolved_3d82685d(uint240 arg0, address arg1, address arg2, uint240 arg3, uint256 arg4) public returns (uint256)
    /// @param              arg0 ["uint240", "bytes30", "int240"]
    /// @param              arg1 ["address", "uint160", "bytes20", "int160"]
    /// @param              arg2 ["address", "uint160", "bytes20", "int160"]
    /// @param              arg3 ["uint240", "bytes30", "int240"]
    /// @param              arg4 ["uint256", "bytes32", "int256"]
    function Unresolved_3d82685d(uint240 arg0, address arg1, address arg2, uint240 arg3, uint256 arg4) public returns (uint256) {
        require(store_k, "re-entered");
        store_g = 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_g;
        if (0x09 <= 0x11 && 0x23 <= 0x5e) {
            emit Event_45b96fe4(0x09, 0x23, 0);
            if (0x09 <= 0x11) {
                store_g = 0x01 | 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_g;
                return 0x09;
            }
        }
    }
    
    /// @custom:selector    0x42842e0e
    /// @custom:signature   Unresolved_42842e0e(address arg0, address arg1, uint240 arg2) public
    /// @param              arg0 ["address", "uint160", "bytes20", "int160"]
    /// @param              arg1 ["address", "uint160", "bytes20", "int160"]
    /// @param              arg2 ["uint240", "bytes30", "int240"]
    function Unresolved_42842e0e(address arg0, address arg1, uint240 arg2) public {
        uint256 var_a = 0x20 + var_a;
        require(storage_map_b[arg2].field_0, "ERC721: operator query for nonexistent token");
        require(storage_map_b[arg2].field_0, "ERC721: owner query for nonexistent token");
        require(storage_map_b[arg2].field_0, "ERC721: approved query for nonexistent token");
        require(storage_map_c[arg2].field_0.field_0 != msg.sender, "ERC721: transfer caller is not owner nor approved");
        require(storage_map_d[storage_map_c[arg2].field_0.field_0][msg.sender].field_0, "ERC721: transfer caller is not owner nor approved");
        require(store_k, "re-entered");
        store_g = 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_g;
        require(arg2 <= 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff, "Invalid tokenId");
        require(unresolved_44c09b10.code.length);
        (bool success, bytes memory ret0) = address(unresolved_44c09b10).Unresolved_df83bb55{ value: 0 }(arg2); // call
        require(success);
        require(ret0.length >= 0x20);
        require(unresolved_44c09b10.code.length);
        (bool success, bytes memory ret0) = address(unresolved_44c09b10).Unresolved_7b6889b7{ value: 0 }(arg2); // call
        require(success);
        require(ret0.length >= 0x20);
        if (!var_o) {
            if (0x03 <= 0x03 && (0x03 == 0 && 0x02 <= 0x03)) {
                if (0x02 == 0) {
                    storage_map_m[arg2][arg0] = 0;
                    storage_map_m[arg2][arg1] = 0;
                    emit Event_66ed29ae(arg0, arg1, arg2, storage_map_m[arg2][arg1]);
                    if (0 >= var_o && (0 < var_o && (0x01 < var_o && (0x02 < var_o && (0x03 < var_o && 0x04 < var_o))))) {
                        if (!0) {
                            require(storage_map_b[arg2].field_0, "ERC721: owner query for nonexistent token");
                            require(storage_map_b[arg2].field_0.field_0 == arg0, "ERC721: transfer of token that is not own");
                            require(arg1, "ERC721: transfer to the zero address");
                            storage_map_c[arg2] = 0xffffffffffffffffffffffff0000000000000000000000000000000000000000 & storage_map_c[arg2];
                            uint256 var_a = 0x40 + var_a;
                            if (0x01 <= storage_map_n[arg0]) {
                                storage_map_n[arg0] -= 0x01;
                                storage_map_n[arg1] += 0x01;
                                storage_map_b[arg2] = arg1 | 0xffffffffffffffffffffffff0000000000000000000000000000000000000000 & storage_map_b[arg2];
                                emit Event_ddf252ad(arg0, arg1, arg2);
                                store_g = 0x01 | 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_g;
                                if (0xc5d2460186f7233c927e7db2dcc703c0e500b653ca82273b7bfad8045d85a470 == arg1.codehash && 0xc5d2460186f7233c927e7db2dcc703c0e500b653ca82273b7bfad8045d85a470 != arg1.codehash) {
                                    (bool success, bytes memory ret0) = address(arg1).Unresolved_00000000{ value: 0 }(var_ai); // call
                                    if (ret0.length == 0) {
                                        if (success) {
                                            require(var_aj >= 0x20);
                                            require(0x150b7a0200000000000000000000000000000000000000000000000000000000 == (0xffffffff00000000000000000000000000000000000000000000000000000000 & 0), "ERC721: transfer to non ERC721Receiver implementer");
                                        } else {
                                            require(var_aj, "ERC721: transfer to non ERC721Receiver implementer");
                                        }
                                    } else {
                                        uint256 var_a = var_a + (ret0.length + 0x3f & 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe0);
                                        require(var_o, "ERC721: transfer to non ERC721Receiver implementer");
                                    }
                                }
                            } else {
                                require(var_o, "\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0");
                            }
                        } else {
                            require(0 < var_o, "\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0");
                        }
                    }
                } else {
                    if (0x0a <= 0x11 && 0x59 <= 0x5e) {
                        emit Event_45b96fe4(0x0a, 0x59, 0);
                    }
                }
            }
        } else {
            if (0x03 <= 0x11 && 0x56 <= 0x5e) {
                emit Event_45b96fe4(0x03, 0x56, var_o);
            }
        }
    }
    
    /// @custom:selector    0x449a52f8
    /// @custom:signature   Unresolved_449a52f8(address arg0, uint256 arg1) public
    /// @param              arg0 ["address", "uint160", "bytes20", "int160"]
    /// @param              arg1 ["uint256", "bytes32", "int256"]
    function Unresolved_449a52f8(address arg0, uint256 arg1) public {
        require(store_k, "re-entered");
        store_g = 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_g;
        if (storage_map_u[arg1].field_0) {
            var_d = storage_map_u[arg1].field_0.field_0;
            require(unresolved_44c09b10.code.length);
            (bool success, bytes memory ret0) = address(unresolved_44c09b10).Unresolved_e87a22aa{ value: 0 }(var_d); // call
            require(success);
            require(ret0.length >= 0x20);
            require(!var_h, "mint rejected by mTroller");
            if (var_h != storage_map_o[storage_map_u[arg1].field_0.field_0]) {
                require(unresolved_f3fdb15a.code.length);
                (bool success, bytes memory ret0) = address(unresolved_f3fdb15a).Unresolved_15f24053(var_p); // staticcall
                require(success);
                require(ret0.length >= 0x20);
                require(var_h <= 0x048c27395000, "borrow rate is absurdly high");
                require(0x03 > 0x03, "could not calculate block delta");
            } else {
                require(!0, "mint accrue interest failed");
                if (0 <= 0x03 && (0 <= 0x03 && var_ab <= 0x03)) {
                    require(var_ab == 0, "mint exchange rate failed");
                    if (address(store_g / 0x0100).code.length) {
                        (bool success, bytes memory ret0) = address(address(store_g / 0x0100)).Unresolved_42842e0e{ value: 0 }(msg.sender); // call
                        if (success && address(store_g / 0x0100).code.length) {
                            (bool success, bytes memory ret0) = address(address(store_g / 0x0100)).Unresolved_6352211e(arg1); // staticcall
                            if (success && ret0.length >= 0x20) {
                                require(address(var_h) == address(this), "Transfer in failed");
                                if (address(store_g / 0x0100).code.length) {
                                    (bool success, bytes memory ret0) = address(address(store_g / 0x0100)).Unresolved_095ea7b3{ value: 0 }(0); // call
                                }
                            }
                        }
                    }
                    revert();
                    revert("Amount must be oneUnit");
                }
            }
        } else {
            require(0xffffffffffffffffff > unresolved_0f06a972, "No more free markets available");
            unresolved_0f06a972 += 0x01;
            if (0x02 <= 0x02) {
                require(unresolved_44c09b10.code.length);
                (bool success, bytes memory ret0) = address(unresolved_44c09b10).Unresolved_fac3da10(0x02, store_w, address(this), var_ag); // staticcall
                require(success);
                require(ret0.length >= 0x20);
                unresolved_5553d7b6[uint240(var_h)] = arg1;
                storage_map_u[arg1] = uint240(var_h) | 0xffff000000000000000000000000000000000000000000000000000000000000 & storage_map_u[arg1];
                require(!storage_map_o[uint240(var_h)], "Market already initialized");
                storage_map_o[uint240(var_h)] = block.number;
                storage_map_r[uint240(var_h)] = 0x0de0b6b3a7640000;
                require(unresolved_44c09b10.code.length);
                (bool success, bytes memory ret0) = address(unresolved_44c09b10).Unresolved_e87a22aa{ value: 0 }(uint240(var_h), msg.sender, 0x0de0b6b3a7640000, var_ag); // call
                require(success);
                require(ret0.length >= 0x20);
            }
        }
    }
    
    /// @custom:selector    0x458f1022
    /// @custom:signature   Unresolved_458f1022(uint240 arg0) public view returns (uint256)
    /// @param              arg0 ["uint240", "bytes30", "int240"]
    function Unresolved_458f1022(uint240 arg0) public view returns (uint256) {
        if (0x02 <= 0x03 && (0x03 <= 0x03 && (0 <= 0x03 && (0 <= 0x03 && 0 <= 0x03)))) {
            return var_h;
        }
    }
    
    /// @custom:selector    0x48fb084f
    /// @custom:signature   Unresolved_48fb084f(uint256 arg0) public view returns (uint240)
    /// @param              arg0 ["uint256", "bytes32", "int256"]
    function Unresolved_48fb084f(uint256 arg0) public view returns (uint240) {
        return storage_map_u[arg0].field_0.field_0;
    }
    
    /// @custom:selector    0x48ffc37b
    /// @custom:signature   Unresolved_48ffc37b(uint240 arg0) public returns (bytes memory)
    /// @param              arg0 ["uint240", "bytes30", "int240"]
    function Unresolved_48ffc37b(uint240 arg0) public returns (bytes memory) {
        require(store_g, "re-entered");
        store_g = 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_g;
        require(store_y.code.length);
        (bool success, bytes memory ret0) = address(store_y).Unresolved_0583e1db{ value: 0 }(arg0); // call
        require(success);
        require(ret0.length >= 0x20);
        if (storage_map_z[arg0]) {
            if (block.number > storage_map_z[arg0]) {
                if (msg.sender == storage_map_aa[arg0].field_0) {
                    storage_map_z[arg0] = 0;
                    storage_map_aa[arg0] = 0xffffffffffffffffffffffff0000000000000000000000000000000000000000 & storage_map_aa[arg0];
                    require(store_y.code.length);
                    (bool success, bytes memory ret0) = address(store_y).Unresolved_fa1a7173(arg0); // staticcall
                    require(success);
                    require(ret0.length >= 0x20);
                    require(unresolved_4fb0ed3d.code.length);
                    (bool success, bytes memory ret0) = address(unresolved_4fb0ed3d).Unresolved_04d6a4ad{ value: 0 }(arg0); // call
                    require(success);
                    require(ret0.length >= 0x80);
                    require(storage_map_b[arg0].field_0, "ERC721: owner query for nonexistent token");
                    require(store_y.code.length);
                    (bool success, bytes memory ret0) = address(store_y).Unresolved_664305f0{ value: 0 }(arg0); // call
                    require(success);
                    require(ret0.length >= 0x20);
                    if (storage_map_b[arg0].field_0.field_0 != address(var_q)) {
                        if (0 <= 0x03 && (0 <= 0x03 && var_q <= 0x03)) {
                            if (var_q == 0) {
                                if (0 <= 0x0de0b6b3a7640000) {
                                    if (0 <= 0x03 && (0 <= 0x03 && var_q <= 0x03)) {
                                        require(var_q == 0, "exchange rate math error");
                                        if (var_q && var_al * var_q / var_q != var_al) {
                                            require(var_q, "\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0");
                                        }
                                    }
                                } else {
                                    require(var_q, "\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0");
                                }
                            } else {
                                if (var_q <= 0x03 && (0x0a <= 0x11 && 0x1f <= 0x5e)) {
                                    emit Event_45b96fe4(0x0a, 0x1f, var_q);
                                    if (0x0a <= 0x11) {
                                        require(storage_map_b[arg0].field_0, "ERC721: owner query for nonexistent token");
                                        require(address(var_q), "ERC721: transfer to the zero address");
                                        storage_map_c[arg0] = 0xffffffffffffffffffffffff0000000000000000000000000000000000000000 & storage_map_c[arg0];
                                        uint256 var_e = 0x40 + var_e;
                                        if (0x01 <= storage_map_n[storage_map_c[arg0].field_0.field_0]) {
                                            storage_map_n[storage_map_c[arg0].field_0.field_0] -= 0x01;
                                            storage_map_n[address(var_q)] += 0x01;
                                            storage_map_b[arg0] = address(var_q) | 0xffffffffffffffffffffffff0000000000000000000000000000000000000000 & storage_map_b[arg0];
                                            emit Event_ddf252ad(storage_map_b[arg0].field_0.field_0, address(var_q), arg0);
                                            var_aw = storage_map_b[arg0].field_0.field_0.field_0;
                                            require(store_y.code.length);
                                            (bool success, bytes memory ret0) = address(store_y).Unresolved_df83bb55{ value: 0 }(arg0, var_aw, var_q); // call
                                            require(success);
                                            require(ret0.length >= 0x20);
                                            require(!var_q, "could not exit collateral market");
                                            emit Event_d47499ec(storage_map_b[arg0].field_0.field_0, address(var_q), arg0, var_be, var_bf);
                                            require(unresolved_4fb0ed3d.code.length);
                                            (bool success, bytes memory ret0) = address(unresolved_4fb0ed3d).Unresolved_3013ce29(arg0); // staticcall
                                            require(success);
                                            require(ret0.length >= 0x20);
                                            require(address(var_q).code.length);
                                            (bool success, bytes memory ret0) = address(address(var_q)).Unresolved_b4d443b3(arg0); // staticcall
                                            require(success);
                                            require(ret0.length >= 0x20);
                                            store_g = 0x01 | 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_g;
                                            return abi.encodePacked(0, uint240(var_q), var_be, var_bf);
                                        } else {
                                            require(var_q, "\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0");
                                        }
                                        revert("ERC721: transfer of token that is not own");
                                    }
                                }
                            }
                        }
                    } else {
                        if (0x06 <= 0x11 && 0x21 <= 0x5e) {
                            emit Event_45b96fe4(0x06, 0x21, 0);
                        }
                    }
                }
            } else {
                if (0x01 <= 0x11 && 0x1a <= 0x5e) {
                    emit Event_45b96fe4(0x01, 0x1a, 0);
                    if (0x01 <= 0x11) {
                        store_g = 0x01 | 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_g;
                        return abi.encodePacked(0x01, 0, 0, 0);
                    }
                }
            }
        }
    }
    
    /// @custom:selector    0x544c4f91
    /// @custom:signature   Unresolved_544c4f91() public view returns (uint256)
    function Unresolved_544c4f91() public view returns (uint256) {
        return store_ac;
    }
    
    /// @custom:selector    0x5a874303
    /// @custom:signature   Unresolved_5a874303(uint240 arg0) public view returns (uint256)
    /// @param              arg0 ["uint240", "bytes30", "int240"]
    function Unresolved_5a874303(uint240 arg0) public view returns (uint256) {
        return storage_map_q[arg0];
    }
    
    /// @custom:selector    0x6352211e
    /// @custom:signature   Unresolved_6352211e(uint256 arg0) public view returns (address)
    /// @param              arg0 ["uint256", "bytes32", "int256"]
    function Unresolved_6352211e(uint256 arg0) public view returns (address) {
        require(storage_map_b[arg0].field_0, "ERC721: owner query for nonexistent token");
        return storage_map_b[arg0].field_0.field_0;
    }
    
    /// @custom:selector    0x646fb1b4
    /// @custom:signature   Unresolved_646fb1b4(address arg0, uint240 arg1) public view returns (bytes memory)
    /// @param              arg0 ["address", "uint160", "bytes20", "int160"]
    /// @param              arg1 ["uint240", "bytes30", "int240"]
    function Unresolved_646fb1b4(address arg0, uint240 arg1) public view returns (bytes memory) {
        if (storage_map_r[arg1] && (0x02 <= 0x03 && (0x01 <= 0x03 && 0 <= 0x03))) {
            if (0 <= 0x03) {
                return abi.encodePacked(0, storage_map_s[arg1], 0, store_v);
            }
            return abi.encodePacked(0x0a, 0, 0, 0);
        }
    }
    
    /// @custom:selector    0x6752e702
    /// @custom:signature   Unresolved_6752e702() public view returns (uint256)
    function Unresolved_6752e702() public view returns (uint256) {
        return store_ae;
    }
    
    /// @custom:selector    0x6c341603
    /// @custom:signature   Unresolved_6c341603(address arg0, uint256 arg1, uint240 arg2) public pure returns (uint256)
    /// @param              arg0 ["address", "uint160", "bytes20", "int160"]
    /// @param              arg1 ["uint256", "bytes32", "int256"]
    /// @param              arg2 ["uint240", "bytes30", "int240"]
    function Unresolved_6c341603(address arg0, uint256 arg1, uint240 arg2) public pure returns (uint256) {
        if (0x03 <= 0x11 && 0x0f <= 0x5e) {
            emit Event_45b96fe4(0x03, 0x0f, 0);
            if (0x03 <= 0x11) {
                uint256 var_d = var_d + (0x20 + (0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe0 & 0x1f + (0x05 + var_e)));
                if (0 >= var_e && (0 < var_e && (0x01 < var_e && (0x02 < var_e && (0x03 < var_e && 0x04 < var_e))))) {
                    if (!0x03) {
                        return 0;
                    } else {
                        require(0 < var_e, "\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0");
                    }
                }
                return 0;
            }
        }
    }
    
    /// @custom:selector    0x6e9960c3
    /// @custom:signature   Unresolved_6e9960c3() public view returns (address)
    function Unresolved_6e9960c3() public view returns (address) {
        return store_af;
    }
    
    /// @custom:selector    0x70a08231
    /// @custom:signature   Unresolved_70a08231(address arg0) public view returns (uint256)
    /// @param              arg0 ["address", "uint160", "bytes20", "int160"]
    function Unresolved_70a08231(address arg0) public view returns (uint256) {
        require(arg0, "ERC721: balance query for the zero address");
        return storage_map_n[arg0];
    }
    
    /// @custom:selector    0x898c9f08
    /// @custom:signature   Unresolved_898c9f08() public view returns (uint256)
    function Unresolved_898c9f08() public view returns (uint256) {
        return store_ah;
    }
    
    /// @custom:selector    0x9d091b3e
    /// @custom:signature   Unresolved_9d091b3e() public view returns (bool)
    function Unresolved_9d091b3e() public view returns (bool) {
        return store_aj;
    }
    
    /// @custom:selector    0xa0712d68
    /// @custom:signature   Unresolved_a0712d68(uint256 arg0) public
    /// @param              arg0 ["uint256", "bytes32", "int256"]
    function Unresolved_a0712d68(uint256 arg0) public {
        require(store_g, "re-entered");
        store_g = 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_g;
        if (storage_map_u[arg0].field_0) {
            var_d = storage_map_u[arg0].field_0.field_0;
            require(store_y.code.length);
            (bool success, bytes memory ret0) = address(store_y).Unresolved_e87a22aa{ value: 0 }(var_d); // call
            require(success);
            require(ret0.length >= 0x20);
            require(!var_h, "mint rejected by mTroller");
            if (var_h != storage_map_o[storage_map_u[arg0].field_0.field_0]) {
                require(unresolved_f3fdb15a.code.length);
                (bool success, bytes memory ret0) = address(unresolved_f3fdb15a).Unresolved_15f24053(var_p); // staticcall
                require(success);
                require(ret0.length >= 0x20);
                require(var_h <= 0x048c27395000, "borrow rate is absurdly high");
                require(0x03 > 0x03, "could not calculate block delta");
            } else {
                require(!0, "mint accrue interest failed");
                if (0 <= 0x03 && (0 <= 0x03 && var_ab <= 0x03)) {
                    require(var_ab == 0, "mint exchange rate failed");
                    if (address(store_g / 0x0100).code.length) {
                        (bool success, bytes memory ret0) = address(address(store_g / 0x0100)).Unresolved_42842e0e{ value: 0 }(msg.sender); // call
                        if (success && address(store_g / 0x0100).code.length) {
                            (bool success, bytes memory ret0) = address(address(store_g / 0x0100)).Unresolved_6352211e(arg0); // staticcall
                            if (success && ret0.length >= 0x20) {
                                require(address(var_h) == address(this), "Transfer in failed");
                                if (address(store_g / 0x0100).code.length) {
                                    (bool success, bytes memory ret0) = address(address(store_g / 0x0100)).Unresolved_095ea7b3{ value: 0 }(0); // call
                                }
                            }
                        }
                    }
                    revert();
                    revert("Amount must be oneUnit");
                }
            }
        } else {
            require(0xffffffffffffffffff > unresolved_0f06a972, "No more free markets available");
            unresolved_0f06a972 += 0x01;
            if (0x02 <= 0x02) {
                require(store_y.code.length);
                (bool success, bytes memory ret0) = address(store_y).Unresolved_fac3da10(0x02, store_w, address(this), var_ag); // staticcall
                require(success);
                require(ret0.length >= 0x20);
                unresolved_5553d7b6[uint240(var_h)] = arg0;
                storage_map_u[arg0] = uint240(var_h) | 0xffff000000000000000000000000000000000000000000000000000000000000 & storage_map_u[arg0];
                require(!storage_map_o[uint240(var_h)], "Market already initialized");
                storage_map_o[uint240(var_h)] = block.number;
                storage_map_r[uint240(var_h)] = 0x0de0b6b3a7640000;
                require(store_y.code.length);
                (bool success, bytes memory ret0) = address(store_y).Unresolved_e87a22aa{ value: 0 }(uint240(var_h), msg.sender, 0x0de0b6b3a7640000, var_ag); // call
                require(success);
                require(ret0.length >= 0x20);
            }
        }
    }
    
    /// @custom:selector    0xa22cb465
    /// @custom:signature   Unresolved_a22cb465(address arg0, uint256 arg1) public
    /// @param              arg0 ["address", "uint160", "bytes20", "int160"]
    /// @param              arg1 ["uint256", "bytes32", "int256"]
    function Unresolved_a22cb465(address arg0, uint256 arg1) public {
        require(arg0 != msg.sender, "ERC721: approve to caller");
        storage_map_d[msg.sender][arg0] = arg1 | 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & storage_map_d[msg.sender][arg0];
        emit Event_17307eab(msg.sender, arg0, arg1);
    }
    
    /// @custom:selector    0xa2ff9eb8
    /// @custom:signature   Unresolved_a2ff9eb8(address arg0, uint240 arg1) public view returns (uint256)
    /// @param              arg0 ["address", "uint160", "bytes20", "int160"]
    /// @param              arg1 ["uint240", "bytes30", "int240"]
    function Unresolved_a2ff9eb8(address arg0, uint240 arg1) public view returns (uint256) {
        return storage_map_m[arg1][arg0];
    }
    
    /// @custom:selector    0xab579348
    /// @custom:signature   Unresolved_ab579348(uint240 arg0) public view returns (address)
    /// @param              arg0 ["uint240", "bytes30", "int240"]
    function Unresolved_ab579348(uint240 arg0) public view returns (address) {
        return storage_map_aa[arg0].field_0.field_0;
    }
    
    /// @custom:selector    0xada56b2c
    /// @custom:signature   Unresolved_ada56b2c(uint240 arg0) public returns (uint256)
    /// @param              arg0 ["uint240", "bytes30", "int240"]
    function Unresolved_ada56b2c(uint240 arg0) public returns (uint256) {
        require(store_g, "re-entered");
        store_g = 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_g;
        if (var_j != storage_map_o[arg0]) {
            require(unresolved_f3fdb15a.code.length);
            (bool success, bytes memory ret0) = address(unresolved_f3fdb15a).Unresolved_15f24053(var_m); // staticcall
            require(success);
            require(ret0.length < 0x20, "borrow rate is absurdly high");
        } else {
            if (0x02 <= 0x03 && (0x03 <= 0x03 && (0 <= 0x03 && (0 <= 0x03 && 0 <= 0x03)))) {
                store_g = 0x01 | 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_g;
                return var_j;
            }
            revert("accrue interest failed");
        }
    }
    
    /// @custom:selector    0xb5e90159
    /// @custom:signature   Unresolved_b5e90159(uint240 arg0) public returns (uint256)
    /// @param              arg0 ["uint240", "bytes30", "int240"]
    function Unresolved_b5e90159(uint240 arg0) public returns (uint256) {
        require(store_g, "re-entered");
        store_g = 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_g;
        if (var_j != storage_map_o[arg0]) {
            require(unresolved_f3fdb15a.code.length);
            (bool success, bytes memory ret0) = address(unresolved_f3fdb15a).Unresolved_15f24053(var_m); // staticcall
            require(success);
            require(ret0.length >= 0x20);
            require(var_j <= 0x048c27395000, "borrow rate is absurdly high");
            if (0x03 <= 0x03) {
                require(0x03 == 0, "could not calculate block delta");
                if (0 <= 0x03 && (0 <= 0x03 && (0 <= 0x03 && (0x0a <= 0x11 && 0x06 <= 0x5e)))) {
                    emit Event_45b96fe4(0x0a, 0x06, 0);
                    if (0x0a <= 0x11) {
                        require(0x0a == 0, "accrue interest failed");
                        store_g = 0x01 | 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_g;
                        return storage_map_q[arg0];
                    }
                }
            }
        } else {
            store_g = 0x01 | 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_g;
            var_k = storage_map_q[arg0];
            return var_k;
        }
    }
    
    /// @custom:selector    0xb88d4fde
    /// @custom:signature   Unresolved_b88d4fde(address arg0, address arg1, uint240 arg2, uint256 arg3) public
    /// @param              arg0 ["address", "uint160", "bytes20", "int160"]
    /// @param              arg1 ["address", "uint160", "bytes20", "int160"]
    /// @param              arg2 ["uint240", "bytes30", "int240"]
    /// @param              arg3 ["uint256", "bytes32", "int256"]
    function Unresolved_b88d4fde(address arg0, address arg1, uint240 arg2, uint256 arg3) public {
        require(arg3 <= 0x0100000000);
        require(0x04 + arg3 + 0x20 <= 0x04 + (msg.data.length - 0x04));
        require(!(msg.data[0x04 + arg3] > 0x0100000000 | 0x20 + (0x04 + arg3) + msg.data[0x04 + arg3] > 0x04 + (msg.data.length - 0x04)));
        uint256 var_a = var_a + (0x20 + (0x1f + msg.data[0x04 + arg3]) / 0x20 * 0x20);
        uint256 var_b = msg.data[0x04 + arg3];
        uint256 var_c = msg.data[0x20 + (0x04 + arg3):0x20 + (0x04 + arg3) + msg.data[0x04 + arg3]];
        require(storage_map_b[arg2].field_0, "ERC721: operator query for nonexistent token");
        require(storage_map_b[arg2].field_0, "ERC721: owner query for nonexistent token");
        require(storage_map_b[arg2].field_0, "ERC721: approved query for nonexistent token");
        require(storage_map_c[arg2].field_0.field_0 != msg.sender, "ERC721: transfer caller is not owner nor approved");
        require(storage_map_d[storage_map_c[arg2].field_0.field_0][msg.sender].field_0, "ERC721: transfer caller is not owner nor approved");
        require(store_g, "re-entered");
        store_g = 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_g;
        require(arg2 <= 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff, "Invalid tokenId");
        require(store_y.code.length);
        (bool success, bytes memory ret0) = address(store_y).Unresolved_df83bb55{ value: 0 }(arg2); // call
        require(success);
        require(ret0.length >= 0x20);
        require(store_y.code.length);
        (bool success, bytes memory ret0) = address(store_y).Unresolved_7b6889b7{ value: 0 }(arg2); // call
        require(success);
        require(ret0.length >= 0x20);
        if (!var_p) {
            if (0x03 <= 0x03 && (0x03 == 0 && 0x02 <= 0x03)) {
                if (0x02 == 0) {
                    storage_map_m[arg2][arg0] = 0;
                    storage_map_m[arg2][arg1] = 0;
                    emit Event_66ed29ae(arg0, arg1, arg2, storage_map_m[arg2][arg1]);
                    if (0 >= var_p && (0 < var_p && (0x01 < var_p && (0x02 < var_p && (0x03 < var_p && 0x04 < var_p))))) {
                        if (!0) {
                            require(storage_map_b[arg2].field_0, "ERC721: owner query for nonexistent token");
                            require(storage_map_b[arg2].field_0.field_0 == arg0, "ERC721: transfer of token that is not own");
                            require(arg1, "ERC721: transfer to the zero address");
                            storage_map_c[arg2] = 0xffffffffffffffffffffffff0000000000000000000000000000000000000000 & storage_map_c[arg2];
                            uint256 var_a = 0x40 + var_a;
                            if (0x01 <= storage_map_n[arg0]) {
                                storage_map_n[arg0] -= 0x01;
                                storage_map_n[arg1] += 0x01;
                                storage_map_b[arg2] = arg1 | 0xffffffffffffffffffffffff0000000000000000000000000000000000000000 & storage_map_b[arg2];
                                emit Event_ddf252ad(arg0, arg1, arg2);
                                store_g = 0x01 | 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_g;
                                if (0xc5d2460186f7233c927e7db2dcc703c0e500b653ca82273b7bfad8045d85a470 == arg1.codehash && 0xc5d2460186f7233c927e7db2dcc703c0e500b653ca82273b7bfad8045d85a470 != arg1.codehash) {
                                    (bool success, bytes memory ret0) = address(arg1).Unresolved_00000000{ value: 0 }(var_aj); // call
                                    if (ret0.length == 0) {
                                        if (success) {
                                            require(var_ak >= 0x20);
                                            require(0x150b7a0200000000000000000000000000000000000000000000000000000000 == (0xffffffff00000000000000000000000000000000000000000000000000000000 & var_b), "ERC721: transfer to non ERC721Receiver implementer");
                                        } else {
                                            require(var_ak, "ERC721: transfer to non ERC721Receiver implementer");
                                        }
                                    } else {
                                        uint256 var_a = var_a + (ret0.length + 0x3f & 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe0);
                                        require(var_p, "ERC721: transfer to non ERC721Receiver implementer");
                                    }
                                }
                            } else {
                                require(var_p, "\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0");
                            }
                        } else {
                            require(0 < var_p, "\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0");
                        }
                    }
                } else {
                    if (0x0a <= 0x11 && 0x59 <= 0x5e) {
                        emit Event_45b96fe4(0x0a, 0x59, 0);
                    }
                }
            }
        } else {
            if (0x03 <= 0x11 && 0x56 <= 0x5e) {
                emit Event_45b96fe4(0x03, 0x56, var_p);
            }
        }
    }
    
    /// @custom:selector    0xb96f3162
    /// @custom:signature   Unresolved_b96f3162(uint240 arg0) public view returns (uint256)
    /// @param              arg0 ["uint240", "bytes30", "int240"]
    function Unresolved_b96f3162(uint240 arg0) public view returns (uint256) {
        return storage_map_o[arg0];
    }
    
    /// @custom:selector    0xc4665449
    /// @custom:signature   Unresolved_c4665449(uint256 arg0) public view returns (uint32)
    /// @param              arg0 ["uint256", "bytes32", "int256"]
    function Unresolved_c4665449(uint256 arg0) public view returns (uint32) {
        if (arg0 < store_t) {
            return store_t[arg0 / 0x08] / 0x0100 ** (0x04 * (arg0 % 0x08)) << 0xe0 & 0xffffffff00000000000000000000000000000000000000000000000000000000;
        }
    }
    
    /// @custom:selector    0xc63a651a
    /// @custom:signature   Unresolved_c63a651a(uint240 arg0) public returns (uint256)
    /// @param              arg0 ["uint240", "bytes30", "int240"]
    function Unresolved_c63a651a(uint240 arg0) public returns (uint256) {
        require(store_g, "re-entered");
        store_g = 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_g;
        require(store_y.code.length);
        (bool success, bytes memory ret0) = address(store_y).Unresolved_0583e1db{ value: 0 }(arg0); // call
        require(success);
        require(ret0.length >= 0x20);
        if (storage_map_z[arg0]) {
            if (msg.sender != store_al) {
                if (0x01 <= 0x11 && 0x1a <= 0x5e) {
                    emit Event_45b96fe4(0x01, 0x1a, 0);
                    if (0x01 <= 0x11) {
                        store_g = 0x01 | 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_g;
                        return 0x01;
                    }
                }
            } else {
                storage_map_z[arg0] = store_j + block.number;
                emit Event_3d961c91(arg0, storage_map_z[arg0]);
                store_g = 0x01 | 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_g;
                return 0;
            }
        } else {
            storage_map_z[arg0] = block.number + store_j;
            storage_map_aa[arg0] = msg.sender | 0xffffffffffffffffffffffff0000000000000000000000000000000000000000 & storage_map_aa[arg0];
            emit Event_3d961c91(arg0, storage_map_z[arg0]);
            store_g = 0x01 | 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_g;
            return 0;
        }
    }
    
    /// @custom:selector    0xcd9a1070
    /// @custom:signature   Unresolved_cd9a1070(uint240 arg0) public returns (uint256)
    /// @param              arg0 ["uint240", "bytes30", "int240"]
    function Unresolved_cd9a1070(uint240 arg0) public returns (uint256) {
        if (var_j != storage_map_o[arg0]) {
            require(unresolved_f3fdb15a.code.length);
            (bool success, bytes memory ret0) = address(unresolved_f3fdb15a).Unresolved_15f24053(var_m); // staticcall
            require(success);
            require(ret0.length >= 0x20);
            require(var_j <= 0x048c27395000, "borrow rate is absurdly high");
            if (0x03 <= 0x03) {
                require(0x03 == 0, "could not calculate block delta");
                if (0 <= 0x03 && (0 <= 0x03 && (0 <= 0x03 && (0x0a <= 0x11 && 0x06 <= 0x5e)))) {
                    emit Event_45b96fe4(0x0a, 0x06, 0);
                    if (0x0a <= 0x11) {
                        return 0x0a;
                    }
                }
            }
        } else {
            return 0;
        }
    }
    
    /// @custom:selector    0xd313d52a
    /// @custom:signature   Unresolved_d313d52a() public view returns (uint256)
    function Unresolved_d313d52a() public view returns (uint256) {
        return store_am;
    }
    
    /// @custom:selector    0xd323cd34
    /// @custom:signature   Unresolved_d323cd34(uint240 arg0) public view returns (uint256)
    /// @param              arg0 ["uint240", "bytes30", "int240"]
    function Unresolved_d323cd34(uint240 arg0) public view returns (uint256) {
        return storage_map_p[arg0];
    }
    
    /// @custom:selector    0xd46e761c
    /// @custom:signature   Unresolved_d46e761c(uint240 arg0) public view returns (uint256)
    /// @param              arg0 ["uint240", "bytes30", "int240"]
    function Unresolved_d46e761c(uint240 arg0) public view returns (uint256) {
        return storage_map_r[arg0];
    }
    
    /// @custom:selector    0xe2bbb247
    /// @custom:signature   Unresolved_e2bbb247() public view returns (uint256)
    function Unresolved_e2bbb247() public view returns (uint256) {
        return store_ab;
    }
    
    /// @custom:selector    0xe48695fa
    /// @custom:signature   Unresolved_e48695fa(address arg0, uint240 arg1) public view returns (uint256)
    /// @param              arg0 ["address", "uint160", "bytes20", "int160"]
    /// @param              arg1 ["uint240", "bytes30", "int240"]
    function Unresolved_e48695fa(address arg0, uint240 arg1) public view returns (uint256) {
        if (storage_map_r[arg1] && (0x02 <= 0x03 && (storage_map_r[arg1].field_1 && (0 <= 0x03 && 0 <= 0x03)))) {
            return 0 / storage_map_r[arg1].field_1;
        }
    }
    
    /// @custom:selector    0xe985e9c5
    /// @custom:signature   Unresolved_e985e9c5(address arg0, address arg1) public view returns (bool)
    /// @param              arg0 ["address", "uint160", "bytes20", "int160"]
    /// @param              arg1 ["address", "uint160", "bytes20", "int160"]
    function Unresolved_e985e9c5(address arg0, address arg1) public view returns (bool) {
        return storage_map_d[arg0][arg1].field_0;
    }
    
    /// @custom:selector    0xf1ed5a64
    /// @custom:signature   Unresolved_f1ed5a64(uint256 arg0) public
    /// @param              arg0 ["uint256", "bytes32", "int256"]
    function Unresolved_f1ed5a64(uint256 arg0) public {
        require(store_g, "re-entered");
        store_g = 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff00 & store_g;
        if (storage_map_u[arg0].field_0) {
            var_d = storage_map_u[arg0].field_0.field_0;
            require(store_y.code.length);
            (bool success, bytes memory ret0) = address(store_y).Unresolved_e87a22aa{ value: 0 }(var_d); // call
            require(success);
            require(ret0.length >= 0x20);
            require(!var_h, "mint rejected by mTroller");
            if (var_h != storage_map_o[storage_map_u[arg0].field_0.field_0]) {
                require(unresolved_f3fdb15a.code.length);
                (bool success, bytes memory ret0) = address(unresolved_f3fdb15a).Unresolved_15f24053(var_p); // staticcall
                require(success);
                require(ret0.length >= 0x20);
                require(var_h <= 0x048c27395000, "borrow rate is absurdly high");
                require(0x03 > 0x03, "could not calculate block delta");
            } else {
                require(!0, "mint accrue interest failed");
                if (0 <= 0x03 && (0 <= 0x03 && var_ab <= 0x03)) {
                    require(var_ab == 0, "mint exchange rate failed");
                    if (address(store_g / 0x0100).code.length) {
                        (bool success, bytes memory ret0) = address(address(store_g / 0x0100)).Unresolved_42842e0e{ value: 0 }(msg.sender); // call
                        if (success && address(store_g / 0x0100).code.length) {
                            (bool success, bytes memory ret0) = address(address(store_g / 0x0100)).Unresolved_6352211e(arg0); // staticcall
                            if (success && ret0.length >= 0x20) {
                                require(address(var_h) == address(this), "Transfer in failed");
                                if (address(store_g / 0x0100).code.length) {
                                    (bool success, bytes memory ret0) = address(address(store_g / 0x0100)).Unresolved_095ea7b3{ value: 0 }(0); // call
                                }
                            }
                        }
                    }
                    revert();
                    revert("Amount must be oneUnit");
                }
            }
        } else {
            require(0xffffffffffffffffff > unresolved_0f06a972, "No more free markets available");
            unresolved_0f06a972 += 0x01;
            if (0x02 <= 0x02) {
                require(store_y.code.length);
                (bool success, bytes memory ret0) = address(store_y).Unresolved_fac3da10(0x02, store_w, address(this), var_ag); // staticcall
                require(success);
                require(ret0.length >= 0x20);
                unresolved_5553d7b6[uint240(var_h)] = arg0;
                storage_map_u[arg0] = uint240(var_h) | 0xffff000000000000000000000000000000000000000000000000000000000000 & storage_map_u[arg0];
                require(!storage_map_o[uint240(var_h)], "Market already initialized");
                storage_map_o[uint240(var_h)] = block.number;
                storage_map_r[uint240(var_h)] = 0x0de0b6b3a7640000;
                require(store_y.code.length);
                (bool success, bytes memory ret0) = address(store_y).Unresolved_e87a22aa{ value: 0 }(uint240(var_h), msg.sender, 0x0de0b6b3a7640000, var_ag); // call
                require(success);
                require(ret0.length >= 0x20);
            }
        }
    }
    
    /// @custom:selector    0xff10fd03
    /// @custom:signature   Unresolved_ff10fd03(uint240 arg0) public view returns (uint256)
    /// @param              arg0 ["uint240", "bytes30", "int240"]
    function Unresolved_ff10fd03(uint240 arg0) public view returns (uint256) {
        return storage_map_z[arg0];
    }
}