// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {EIP712Demo} from "../src/EIP712Demo.sol";

interface Vm {
    function startBroadcast() external;
    function stopBroadcast() external;
}

contract Deploy {
    Vm constant vm = Vm(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);

    function run() external returns (EIP712Demo) {
        vm.startBroadcast();
        EIP712Demo demo = new EIP712Demo();
        vm.stopBroadcast();
        return demo;
    }
}