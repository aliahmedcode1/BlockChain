// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {WETH} from "../src/WETH.sol";

interface VmWeth {
    function deal(address account, uint256 newBalance) external;
    function prank(address msgSender) external;
    function expectRevert(bytes calldata revertData) external;
}

contract WETHTest {
    VmWeth constant vm = VmWeth(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);

    WETH weth;
    address alice = address(0xA11CE);
    address bob = address(0xB0B);

    function setUp() public {
        weth = new WETH();
        vm.deal(alice, 10 ether);
        vm.deal(bob, 10 ether);
    }

    function testDeposit() public {
        vm.prank(alice);
        weth.deposit{value: 1 ether}();
        require(weth.balanceOf(alice) == 1 ether, "alice weth");
        require(weth.totalSupply() == 1 ether, "supply");
        require(address(weth).balance == 1 ether, "contract eth");
    }

    function testWithdraw() public {
        vm.prank(alice);
        weth.deposit{value: 2 ether}();
        vm.prank(alice);
        weth.withdraw(1 ether);
        require(weth.balanceOf(alice) == 1 ether, "alice weth");
        require(weth.totalSupply() == 1 ether, "supply");
        require(alice.balance == 9 ether, "alice eth");
    }

    function testCannotWithdrawMoreThanBalance() public {
        vm.prank(alice);
        weth.deposit{value: 1 ether}();
        vm.prank(alice);
        vm.expectRevert(bytes("Not enough WETH"));
        weth.withdraw(2 ether);
    }

    function testTransfer() public {
        vm.prank(alice);
        weth.deposit{value: 1 ether}();
        vm.prank(alice);
        weth.transfer(bob, 0.4 ether);
        require(weth.balanceOf(alice) == 0.6 ether, "alice");
        require(weth.balanceOf(bob) == 0.4 ether, "bob");
    }

    function testApproveAndTransferFrom() public {
        vm.prank(alice);
        weth.deposit{value: 1 ether}();
        vm.prank(alice);
        weth.approve(bob, 0.5 ether);
        require(weth.allowance(alice, bob) == 0.5 ether, "allowance");
        // approve se balance kam nahi hota, sirf ijazat milti hai
        require(weth.balanceOf(alice) == 1 ether, "balance same after approve");
        vm.prank(bob);
        weth.transferFrom(alice, bob, 0.5 ether);
        require(weth.balanceOf(alice) == 0.5 ether, "alice after");
        require(weth.balanceOf(bob) == 0.5 ether, "bob after");
        require(weth.allowance(alice, bob) == 0, "allowance used");
    }

    function testReceiveWrapsETH() public {
        vm.prank(alice);
        (bool success, ) = address(weth).call{value: 1 ether}("");
        require(success, "send eth");
        require(weth.balanceOf(alice) == 1 ether, "wrapped");
    }

    function testOneToOne() public {
        vm.prank(alice);
        weth.deposit{value: 2 ether}();
        require(weth.balanceOf(alice) == 2 ether, "2 eth = 2 weth");
        vm.prank(alice);
        weth.withdraw(2 ether);
        require(weth.balanceOf(alice) == 0, "weth zero");
        require(alice.balance == 10 ether, "eth wapas");
    }
}