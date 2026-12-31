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
    uint256 public constant unresolved_16f0115b = 1171368308199040582896031077344497060397365836563;
    uint256 public constant unresolved_205a785a = 1000000;
    uint256 public constant unresolved_313ce567 = 18;
    uint256 public constant unresolved_4094fb62 = 6;
    uint256 public constant unresolved_69bbf1ac = 0;
    uint256 public constant unresolved_7dc0d1d0 = 784334308293108406492897462422977431821792325595;
    uint256 public constant unresolved_80f55605 = 774060791629645271292410215441359545357633885374;
    uint256 public constant unresolved_c8144107 = 0;
    uint256 public constant unresolved_cb4c86b7 = 225900680333960219407938996974195039816770929012;
    uint256 public constant unresolved_d2f7265a = 782224506557046823364700760536100061871549273403;
    uint256 public constant unresolved_fbfa77cf = 1124596980572951337007231843650195975368535191503;
    
    uint256 public unresolved_18160ddd; // storage slot: 0x02
    string public unresolved_06fdde03; // storage slot: 0x03
    string public unresolved_95d89b41; // storage slot: 0x04
    uint256 store_d; // storage slot: 0x05
    bytes32 store_p; // storage slot: 0x06
    bytes32 store_g; // storage slot: 0x07
    bytes32 store_e; // storage slot: 0x08
    bytes32 store_j; // storage slot: 0x09
    uint8 store_k; // storage slot: 0x0a
    bytes32 store_l; // storage slot: 0x0b
    bytes32 store_i; // storage slot: 0x0c
    bytes32 store_m; // storage slot: 0x0d
    bytes32 store_n; // storage slot: 0x0e
    bytes32 store_o; // storage slot: 0x0f
    
    mapping(address => uint256) public unresolved_70a08231; // storage slot: 0x00
    mapping(address => mapping(address => uint256)) storage_map_b; // storage slot: 0x01
    
    event Event_8c5be1e5();
    event Event_ddf252ad();
    
    /// @custom:selector    0x095ea7b3
    /// @custom:signature   Unresolved_095ea7b3(address arg0, uint256 arg1) public payable returns (bool)
    /// @param              arg0 ["address", "uint160", "bytes20", "int160"]
    /// @param              arg1 ["uint256", "bytes32", "int256"]
    function Unresolved_095ea7b3(address arg0, uint256 arg1) public payable returns (bool) {
        require(0x04 + (msg.data.length - 0x04) - 0x04 >= 0x40);
        require(true);
        require(msg.sender, "ERC20: approve from the zero address");
        require(arg0, "ERC20: approve to the zero address");
        storage_map_b[msg.sender][arg0] = arg1;
        emit Event_8c5be1e5(msg.sender, arg0, arg1);
        return true;
    }
    
    /// @custom:selector    0x23b872dd
    /// @custom:signature   Unresolved_23b872dd(address arg0) public pure
    /// @param              arg0 ["address", "uint160", "bytes20", "int160"]
    function Unresolved_23b872dd(address arg0) public pure {
        require(0x04 + (msg.data.length - 0x04) - 0x04 >= 0x60);
        require(true);
    }
    
    /// @custom:selector    0x2afcf480
    /// @custom:signature   Unresolved_2afcf480(uint256 arg0) public payable
    /// @param              arg0 ["uint256", "bytes32", "int256"]
    function Unresolved_2afcf480(uint256 arg0) public payable {
        if (0x04 + (msg.data.length - 0x04) - 0x04 >= 0x20) {
            require(store_d - 0x02, "ReentrancyGuard: reentrant call");
            store_d = 0x02;
            (bool success, bytes memory ret0) = address(0x2791bca1f2de4661ed88a30c99a7a9449aa84174).Unresolved_70a08231(address(this)); // staticcall
            if (success) {
                uint256 var_c = var_c + (ret0.length + 0x1f & 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe0);
                if (var_c + ret0.length - var_c >= 0x20) {
                    require(var_d != 0, "contract dead");
                    (bool success, bytes memory ret0) = address(0x2791bca1f2de4661ed88a30c99a7a9449aa84174).Unresolved_23b872dd{ value: 0 }(msg.sender); // call
                    if (success) {
                        uint256 var_c = var_c + (ret0.length + 0x1f & 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe0);
                        if (var_c + ret0.length - var_c >= 0x20) {
                            require(var_d, "invest error");
                            if (var_d > 0) {
                                (bool success, bytes memory ret0) = address(0xb935add053e6239b11cb3ede728419a9e7233893).Unresolved_b3947c17(unresolved_18160ddd); // delegatecall
                                require(success);
                                uint256 var_c = var_c + (ret0.length + 0x1f & 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe0);
                                require(var_c + ret0.length - var_c >= 0x20);
                            } else {
                                (bool success, bytes memory ret0) = address(0x3fc67b89c6e9ef743534390200ae1d071704a0ca).Unresolved_ed1bb199(arg0); // delegatecall
                                if (success) {
                                    uint256 var_c = var_c + (ret0.length + 0x1f & 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe0);
                                    if (var_c + ret0.length - var_c >= 0x20) {
                                        require(msg.sender, "ERC20: mint to the zero address");
                                    }
                                }
                                revert();
                            }
                        }
                    }
                    revert();
                }
            }
            revert();
        }
        revert();
    }
    
    /// @custom:selector    0x39509351
    /// @custom:signature   Unresolved_39509351(address arg0, uint256 arg1) public payable returns (bool)
    /// @param              arg0 ["address", "uint160", "bytes20", "int160"]
    /// @param              arg1 ["uint256", "bytes32", "int256"]
    function Unresolved_39509351(address arg0, uint256 arg1) public payable returns (bool) {
        require(0x04 + (msg.data.length - 0x04) - 0x04 >= 0x40);
        require(true);
        if (storage_map_b[msg.sender][arg0] <= storage_map_b[msg.sender][arg0] + arg1) {
            require(msg.sender, "ERC20: approve from the zero address");
            require(arg0, "ERC20: approve to the zero address");
            storage_map_b[msg.sender][arg0] += arg1;
            emit Event_8c5be1e5(msg.sender, arg0, storage_map_b[msg.sender][arg0] + arg1);
            return true;
        }
    }
    
    /// @custom:selector    0x5bfb92ce
    /// @custom:signature   Unresolved_5bfb92ce() public payable
    function Unresolved_5bfb92ce() public payable {
        (bool success, bytes memory ret0) = address(0xc4fcac3609cbc0b44fd65582932006a52e0c2fcf).Unresolved_1ce5e9a6(store_e); // staticcall
        require(success);
        uint256 var_c = var_c + (ret0.length + 0x1f & 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe0);
        require(var_c + ret0.length - var_c >= 0x0260);
        require(var_c + ret0.length - var_c >= 0x0260);
        require(var_c + 0x0260 > 0xffffffffffffffff | var_c + 0x0260 < var_c);
    }
    
    /// @custom:selector    0x622e8a27
    /// @custom:signature   Unresolved_622e8a27() public payable
    function Unresolved_622e8a27() public payable {
        (bool success, bytes memory ret0) = address(0xc4fcac3609cbc0b44fd65582932006a52e0c2fcf).Unresolved_35080705(store_e); // staticcall
        if (success) {
            uint256 var_c = var_c + (ret0.length + 0x1f & 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe0);
        }
        revert();
    }
    
    /// @custom:selector    0x7d7c2a1c
    /// @custom:signature   Unresolved_7d7c2a1c() public payable
    function Unresolved_7d7c2a1c() public payable {
        (bool success, bytes memory ret0) = address(0xc4fcac3609cbc0b44fd65582932006a52e0c2fcf).Unresolved_1ce5e9a6(store_e); // staticcall
        require(success);
        uint256 var_c = var_c + (ret0.length + 0x1f & 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe0);
        require(var_c + ret0.length - var_c >= 0x0260);
        require(var_c + ret0.length - var_c >= 0x0260);
        require(var_c + 0x0260 > 0xffffffffffffffff | var_c + 0x0260 < var_c);
    }
    
    /// @custom:selector    0x8ca17995
    /// @custom:signature   Unresolved_8ca17995(uint256 arg0) public payable
    /// @param              arg0 ["uint256", "bytes32", "int256"]
    function Unresolved_8ca17995(uint256 arg0) public payable {
        if (0x04 + (msg.data.length - 0x04) - 0x04 >= 0x20) {
            require(store_d - 0x02, "ReentrancyGuard: reentrant call");
            store_d = 0x02;
            (bool success, bytes memory ret0) = address(0x2791bca1f2de4661ed88a30c99a7a9449aa84174).Unresolved_70a08231(address(this)); // staticcall
            if (success) {
                uint256 var_c = var_c + (ret0.length + 0x1f & 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe0);
                if (var_c + ret0.length - var_c >= 0x20) {
                    (bool success, bytes memory ret0) = address(0xb935add053e6239b11cb3ede728419a9e7233893).Unresolved_b3947c17(unresolved_18160ddd); // delegatecall
                    if (success) {
                        uint256 var_c = var_c + (ret0.length + 0x1f & 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe0);
                        if (var_c + ret0.length - var_c >= 0x20) {
                            if (var_j < unresolved_70a08231[address(this)]) {
                                require(msg.sender, "ERC20: burn from the zero address");
                                require(unresolved_70a08231[msg.sender] >= var_j, "ERC20: burn amount exceeds balance");
                                unresolved_70a08231[msg.sender] -= var_j;
                                if (unresolved_18160ddd - var_j <= unresolved_18160ddd) {
                                    unresolved_18160ddd -= var_j;
                                    emit Event_ddf252ad(msg.sender, 0, var_j);
                                    (bool success, bytes memory ret0) = address(0xb935add053e6239b11cb3ede728419a9e7233893).Unresolved_b3947c17(var_j); // delegatecall
                                    revert();
                                }
                            } else {
                                require(msg.sender, "ERC20: burn from the zero address");
                                require(unresolved_70a08231[msg.sender] >= unresolved_70a08231[msg.sender], "ERC20: burn amount exceeds balance");
                                unresolved_70a08231[msg.sender] -= unresolved_70a08231[msg.sender];
                                if (unresolved_18160ddd - unresolved_70a08231[msg.sender] <= unresolved_18160ddd) {
                                    unresolved_18160ddd -= unresolved_70a08231[msg.sender];
                                    emit Event_ddf252ad(msg.sender, 0, unresolved_70a08231[msg.sender]);
                                    (bool success, bytes memory ret0) = address(0xb935add053e6239b11cb3ede728419a9e7233893).Unresolved_b3947c17(var_j); // delegatecall
                                    revert();
                                }
                            }
                        }
                    }
                    revert();
                }
            }
            revert();
        }
        revert();
    }
    
    /// @custom:selector    0x8f76691a
    /// @custom:signature   Unresolved_8f76691a() public view returns (uint256)
    function Unresolved_8f76691a() public view returns (uint256) {
        return store_g;
    }
    
    /// @custom:selector    0x9c777d50
    /// @custom:signature   Unresolved_9c777d50() public payable
    function Unresolved_9c777d50() public payable {
        require(address(0x890428f554d69e9a3693a957c576205f35a1553b).code.length);
        (bool success, bytes memory ret0) = address(0x890428f554d69e9a3693a957c576205f35a1553b).Unresolved_1df9fa81{ value: 0 }(store_e); // call
        require(success);
    }
    
    /// @custom:selector    0xa457c2d7
    /// @custom:signature   Unresolved_a457c2d7(address arg0, uint256 arg1) public payable returns (bool)
    /// @param              arg0 ["address", "uint160", "bytes20", "int160"]
    /// @param              arg1 ["uint256", "bytes32", "int256"]
    function Unresolved_a457c2d7(address arg0, uint256 arg1) public payable returns (bool) {
        require(0x04 + (msg.data.length - 0x04) - 0x04 >= 0x40);
        require(true);
        require(storage_map_b[msg.sender][arg0] >= arg1, "ERC20: decreased allowance below zero");
        require(msg.sender, "ERC20: approve from the zero address");
        require(arg0, "ERC20: approve to the zero address");
        storage_map_b[msg.sender][arg0] -= arg1;
        emit Event_8c5be1e5(msg.sender, arg0, storage_map_b[msg.sender][arg0] - arg1);
        return true;
    }
    
    /// @custom:selector    0xa9059cbb
    /// @custom:signature   Unresolved_a9059cbb(address arg0, uint256 arg1) public payable returns (bool)
    /// @param              arg0 ["address", "uint160", "bytes20", "int160"]
    /// @param              arg1 ["uint256", "bytes32", "int256"]
    function Unresolved_a9059cbb(address arg0, uint256 arg1) public payable returns (bool) {
        require(0x04 + (msg.data.length - 0x04) - 0x04 >= 0x40);
        require(true);
        require(msg.sender, "ERC20: transfer from the zero address");
        require(arg0, "ERC20: transfer to the zero address");
        require(unresolved_70a08231[msg.sender] >= arg1, "ERC20: transfer amount exceeds balance");
        unresolved_70a08231[msg.sender] -= arg1;
        if (unresolved_70a08231[arg0] <= unresolved_70a08231[arg0] + arg1) {
            unresolved_70a08231[arg0] += arg1;
            emit Event_ddf252ad(msg.sender, arg0, arg1);
            return true;
        }
    }
    
    /// @custom:selector    0xad271796
    /// @custom:signature   Unresolved_ad271796() public view returns (uint256)
    function Unresolved_ad271796() public view returns (uint256) {
        return store_e;
    }
    
    /// @custom:selector    0xc49eefa1
    /// @custom:signature   Unresolved_c49eefa1() public payable
    function Unresolved_c49eefa1() public payable {
        (bool success, bytes memory ret0) = address(0x3fc67b89c6e9ef743534390200ae1d071704a0ca).Unresolved_983d3bb8(0x2791bca1f2de4661ed88a30c99a7a9449aa84174); // delegatecall
        if (success) {
            uint256 var_d = var_d + (ret0.length + 0x1f & 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe0);
            if (var_d + ret0.length - var_d >= 0x20) {
                store_g = var_e;
                if (store_g > 0) {
                    (bool success, bytes memory ret0) = address(0x8962c44b62fabcc54d1015271f16230666b02fdb).Unresolved_b0667cf8(address(this)); // staticcall
                    if (success) {
                        uint256 var_d = var_d + (ret0.length + 0x1f & 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe0);
                        if (var_d + ret0.length - var_d >= 0x20) {
                            (bool success, bytes memory ret0) = address(0xb935add053e6239b11cb3ede728419a9e7233893).Unresolved_b3947c17(store_g); // delegatecall
                        }
                    }
                    revert();
                }
            }
        }
        revert();
    }
    
    /// @custom:selector    0xcf1a9b7a
    /// @custom:signature   Unresolved_cf1a9b7a() public view returns (uint256)
    function Unresolved_cf1a9b7a() public view returns (uint256) {
        return store_j;
    }
    
    /// @custom:selector    0xcff0ab96
    /// @custom:signature   Unresolved_cff0ab96() public view returns (bool)
    function Unresolved_cff0ab96() public view returns (bool) {
        return abi.encodePacked(store_k, store_l, store_i, store_m, store_n, store_o);
    }
    
    /// @custom:selector    0xdd62ed3e
    /// @custom:signature   Unresolved_dd62ed3e(address arg0) public pure
    /// @param              arg0 ["address", "uint160", "bytes20", "int160"]
    function Unresolved_dd62ed3e(address arg0) public pure {
        require(0x04 + (msg.data.length - 0x04) - 0x04 >= 0x40);
        require(true);
    }
    
    /// @custom:selector    0xf855c2b2
    /// @custom:signature   Unresolved_f855c2b2() public view returns (uint256)
    function Unresolved_f855c2b2() public view returns (uint256) {
        return store_p;
    }
}