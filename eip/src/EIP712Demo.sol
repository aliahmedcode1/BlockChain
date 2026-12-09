// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

// EIP-712: typed structured data signing. Wallet user ko saaf data dikhata hai.
contract EIP712Demo {
    bytes32 public DOMAIN_SEPARATOR;

    bytes32 public constant TRANSFER_TYPEHASH = keccak256(
        "Transfer(address from,address to,uint256 amount,uint256 nonce,uint256 deadline)"
    );

    mapping(address => uint256) public nonces;
    mapping(address => uint256) public balanceOf;

    event Transfer(address indexed from, address indexed to, uint256 amount);

    constructor() {
        DOMAIN_SEPARATOR = keccak256(
            abi.encode(
                keccak256("EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)"),
                keccak256(bytes("EIP712Demo")),
                keccak256(bytes("1")),
                block.chainid,
                address(this)
            )
        );
    }

    // Sirf learning ke liye mint, asal token mein ye public nahi hoga
    function mint(address to, uint256 amount) public {
        balanceOf[to] += amount;
    }

    function getDigest(
        address from,
        address to,
        uint256 amount,
        uint256 nonce,
        uint256 deadline
    ) public view returns (bytes32) {
        bytes32 structHash = keccak256(abi.encode(TRANSFER_TYPEHASH, from, to, amount, nonce, deadline));
        return keccak256(abi.encodePacked("\x19\x01", DOMAIN_SEPARATOR, structHash));
    }

    function verify(
        address from,
        address to,
        uint256 amount,
        uint256 nonce,
        uint256 deadline,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) public view returns (bool) {
        bytes32 digest = getDigest(from, to, amount, nonce, deadline);
        return ecrecover(digest, v, r, s) == from;
    }

    // Relayer ye call karega, gas relayer dega, signature from ka hoga
    function executeTransfer(
        address from,
        address to,
        uint256 amount,
        uint256 deadline,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) public {
        require(block.timestamp <= deadline, "signature expired");
        require(balanceOf[from] >= amount, "insufficient balance");
        uint256 nonce = nonces[from];
        require(verify(from, to, amount, nonce, deadline, v, r, s), "invalid signature");

        nonces[from] = nonce + 1;
        balanceOf[from] -= amount;
        balanceOf[to] += amount;
        emit Transfer(from, to, amount);
    }
}