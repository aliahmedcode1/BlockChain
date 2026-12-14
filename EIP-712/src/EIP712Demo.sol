// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract EIP712Demo {
    struct Transfer {
        address from;
        address to;
        uint256 amount;
        uint256 nonce;
        uint256 deadline;
    }

    bytes32 public immutable DOMAIN_SEPARATOR;
    bytes32 public constant TRANSFER_TYPEHASH =
        keccak256("Transfer(address from,address to,uint256 amount,uint256 nonce,uint256 deadline)");

    mapping(address => uint256) public nonces;
    event TransferExecuted(address from, address to, uint256 amount);

    constructor() {
        DOMAIN_SEPARATOR = keccak256(abi.encode(
            keccak256("EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)"),
            keccak256(bytes("EIP712Demo")),
            keccak256(bytes("1")),
            block.chainid,
            address(this)
        ));
    }

    function getStructHash(Transfer memory t) public pure returns (bytes32) {
        return keccak256(abi.encode(
            TRANSFER_TYPEHASH, t.from, t.to, t.amount, t.nonce, t.deadline
        ));
    }

    function getDigest(Transfer memory t) public view returns (bytes32) {
        return keccak256(abi.encodePacked("\x19\x01", DOMAIN_SEPARATOR, getStructHash(t)));
    }

    function executeTransfer(Transfer memory t, bytes memory signature) external {
        require(block.timestamp <= t.deadline, "Expired");
        require(t.nonce == nonces[t.from], "Bad nonce");
        address signer = recover(getDigest(t), signature);
        require(signer == t.from, "Invalid signer");
        nonces[t.from]++;
        emit TransferExecuted(t.from, t.to, t.amount);
    }

    function recover(bytes32 digest, bytes memory signature) public pure returns (address) {
        require(signature.length == 65, "Invalid signature length");
        bytes32 r; bytes32 s; uint8 v;
        assembly {
            r := mload(add(signature, 32))
            s := mload(add(signature, 64))
            v := byte(0, mload(add(signature, 96)))
        }
        return ecrecover(digest, v, r, s);
    }
}