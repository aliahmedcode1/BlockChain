// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

// Logic contract: code yahan hai
contract Logic {
    uint256 public num;
    address public sender;
    uint256 public value;

    function setVars(uint256 _num) public payable {
        num = _num;
        sender = msg.sender;
        value = msg.value;
    }
}

// Caller contract: data yahan badlega
contract Caller {
    uint256 public num;
    address public sender;
    uint256 public value;

    event DelegateCallResult(bool success);

    // delegatecall: Logic ka code, Caller ka data
    function delegateSetVars(address logic, uint256 _num) public payable {
        (bool success, ) = logic.delegatecall(
            abi.encodeWithSignature("setVars(uint256)", _num)
        );
        require(success, "delegatecall failed");
        emit DelegateCallResult(success);
    }

    // call: Logic ka code, Logic ka data
    function callSetVars(address logic, uint256 _num) public payable {
        (bool success, ) = logic.call{value: msg.value}(
            abi.encodeWithSignature("setVars(uint256)", _num)
        );
        require(success, "call failed");
    }
}