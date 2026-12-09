// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IVRFConsumer {
    function fulfillRandomWords(uint256 requestId, uint256[] calldata randomWords) external;
}

// Learning mock: asal mein ye Chainlink VRF Coordinator hota hai,
// jo verifiable random number la kar deta hai. block.timestamp se cheat ho sakta hai.
contract MockVRFCoordinator {
    uint256 public nextRequestId = 1;
    mapping(uint256 => address) public consumers;

    event RandomWordsRequested(uint256 indexed requestId, address indexed consumer);

    function requestRandomWords() external returns (uint256 requestId) {
        requestId = nextRequestId++;
        consumers[requestId] = msg.sender;
        emit RandomWordsRequested(requestId, msg.sender);
    }

    // Test mein hum khud random word dete hain, asal mein Chainlink deta hai
    function fulfill(uint256 requestId, uint256 randomWord) external {
        address consumer = consumers[requestId];
        require(consumer != address(0), "unknown request");
        uint256[] memory randomWords = new uint256[](1);
        randomWords[0] = randomWord;
        IVRFConsumer(consumer).fulfillRandomWords(requestId, randomWords);
    }
}