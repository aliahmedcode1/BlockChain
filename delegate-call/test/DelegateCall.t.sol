// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Logic, Caller} from "../src/DelegateCall.sol";

interface Vm {
    function deal(address, uint256) external;
    function prank(address) external;
}

contract DelegateCallTest {
    Vm constant vm = Vm(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);
    Logic logic;
    Caller caller;
    address ali = address(0xA11);

    function setUp() public {
        logic = new Logic();
        caller = new Caller();
        vm.deal(ali, 10 ether);
    }

    function testDelegateCallChangesCallerData() public {
        vm.prank(ali);
        caller.delegateSetVars{value: 1 ether}(address(logic), 42);
        require(caller.num() == 42, "caller num 42");
        require(caller.sender() == ali, "sender ali");
        require(caller.value() == 1 ether, "value 1 ether");
    }

    function testDelegateCallDoesNotChangeLogicData() public {
        vm.prank(ali);
        caller.delegateSetVars{value: 1 ether}(address(logic), 42);
        require(logic.num() == 0, "logic num 0");
        require(logic.sender() == address(0), "logic sender zero");
    }

    function testCallChangesLogicData() public {
        vm.prank(ali);
        caller.callSetVars{value: 2 ether}(address(logic), 99);
        require(logic.num() == 99, "logic num 99");
        require(logic.sender() == address(caller), "sender caller");
        require(logic.value() == 2 ether, "value 2 ether");
        require(caller.num() == 0, "caller num 0");
    }
}