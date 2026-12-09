// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Lottery} from "../src/Lottery.sol";
import {MockVRFCoordinator} from "../src/MockVRFCoordinator.sol";

interface VmLottery {
    function deal(address account, uint256 newBalance) external;
    function prank(address msgSender) external;
    function expectRevert(bytes calldata revertData) external;
}

contract LotteryTest {
    VmLottery constant vm = VmLottery(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);

    Lottery lottery;
    MockVRFCoordinator coordinator;

    address alice = address(0xA11CE);
    address bob = address(0xB0B);
    address charlie = address(0xC0FFEE);

    function setUp() public {
        coordinator = new MockVRFCoordinator();
        lottery = new Lottery(0.1 ether, address(coordinator));
        vm.deal(alice, 10 ether);
        vm.deal(bob, 10 ether);
        vm.deal(charlie, 10 ether);
    }

    function _enterAll() internal {
        vm.prank(alice);
        lottery.enterRaffle{value: 0.1 ether}();
        vm.prank(bob);
        lottery.enterRaffle{value: 0.1 ether}();
        vm.prank(charlie);
        lottery.enterRaffle{value: 0.1 ether}();
    }

    function testEnterRaffle() public {
        vm.prank(alice);
        lottery.enterRaffle{value: 0.1 ether}();
        require(lottery.getPlayersLength() == 1, "one player");
        require(address(lottery).balance == 0.1 ether, "pot");
    }

    function testCannotEnterWithLessETH() public {
        vm.prank(alice);
        vm.expectRevert(bytes("not enough ETH"));
        lottery.enterRaffle{value: 0.01 ether}();
    }

    function testWinnerGetsFullPot() public {
        _enterAll();
        uint256 requestId = lottery.pickWinner();

        // Random word 7, players 3 hain, winner index = 7 % 3 = 1, matlab bob
        coordinator.fulfill(requestId, 7);

        require(lottery.recentWinner() == bob, "bob winner");
        // Bob ne 0.1 diya, 0.3 jeeta, balance 10 - 0.1 + 0.3 = 10.2
        require(bob.balance == 10.2 ether, "bob balance");
        require(address(lottery).balance == 0, "pot empty");
        require(lottery.getPlayersLength() == 0, "players reset");
    }

    function testCannotEnterWhileCalculating() public {
        _enterAll();
        lottery.pickWinner();

        vm.prank(alice);
        vm.expectRevert(bytes("raffle not open"));
        lottery.enterRaffle{value: 0.1 ether}();
    }

    function testOnlyOwnerCanPickWinner() public {
        _enterAll();
        vm.prank(alice);
        vm.expectRevert(bytes("only owner"));
        lottery.pickWinner();
    }
}