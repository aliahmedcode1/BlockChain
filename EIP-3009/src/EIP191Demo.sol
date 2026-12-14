// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract EIP191Demo {
    event Verified(address signer, string message);

    function getMessageHash(string memory message) public pure returns (bytes32) {
        return keccak256(abi.encodePacked(
            "\x19Ethereum Signed Message:\n",
            uintToString(bytes(message).length),
            message
        ));
    }

    function verify(string memory message, bytes memory signature) public returns (address) {
        bytes32 hash = getMessageHash(message);
        address signer = recoverSigner(hash, signature);
        require(signer != address(0), "Invalid signature");
        emit Verified(signer, message);
        return signer;
    }

    function recoverSigner(bytes32 hash, bytes memory signature) public pure returns (address) {
        require(signature.length == 65, "Invalid signature length");
        bytes32 r;
        bytes32 s;
        uint8 v;
        assembly {
            r := mload(add(signature, 32))
            s := mload(add(signature, 64))
            v := byte(0, mload(add(signature, 96)))
        }
        return ecrecover(hash, v, r, s);
    }

    function uintToString(uint256 value) internal pure returns (string memory) {
        if (value == 0) return "0";
        uint256 temp = value;
        uint256 digits;
        while (temp != 0) { digits++; temp /= 10; }
        bytes memory buffer = new bytes(digits);
        while (value != 0) {
            digits--;
            buffer[digits] = bytes1(uint8(48 + uint256(value % 10)));
            value /= 10;
        }
        return string(buffer);
    }
}