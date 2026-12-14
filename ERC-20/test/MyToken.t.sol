// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {MyToken} from "../src/MyToken.sol";

interface Vm {
    function prank(address) external;
    function expectRevert() external;
}

contract MyTokenTest {
    Vm constant vm = Vm(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);
    MyToken token;
    address ali = address(0xA11);
    address sara = address(0x5A9A);

    function setUp() public {
        token = new MyToken(1000 ether);
        token.transfer(ali, 500 ether);
    }

    function testInitialSupply() public view {
        require(token.totalSupply() == 1000 ether, "supply");
        require(token.balanceOf(ali) == 500 ether, "ali balance");
    }

    function testTransfer() public {
        vm.prank(ali);
        token.transfer(sara, 100 ether);
        require(token.balanceOf(ali) == 400 ether, "ali after");
        require(token.balanceOf(sara) == 100 ether, "sara after");
    }

    function testApproveDoesNotChangeBalance() public {
        vm.prank(ali);
        token.approve(sara, 150 ether);
        require(token.balanceOf(ali) == 500 ether, "balance same");
        require(token.allowance(ali, sara) == 150 ether, "allowance");
    }

    function testTransferFrom() public {
        vm.prank(ali);
        token.approve(sara, 150 ether);
        vm.prank(sara);
        token.transferFrom(ali, sara, 60 ether);
        require(token.balanceOf(ali) == 440 ether, "ali 440");
        require(token.allowance(ali, sara) == 90 ether, "allowance 90");
        require(token.balanceOf(sara) == 60 ether, "sara 60");
    }

    function testTransferFromWithoutAllowanceReverts() public {
        vm.prank(sara);
        vm.expectRevert();
        token.transferFrom(ali, sara, 10 ether);
    }

    function testTransferMoreThanBalanceReverts() public {
        vm.prank(ali);
        vm.expectRevert();
        token.transfer(sara, 600 ether);
    }
}
