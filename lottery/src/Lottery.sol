// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {MockVRFCoordinator} from "./MockVRFCoordinator.sol";

// Lottery / Raffle: log ETH daalte hain, random winner ko poora paisa milta hai.
contract Lottery {
    enum RaffleState {
        OPEN,
        CALCULATING
    }

    uint256 public immutable entranceFee;
    address public owner;
    MockVRFCoordinator public immutable coordinator;

    address payable[] public players;
    address public recentWinner;
    RaffleState public raffleState;

    event RaffleEntered(address indexed player);
    event WinnerPicked(address indexed winner, uint256 amount);

    constructor(uint256 _entranceFee, address _coordinator) {
        entranceFee = _entranceFee;
        owner = msg.sender;
        coordinator = MockVRFCoordinator(_coordinator);
        raffleState = RaffleState.OPEN;
    }

    function enterRaffle() public payable {
        require(msg.value >= entranceFee, "not enough ETH");
        require(raffleState == RaffleState.OPEN, "raffle not open");
        players.push(payable(msg.sender));
        emit RaffleEntered(msg.sender);
    }

    // Owner winner mangta hai, random number coordinator la kar dega
    function pickWinner() public returns (uint256 requestId) {
        require(msg.sender == owner, "only owner");
        require(raffleState == RaffleState.OPEN, "raffle not open");
        require(players.length > 0, "no players");
        raffleState = RaffleState.CALCULATING;
        requestId = coordinator.requestRandomWords();
    }

    // Sirf coordinator ye call kar sakta hai, random word ke saath
    function fulfillRandomWords(uint256, uint256[] calldata randomWords) external {
        require(msg.sender == address(coordinator), "only coordinator");
        require(raffleState == RaffleState.CALCULATING, "not calculating");

        uint256 winnerIndex = randomWords[0] % players.length;
        address payable winner = players[winnerIndex];
        recentWinner = winner;

        // Pehle state saaf karo, phir paisa bhejo (Checks-Effects-Interactions)
        players = new address payable[](0);
        raffleState = RaffleState.OPEN;

        uint256 amount = address(this).balance;
        (bool success, ) = winner.call{value: amount}("");
        require(success, "transfer failed");
        emit WinnerPicked(winner, amount);
    }

    function getPlayersLength() public view returns (uint256) {
        return players.length;
    }
}