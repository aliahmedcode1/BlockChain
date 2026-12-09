// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Logic, Caller} from "../src/CallDelegateCall.sol";

// Sirf test mein ETH dene ke liye chhota sa cheatcode interface
interface Vm {
    function deal(address account, uint256 newBalance) external;
}

contract CallDelegateCallTest {
    Vm constant vm = Vm(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);

    Logic logic;
    Caller caller;

    function setUp() public {
        logic = new Logic();
        caller = new Caller();
        vm.deal(address(this), 10 ether);
    }

    // call(): Logic ki storage change hogi, Caller ki nahi
    function testCall() public {
        caller.callSetVars{value: 1 ether}(address(logic), 10);

        require(logic.num() == 10, "logic num");
        require(logic.sender() == address(caller), "logic sender");
        require(logic.value() == 1 ether, "logic value");
        require(address(logic).balance == 1 ether, "logic balance");
        require(caller.num() == 0, "caller num unchanged");
    }

    // delegatecall(): Caller ki storage change hogi, Logic ki nahi
    function testDelegateCall() public {
        caller.delegateSetVars{value: 1 ether}(address(logic), 20);

        require(caller.num() == 20, "caller num");
        require(caller.sender() == address(this), "caller sender");
        require(caller.value() == 1 ether, "caller value");
        require(address(caller).balance == 1 ether, "caller balance");
        require(logic.num() == 0, "logic num unchanged");
        require(address(logic).balance == 0, "logic balance unchanged");
    }
}