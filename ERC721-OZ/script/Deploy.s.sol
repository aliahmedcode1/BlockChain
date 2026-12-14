// SPDX-License-Identifier: MIT
pragma solidity ^0.8.31;

import {MyNFT} from "../src/MyNFT.sol";

interface Vm {
    function startBroadcast() external;
    function stopBroadcast() external;
}

contract Deploy {
    Vm constant vm = Vm(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);

    function run() external returns (MyNFT) {
        vm.startBroadcast();
        MyNFT nft = new MyNFT();
        vm.stopBroadcast();
        return nft;
    }
}