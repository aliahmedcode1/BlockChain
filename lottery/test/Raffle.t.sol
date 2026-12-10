// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Raffle} from "../src/Raffle.sol";
import {VRFCoordinatorV2_5Mock} from "../src/VRFCoordinatorV2_5Mock.sol";

interface VmRaffle {
    function deal(address account, uint256 newBalance) external;
    function prank(address msgSender) external;
    function warp(uint256 newTimestamp) external;
    function roll(uint256 newHeight) external;
    function expectRevert(bytes calldata revertData) external;
}

contract RaffleTest {
    VmRaffle constant vm = VmRaffle(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);

    Raffle raffle;
    VRFCoordinatorV2_5Mock coordinator;

    uint256 constant ENTRANCE_FEE = 0.01 ether;
    uint256 constant INTERVAL = 30;
    bytes32 constant GAS_LANE = 0x787d74caea10b2b357790d5b5247c2f63d1d91572a9846f780606e4d953677ae;
    uint256 constant SUBSCRIPTION_ID = 1;
    uint32 constant CALLBACK_GAS_LIMIT = 500000;

    address alice = address(0xA11CE);
    address bob = address(0xB0B);
    address charlie = address(0xC0FFEE);

    function setUp() public {
        coordinator = new VRFCoordinatorV2_5Mock();
        raffle = new Raffle(ENTRANCE_FEE, INTERVAL, address(coordinator), GAS_LANE, SUBSCRIPTION_ID, CALLBACK_GAS_LIMIT);
        vm.deal(alice, 10 ether);
        vm.deal(bob, 10 ether);
        vm.deal(charlie, 10 ether);
    }

    function testRaffleInitializesInOpenState() public view {
        require(raffle.getRaffleState() == Raffle.RaffleState.OPEN, "not open");
        require(raffle.getEntranceFee() == ENTRANCE_FEE, "fee");
    }

    function testRaffleRevertsWhenYouDontPayEnough() public {
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(Raffle.Raffle__SendMoreToEnterRaffle.selector));
        raffle.enterRaffle{value: 0}();
    }

    function testRaffleRecordsPlayerWhenTheyEnter() public {
        vm.prank(alice);
        raffle.enterRaffle{value: ENTRANCE_FEE}();
        require(raffle.getPlayer(0) == alice, "player");
        require(raffle.getNumberOfPlayers() == 1, "count");
    }

    function testCheckUpkeepReturnsFalseIfItHasNoBalance() public {
        vm.warp(block.timestamp + INTERVAL + 1);
        vm.roll(block.number + 1);
        (bool upkeepNeeded,) = raffle.checkUpkeep("");
        require(!upkeepNeeded, "upkeep");
    }

    function testPerformUpkeepRevertsIfCheckUpkeepIsFalse() public {
        vm.expectRevert(
            abi.encodeWithSelector(Raffle.Raffle__UpkeepNotNeeded.selector, 0, 0, uint256(Raffle.RaffleState.OPEN))
        );
        raffle.performUpkeep("");
    }

    function testPerformUpkeepUpdatesRaffleStateAndEmitsRequestId() public {
        vm.prank(alice);
        raffle.enterRaffle{value: ENTRANCE_FEE}();
        vm.warp(block.timestamp + INTERVAL + 1);
        vm.roll(block.number + 1);
        raffle.performUpkeep("");
        require(raffle.getRaffleState() == Raffle.RaffleState.CALCULATING, "calculating");
    }

    function testFulfillRandomWordsPicksAWinnerResetsAndSendsMoney() public {
        vm.prank(alice);
        raffle.enterRaffle{value: ENTRANCE_FEE}();
        vm.prank(bob);
        raffle.enterRaffle{value: ENTRANCE_FEE}();
        vm.prank(charlie);
        raffle.enterRaffle{value: ENTRANCE_FEE}();

        uint256 startingTimeStamp = raffle.getLastTimeStamp();
        uint256 bobStartingBalance = bob.balance;

        vm.warp(block.timestamp + INTERVAL + 1);
        vm.roll(block.number + 1);
        raffle.performUpkeep("");

        uint256[] memory randomWords = new uint256[](1);
        randomWords[0] = 7;
        coordinator.fulfillRandomWords(1, address(raffle), randomWords);

        require(raffle.getRecentWinner() == bob, "winner");
        require(raffle.getRaffleState() == Raffle.RaffleState.OPEN, "open again");
        require(raffle.getNumberOfPlayers() == 0, "players reset");
        require(raffle.getLastTimeStamp() > startingTimeStamp, "timestamp");
        require(bob.balance == bobStartingBalance + ENTRANCE_FEE * 3, "prize");
    }
}