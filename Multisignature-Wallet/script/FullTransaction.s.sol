// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {MultiSigWallet} from "../src/MultiSigWallet.sol";

interface Vm {
    function startBroadcast(uint256) external;
    function stopBroadcast() external;
}

contract FullTransaction {
    Vm constant vm = Vm(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);

    uint256 owner1Key = 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80;
    uint256 owner2Key = 0x59c6995e998f97a5a0044966f0945389dc9e86dae88c7a8412f4603b6b78690d;

    function run() external {
        address owner1 = 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266;
        address owner2 = 0x70997970C51812dc3A010C7d01b50e0d17dc79C8;
        address owner3 = 0x3C44CdDdB6a900fa2b585dd299e03d12FA4293BC;

        address[] memory owners = new address[](3);
        owners[0] = owner1;
        owners[1] = owner2;
        owners[2] = owner3;

        vm.startBroadcast(owner1Key);
        MultiSigWallet wallet = new MultiSigWallet(owners, 2);
        (bool sent, ) = address(wallet).call{value: 1 ether}("");
        require(sent, "fund failed");
        wallet.submitTransaction(owner2, 0.1 ether, "");
        wallet.confirmTransaction(0);
        vm.stopBroadcast();

        vm.startBroadcast(owner2Key);
        wallet.confirmTransaction(0);
        vm.stopBroadcast();

        vm.startBroadcast(owner1Key);
        wallet.executeTransaction(0);
        vm.stopBroadcast();
    }
}