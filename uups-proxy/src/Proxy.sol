// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

// BoxV1: pehla logic contract
contract BoxV1 {
    uint256 internal value;   // slot 0
    address public owner;     // slot 1
    bool public initialized;  // slot 2

    // EIP-1967 implementation slot
    bytes32 internal constant IMPL_SLOT =
        0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;

    function initialize(uint256 _value) public {
        require(!initialized, "already initialized");
        initialized = true;
        owner = msg.sender;
        value = _value;
    }

    function store(uint256 _value) public {
        value = _value;
    }

    function retrieve() public view returns (uint256) {
        return value;
    }

    function version() public pure virtual returns (uint256) {
        return 1;
    }

    // UUPS: upgrade ka function logic contract mein hota hai
    function upgradeTo(address newImplementation) public {
        require(msg.sender == owner, "not owner");
        require(newImplementation != address(0), "zero address");
        bytes32 slot = IMPL_SLOT;
        assembly {
            sstore(slot, newImplementation)
        }
    }
}

// BoxV2: naya logic, purani storage waisi ki waisi, sirf naya function
contract BoxV2 is BoxV1 {
    function increment() public {
        value += 1;
    }

    function version() public pure override returns (uint256) {
        return 2;
    }
}

// SimpleProxy: data yahan rehta hai, code implementation se delegatecall hota hai
contract SimpleProxy {
    bytes32 internal constant IMPL_SLOT =
        0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;

    constructor(address implementation, bytes memory data) {
        bytes32 slot = IMPL_SLOT;
        assembly {
            sstore(slot, implementation)
        }
        if (data.length > 0) {
            (bool success, ) = implementation.delegatecall(data);
            require(success, "initialize failed");
        }
    }

    function getImplementation() public view returns (address impl) {
        bytes32 slot = IMPL_SLOT;
        assembly {
            impl := sload(slot)
        }
    }

    fallback() external payable {
        address impl = getImplementation();
        assembly {
            calldatacopy(0, 0, calldatasize())
            let result := delegatecall(gas(), impl, 0, calldatasize(), 0, 0)
            returndatacopy(0, 0, returndatasize())
            switch result
            case 0 { revert(0, returndatasize()) }
            default { return(0, returndatasize()) }
        }
    }

    receive() external payable {}
}