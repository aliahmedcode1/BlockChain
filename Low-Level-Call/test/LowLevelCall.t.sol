// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Target, Caller} from "../src/LowLevelCall.sol";

interface VmScript {
    function startBroadcast() external;
    function stopBroadcast() external;
}

contract Deploy {
    VmScript constant vm = VmScript(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);

    function run() external returns (Target target, Caller caller) {
        vm.startBroadcast();
        target = new Target();
        caller = new Caller();
        vm.stopBroadcast();
    }
}