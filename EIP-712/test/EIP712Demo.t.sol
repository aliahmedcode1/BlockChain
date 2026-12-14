// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {EIP712Demo} from "../src/EIP712Demo.sol";

interface Vm {
    function sign(uint256, bytes32) external returns (uint8, bytes32, bytes32);
    function addr(uint256) external returns (address);
    function warp(uint256) external;
    function expectRevert() external;
}

contract EIP712DemoTest {
    Vm constant vm = Vm(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);
    EIP712Demo demo;
    uint256 aliKey = 0xA11CE;
    address ali;
    address sara = address(0x5A9A);

    function setUp() public {
        demo = new EIP712Demo();
        ali = vm.addr(aliKey);
    }

    function makeTransfer() internal view returns (EIP712Demo.Transfer memory) {
        return EIP712Demo.Transfer(ali, sara, 100 ether, 0, block.timestamp + 1 hours);
    }

    function signTransfer(EIP712Demo.Transfer memory t, uint256 key) internal returns (bytes memory) {
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(key, demo.getDigest(t));
        return abi.encodePacked(r, s, v);
    }

    function testExecuteTransfer() public {
        EIP712Demo.Transfer memory t = makeTransfer();
        demo.executeTransfer(t, signTransfer(t, aliKey));
        require(demo.nonces(ali) == 1, "nonce 1");
    }

    function testReplayFails() public {
        EIP712Demo.Transfer memory t = makeTransfer();
        bytes memory sig = signTransfer(t, aliKey);
        demo.executeTransfer(t, sig);
        vm.expectRevert();
        demo.executeTransfer(t, sig);
    }

    function testExpiredFails() public {
        EIP712Demo.Transfer memory t = makeTransfer();
        bytes memory sig = signTransfer(t, aliKey);
        vm.warp(block.timestamp + 2 hours);
        vm.expectRevert();
        demo.executeTransfer(t, sig);
    }

    function testWrongSignerFails() public {
        EIP712Demo.Transfer memory t = makeTransfer();
        bytes memory sig = signTransfer(t, 0xBAD);
        vm.expectRevert();
        demo.executeTransfer(t, sig);
    }
}