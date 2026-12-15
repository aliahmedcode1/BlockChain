// SPDX-License-Identifier: MIT
pragma solidity ^0.8.31;

import {EscrowV1} from "../src/EscrowV1.sol";
import {EscrowV2} from "../src/EscrowV2.sol";

interface Vm {
    function startBroadcast() external;
    function stopBroadcast() external;
    function envAddress(string calldata) external returns (address);
}

contract UpgradeEscrow {
    Vm constant vm = Vm(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);

    function run() external {
        address proxy = vm.envAddress("PROXY_ADDRESS");
        vm.startBroadcast();
        EscrowV2 implV2 = new EscrowV2();
        EscrowV1(proxy).upgradeToAndCall(address(implV2), "");
        vm.stopBroadcast();
    }
}