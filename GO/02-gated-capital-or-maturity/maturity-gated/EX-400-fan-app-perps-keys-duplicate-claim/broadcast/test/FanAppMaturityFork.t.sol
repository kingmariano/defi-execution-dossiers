// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;
import {FanAppMaturityExecutor} from "../src/FanAppMaturityExecutor.sol";

interface Vm {
    function prank(address) external;
    function deal(address, uint256) external;
    function warp(uint256) external;
}
interface IKeys {
    function getBuyPriceAfterFee(address,uint256) external view returns (uint256,uint256);
    function buyKeys(address,uint256) external payable;
    function claim(address,address[] calldata) external;
    function totalSupplies(address) external view returns (uint256);
    function owner() external view returns (address);
    function protocolFeePercent() external view returns (uint256);
    function decayProtocolFeePercent() external view returns (uint256);
    function decaySubscriberFeePercent() external view returns (uint256);
    function PERIOD_DURATION() external view returns (uint256);
}

contract FanAppMaturityForkTest {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    FanAppMaturityExecutor exec;
    IKeys constant KEYS = IKeys(0x1Ce2521E11D1FF489BE872a4091fE423F4E4eA44);
    address constant F9725 = 0xf9725f5B5e6323c2d466600311BB973F095C8F3A;
    address constant DC6B = 0xdc6B533bc1C8046e445b4D5bfc379cAa3e2d0438;
    uint256 constant PIN_TS = 1798606579;
    uint256 constant MATURITY_TS = 1798606579 + 62 days;
    event log_named_uint(string key, uint256 val);
    event log_named_int(string key, int256 val);
    receive() external payable {}
    function setUp() public { vm.deal(address(this), 100 ether); exec = new FanAppMaturityExecutor(); }

    function test_pin_state() public view {
        require(block.number == 55255118, "fork block");
        require(address(KEYS).code.length == 22858, "code size");
        require(keccak256(address(KEYS).code) == 0xfc5cbb91f4ea6230f6701e67725990200adb54657c708ce5241a8b488c6d9a54, "code hash");
        require(KEYS.owner() == 0x25b652a90eE7DB85a021b25Cb4F663D7bC1Cdd0e, "owner");
        require(KEYS.protocolFeePercent() == 200 && KEYS.decayProtocolFeePercent() == 1000 && KEYS.decaySubscriberFeePercent() == 1000, "fees");
        require(KEYS.PERIOD_DURATION() == 1 days, "period");
        require(KEYS.totalSupplies(DC6B) == 87 && KEYS.totalSupplies(F9725) == 1238, "supplies");
    }

    function test_day62_f9725_atomic_gas_under_3m() public {
        vm.warp(MATURITY_TS);
        address[] memory subs = new address[](4);
        subs[0]=0x11A677640329663dE3d770703c9b9A515995f5B6;
        subs[1]=0x9d4C20269A6bAD594eb4F57cBfEcF9D2Aed00f00;
        subs[2]=0xf1e844Fae89cD11A1790f016fA7A23BF1Eeaf5b2;
        subs[3]=0xfd113e7c1BC7A5424b376842645096287C92FC6a;
        (uint256 bp,uint256 pf)=KEYS.getBuyPriceAfterFee(F9725,1);
        uint256 b0=address(this).balance;
        uint256 g0=gasleft();
        exec.executeCreator{value: bp+pf}(F9725, subs, 116);
        uint256 callGas=g0-gasleft();
        int256 net=int256(address(this).balance)-int256(b0);
        emit log_named_uint("callGas", callGas);
        emit log_named_int("netPreGas", net);
        require(net > 0, "not positive");
        require(callGas + 21000 + 300*120 + 2000 <= 3_000_000, "atomic tx exceeds 3M block gas limit");
    }

    function test_day62_dc6b_n1_matures() public {
        vm.warp(MATURITY_TS);
        address[] memory subs = new address[](5);
        subs[0]=0x6159fbe050Ca486bB0b09406240b13b73E9A4B1E;
        subs[1]=0xAE7E30f77799c65541814Ba8aF68Bc1B605A6962;
        subs[2]=0xdc6B533bc1C8046e445b4D5bfc379cAa3e2d0438;
        subs[3]=0xfB3001B626fa349ec68b70DEFeDAc53DE24f9d33;
        subs[4]=0xfd113e7c1BC7A5424b376842645096287C92FC6a;
        (uint256 bp,uint256 pf)=KEYS.getBuyPriceAfterFee(DC6B,1);
        uint256 b0=address(this).balance;
        exec.executeCreator{value: bp+pf}(DC6B, subs, 1);
        int256 net=int256(address(this).balance)-int256(b0);
        emit log_named_int("netPreGas", net);
        require(net > 0.009 ether, "day62 dc6b net too low");
    }

    function test_negative_control_honest_day0_loses() public {
        address[] memory subs = new address[](6);
        subs[0]=0x6159fbe050Ca486bB0b09406240b13b73E9A4B1E;
        subs[1]=0xAE7E30f77799c65541814Ba8aF68Bc1B605A6962;
        subs[2]=0xdc6B533bc1C8046e445b4D5bfc379cAa3e2d0438;
        subs[3]=0xfB3001B626fa349ec68b70DEFeDAc53DE24f9d33;
        subs[4]=0xfd113e7c1BC7A5424b376842645096287C92FC6a;
        subs[5]=address(this);
        (uint256 bp,uint256 pf)=KEYS.getBuyPriceAfterFee(DC6B,1);
        uint256 b0=address(this).balance;
        KEYS.buyKeys{value: bp+pf}(DC6B,1);
        KEYS.claim(DC6B, subs);
        int256 net=int256(address(this).balance)-int256(b0);
        emit log_named_int("honestNetWei", net);
        require(net < 0, "honest single-entry claim must lose");
    }
}
