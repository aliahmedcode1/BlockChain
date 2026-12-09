// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {EIP191Demo} from "../src/EIP191Demo.sol";
import {EIP712Demo} from "../src/EIP712Demo.sol";
import {MyToken3009} from "../src/MyToken3009.sol";

interface VmAll {
    function addr(uint256 privateKey) external returns (address);
    function sign(uint256 privateKey, bytes32 digest) external returns (uint8 v, bytes32 r, bytes32 s);
    function prank(address msgSender) external;
    function expectRevert(bytes calldata revertData) external;
}

contract AllEIPsTest {
    VmAll constant vm = VmAll(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);

    uint256 constant PK = 0xA11CE;
    address signer;
    address receiver = address(0xB0B);

    EIP191Demo eip191;
    EIP712Demo eip712;
    MyToken3009 token;

    function setUp() public {
        signer = vm.addr(PK);
        eip191 = new EIP191Demo();
        eip712 = new EIP712Demo();
        token = new MyToken3009();
    }

    // ---------- EIP-191 ----------
    function testEIP191Verify() public {
        bytes32 hash = eip191.getMessageHash(receiver, 100, "hello", 1);
        bytes32 ethHash = eip191.getEthSignedMessageHash(hash);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(PK, ethHash);
        bytes memory sig = abi.encodePacked(r, s, v);

        require(eip191.verify(signer, receiver, 100, "hello", 1, sig), "191 verify");
    }

    function testEIP191WrongAmountFails() public {
        bytes32 hash = eip191.getMessageHash(receiver, 100, "hello", 1);
        bytes32 ethHash = eip191.getEthSignedMessageHash(hash);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(PK, ethHash);
        bytes memory sig = abi.encodePacked(r, s, v);

        require(!eip191.verify(signer, receiver, 999, "hello", 1, sig), "191 wrong amount");
    }

    // ---------- EIP-712 ----------
    function testEIP712ExecuteTransfer() public {
        eip712.mint(signer, 500);
        uint256 deadline = block.timestamp + 1 days;
        bytes32 digest = eip712.getDigest(signer, receiver, 200, 0, deadline);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(PK, digest);

        // Test contract relayer hai, gas is ki, signature signer ka
        eip712.executeTransfer(signer, receiver, 200, deadline, v, r, s);

        require(eip712.balanceOf(signer) == 300, "712 signer balance");
        require(eip712.balanceOf(receiver) == 200, "712 receiver balance");
        require(eip712.nonces(signer) == 1, "712 nonce used");
    }

    function testEIP712ReplayFails() public {
        eip712.mint(signer, 500);
        uint256 deadline = block.timestamp + 1 days;
        bytes32 digest = eip712.getDigest(signer, receiver, 200, 0, deadline);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(PK, digest);

        eip712.executeTransfer(signer, receiver, 200, deadline, v, r, s);

        vm.expectRevert(bytes("invalid signature"));
        eip712.executeTransfer(signer, receiver, 200, deadline, v, r, s);
    }

    // ---------- EIP-3009 ----------
    function testEIP3009TransferWithAuthorization() public {
        token.mint(signer, 1000);
        bytes32 nonce = keccak256("nonce-1");
        uint256 validBefore = block.timestamp + 1 days;
        bytes32 digest = token.transferDigest(signer, receiver, 250, 0, validBefore, nonce);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(PK, digest);

        // Relayer call kar raha hai, gas relayer ki
        token.transferWithAuthorization(signer, receiver, 250, 0, validBefore, nonce, v, r, s);

        require(token.balanceOf(signer) == 750, "3009 signer balance");
        require(token.balanceOf(receiver) == 250, "3009 receiver balance");
        require(token.authorizationState(signer, nonce), "3009 nonce used");
    }

    function testEIP3009ReplayFails() public {
        token.mint(signer, 1000);
        bytes32 nonce = keccak256("nonce-2");
        uint256 validBefore = block.timestamp + 1 days;
        bytes32 digest = token.transferDigest(signer, receiver, 250, 0, validBefore, nonce);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(PK, digest);

        token.transferWithAuthorization(signer, receiver, 250, 0, validBefore, nonce, v, r, s);

        vm.expectRevert(bytes("authorization already used"));
        token.transferWithAuthorization(signer, receiver, 250, 0, validBefore, nonce, v, r, s);
    }

    function testEIP3009ReceiveOnlyReceiver() public {
        token.mint(signer, 1000);
        bytes32 nonce = keccak256("nonce-3");
        uint256 validBefore = block.timestamp + 1 days;
        bytes32 digest = token.receiveDigest(signer, receiver, 100, 0, validBefore, nonce);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(PK, digest);

        // Test contract receiver nahi hai, is liye fail hona chahiye
        vm.expectRevert(bytes("only receiver can call"));
        token.receiveWithAuthorization(signer, receiver, 100, 0, validBefore, nonce, v, r, s);

        // Ab receiver khud call kare to chalega
        vm.prank(receiver);
        token.receiveWithAuthorization(signer, receiver, 100, 0, validBefore, nonce, v, r, s);
        require(token.balanceOf(receiver) == 100, "3009 receive balance");
    }
}