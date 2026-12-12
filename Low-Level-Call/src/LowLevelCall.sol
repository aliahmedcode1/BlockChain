// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

// Ye wo contract hai jis ko hum call karenge
contract Target {
    uint256 public num;
    address public sender;

    function setNum(uint256 _num) public payable {
        num = _num;
        sender = msg.sender;
    }

    receive() external payable {}
}

// Ye humara contract hai jo low-level call() use karta hai
contract Caller {
    // Pehle is contract me ETH dalo
    function deposit() public payable {}

    // 1) Sirf ETH bhejna call() se
    function sendEth(address _to, uint256 _amount) public {
        (bool success, ) = _to.call{value: _amount}("");
        require(success, "Call failed");
    }

    // 2) Doosre contract ka function chalana call() se
    function callSetNum(address _target, uint256 _num) public payable {
        bytes memory data = abi.encodeWithSignature("setNum(uint256)", _num);

        (bool success, ) = _target.call{value: msg.value}(data);
        require(success, "Call failed");
    }

    receive() external payable {}
}