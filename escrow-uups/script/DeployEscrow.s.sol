// SPDX-License-Identifier: MIT
pragma solidity ^0.8.31;

import {EscrowV1} from "../src/EscrowV1.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

interface Vm {
    function startBroadcast() external;
    function stopBroadcast() external;
    function envAddress(string calldata) external returns (address);
}

contract DeployEscrow {
    Vm constant vm = Vm(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);

    function run() external returns (address proxy) {
        address owner = vm.envAddress("OWNER_ADDRESS");
        vm.startBroadcast();
        EscrowV1 impl = new EscrowV1();
        bytes memory data = abi.encodeWithSignature("initialize(address)", owner);
        ERC1967Proxy erc1967Proxy = new ERC1967Proxy(address(impl), data);
        vm.stopBroadcast();
        return address(erc1967Proxy);
    }
}