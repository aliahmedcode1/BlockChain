// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IVRFConsumer {
    function rawFulfillRandomWords(uint256 requestId, uint256[] calldata randomWords) external;
}

contract VRFCoordinatorV2_5Mock {
    uint256 public nextRequestId = 1;
    mapping(uint256 => address) public requestToConsumer;

    event RandomWordsRequested(uint256 indexed requestId, address indexed consumer);

    function requestRandomWords(
        bytes32,
        uint256,
        uint16,
        uint32,
        uint32
    ) external returns (uint256 requestId) {
        requestId = nextRequestId++;
        requestToConsumer[requestId] = msg.sender;
        emit RandomWordsRequested(requestId, msg.sender);
    }

    function fulfillRandomWords(uint256 requestId, address consumer, uint256[] calldata randomWords) external {
        IVRFConsumer(consumer).rawFulfillRandomWords(requestId, randomWords);
    }
}