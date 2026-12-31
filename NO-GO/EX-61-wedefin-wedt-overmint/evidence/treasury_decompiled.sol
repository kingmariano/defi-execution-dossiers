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
    uint256 public constant unresolved_313ce567 = 18;
    
    uint256 public unresolved_18160ddd; // storage slot: 0x02
    string public unresolved_06fdde03; // storage slot: 0x03
    string public unresolved_95d89b41; // storage slot: 0x04
    uint256 store_f; // storage slot: 0x05
    address store_g; // storage slot: 0x06
    
    mapping(address => uint256) public unresolved_70a08231; // storage slot: 0x00
    mapping(address => mapping(address => uint256)) storage_map_b; // storage slot: 0x01
    
    error CustomError_00000000();
    event Event_0c77eace();
    event Event_73fe636f();
    event Event_8c5be1e5();
    event Event_ddf252ad();
    
    /// @custom:selector    0x095ea7b3
    /// @custom:signature   Unresolved_095ea7b3(address arg0, uint256 arg1) public returns (bool)
    /// @param              arg0 ["address", "uint160", "bytes20", "int160"]
    /// @param              arg1 ["uint256", "bytes32", "int256"]
    function Unresolved_095ea7b3(address arg0, uint256 arg1) public returns (bool) {
        require(true);
        require(msg.sender, CustomError_e602df05());
        require(arg0, CustomError_94280d62());
        storage_map_b[msg.sender][arg0] = arg1;
        if (0x01) {
            emit Event_8c5be1e5(msg.sender, arg0, arg1);
        }
        return true;
    }
    
    /// @custom:selector    0x23b872dd
    /// @custom:signature   Unresolved_23b872dd(address arg0) public pure
    /// @param              arg0 ["address", "uint160", "bytes20", "int160"]
    function Unresolved_23b872dd(address arg0) public pure {
        require(true);
    }
    
    /// @custom:selector    0xa9059cbb
    /// @custom:signature   Unresolved_a9059cbb(address arg0, uint256 arg1) public returns (bool)
    /// @param              arg0 ["address", "uint160", "bytes20", "int160"]
    /// @param              arg1 ["uint256", "bytes32", "int256"]
    function Unresolved_a9059cbb(address arg0, uint256 arg1) public returns (bool) {
        require(true);
        require(msg.sender, CustomError_96c6fd1e());
        require(arg0, CustomError_ec442f05());
        if (msg.sender) {
            require(unresolved_70a08231[msg.sender] >= arg1, CustomError_e450d38c());
            unresolved_70a08231[msg.sender] -= arg1;
            if (arg0) {
                unresolved_70a08231[arg0] += arg1;
            } else {
                unresolved_18160ddd -= arg1;
            }
            emit Event_ddf252ad(msg.sender, arg0, arg1);
            return true;
        }
    }
    
    /// @custom:selector    0xd31c83f2
    /// @custom:signature   Unresolved_d31c83f2() public payable
    function Unresolved_d31c83f2() public payable {
        require(store_f - 0x02, CustomError_3ee5aeb5());
        store_f = 0x02;
        require(0 - msg.value, "Native assets must be paid");
        (bool success, bytes memory ret0) = address(store_g).Unresolved_0c17c629(var_b); // staticcall
        require(success);
        uint256 var_c = var_c + (ret0.length + 0x1f & 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe0);
        require(var_c + ret0.length - var_c >= 0x20);
        require(var_d == address(var_d));
        (bool success, bytes memory ret0) = address(address(var_d)).Unresolved_1fdf6755(var_f); // staticcall
        require(success);
        uint256 var_c = var_c + (0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe0 & ret0.length + 0x1f);
        require(var_c + ret0.length - var_c >= 0x20);
        require(var_d <= 0xffffffffffffffff);
        require(var_c + ret0.length > var_c + var_d + 0x1f);
        if (var_g <= 0xffffffffffffffff && !(var_c + ((var_g << 0x05) + 0x3f & 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe0) > 0xffffffffffffffff | var_c + ((var_g << 0x05) + 0x3f & 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe0) < var_c)) {
            uint256 var_c = var_c + ((var_g << 0x05) + 0x3f & 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe0);
            require(0x20 + (var_c + var_d + (var_g << 0x05)) <= var_c + ret0.length);
            if (var_c + var_d + 0x20 >= 0x20 + (var_c + var_d + (var_g << 0x05))) {
                (bool success, bytes memory ret0) = address(store_g).Unresolved_0c17c629(var_j); // staticcall
                require(success);
                uint256 var_c = var_c + (ret0.length + 0x1f & 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe0);
                require(var_c + ret0.length - var_c >= 0x20);
            } else {
                require(var_k == address(var_k));
            }
        }
    }
    
    /// @custom:selector    0xdb006a75
    /// @custom:signature   Unresolved_db006a75(uint256 arg0) public returns (uint256)
    /// @param              arg0 ["uint256", "bytes32", "int256"]
    function Unresolved_db006a75(uint256 arg0) public returns (uint256) {
        require(store_f - 0x02, CustomError_3ee5aeb5());
        store_f = 0x02;
        require(arg0 <= unresolved_70a08231[msg.sender], "Insufficient balance");
        require(0 - arg0, "No amount to be redeemed");
        require(msg.sender, CustomError_96c6fd1e());
        if (msg.sender) {
            require(unresolved_70a08231[msg.sender] >= arg0, CustomError_e450d38c());
            unresolved_70a08231[msg.sender] -= arg0;
            unresolved_70a08231[0] += arg0;
            emit Event_ddf252ad(msg.sender, 0, arg0);
            payable(address(msg.sender)).transfer(arg0);
            require(success, "Withdrawal failed");
            emit Event_73fe636f(msg.sender, arg0);
            store_f = 0x01;
            return arg0;
        }
    }
    
    /// @custom:selector    0xdd62ed3e
    /// @custom:signature   Unresolved_dd62ed3e(address arg0) public pure
    /// @param              arg0 ["address", "uint160", "bytes20", "int160"]
    function Unresolved_dd62ed3e(address arg0) public pure {
        require(true);
    }
    
    /// @custom:selector    0xed2dd19b
    /// @custom:signature   Unresolved_ed2dd19b() public payable
    function Unresolved_ed2dd19b() public payable {
        require(store_f - 0x02, CustomError_3ee5aeb5());
        store_f = 0x02;
        require(0 - msg.value, "Native assets must be paid");
        (bool success, bytes memory ret0) = address(store_g).Unresolved_8da5cb5b(var_b); // staticcall
        require(success);
        uint256 var_c = var_c + (ret0.length + 0x1f & 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe0);
        require(var_c + ret0.length - var_c >= 0x20);
        require(var_d == address(var_d));
        require(address(var_d), CustomError_ec442f05());
        require(unresolved_70a08231[0] >= msg.value, CustomError_e450d38c());
        unresolved_70a08231[0] -= msg.value;
        if (address(var_d)) {
            unresolved_70a08231[address(var_d)] += msg.value;
        } else {
            unresolved_18160ddd -= msg.value;
        }
        emit Event_ddf252ad(0, address(var_d), msg.value);
        emit Event_0c77eace(msg.sender, msg.value);
        store_f = 0x01;
    }
}