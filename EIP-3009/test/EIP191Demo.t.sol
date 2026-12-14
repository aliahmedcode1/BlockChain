// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {EIP191Demo} from "../src/EIP191Demo.sol";

interface Vm {
    function sign(uint256, bytes32) external returns (uint8, bytes32, bytes32);
    function addr(uint256) external returns (address);
    function expectRevert() external;
}

contract EIP191DemoTest {
    Vm constant vm = Vm(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);
    EIP191Demo demo;
    uint256 aliKey = 0xA11CE;
    address ali;

    function setUp() public {
        demo = new EIP191Demo();
        ali = vm.addr(aliKey);
    }

    function signMessage(string memory message, uint256 key) internal returns (bytes memory) {
        bytes32 hash = demo.getMessageHash(message);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(key, hash);
        return abi.encodePacked(r, s, v);
    }

    function testVerifyValidSignature() public {
        bytes memory sig = signMessage("Hello Ali", aliKey);
        address signer = demo.verify("Hello Ali", sig);
        require(signer == ali, "signer ali");
    }

    function testWrongMessageFails() public {
        bytes memory sig = signMessage("Hello Ali", aliKey);
        address signer = demo.verify("Hello Sara", sig);
        require(signer != ali, "not ali");
    }

    function testHashChangesWithMessage() public view {
        require(demo.getMessageHash("Hello") != demo.getMessageHash("Hello!"), "hash different");
    }

    function testInvalidSignatureLengthReverts() public {
        vm.expectRevert();
        demo.verify("Hello", hex"1234");
    }
}