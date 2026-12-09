// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

// B contract: is ka code chalega
contract Logic {
    uint256 public num;      // slot 0
    address public sender;   // slot 1
    uint256 public value;    // slot 2

    function setVars(uint256 _num) public payable {
        num = _num;
        sender = msg.sender;
        value = msg.value;
    }

    function getBalance() public view returns (uint256) {
        return address(this).balance;
    }
}

// A contract: ye call aur delegatecall karega
// Storage layout Logic jaisa hi rakha hai: num, sender, value
contract Caller {
    uint256 public num;      // slot 0
    address public sender;   // slot 1
    uint256 public value;    // slot 2

    // 1) call(): B ka code, B ki storage change hogi
    function callSetVars(address _target, uint256 _num) public payable {
        (bool success, ) = _target.call{value: msg.value}(
            abi.encodeWithSignature("setVars(uint256)", _num)
        );
        require(success, "call failed");
    }

    // 2) delegatecall(): B ka code, lekin A ki storage change hogi
    function delegateSetVars(address _target, uint256 _num) public payable {
        (bool success, ) = _target.delegatecall(
            abi.encodeWithSignature("setVars(uint256)", _num)
        );
        require(success, "delegatecall failed");
    }

    function getBalance() public view returns (uint256) {
        return address(this).balance;
    }
}