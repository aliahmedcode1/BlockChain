// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {BoxV1, BoxV2, SimpleProxy} from "../src/Proxy.sol";

interface VmProxy {
    function prank(address msgSender) external;
    function expectRevert(bytes calldata revertData) external;
}

contract ProxyTest {
    VmProxy constant vm = VmProxy(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);

    BoxV1 boxV1;
    SimpleProxy proxy;

    function setUp() public {
        boxV1 = new BoxV1();
        bytes memory data = abi.encodeCall(BoxV1.initialize, (10));
        proxy = new SimpleProxy(address(boxV1), data);
    }

    function testProxyStoresDataInProxy() public view {
        require(BoxV1(address(proxy)).retrieve() == 10, "proxy value");
        require(BoxV1(address(proxy)).version() == 1, "version 1");
        require(proxy.getImplementation() == address(boxV1), "impl V1");
        require(boxV1.retrieve() == 0, "logic has no data");
    }

    function testUpgradeToV2KeepsData() public {
        BoxV2 boxV2 = new BoxV2();

        BoxV1(address(proxy)).upgradeTo(address(boxV2));

        require(proxy.getImplementation() == address(boxV2), "impl V2");
        require(BoxV2(address(proxy)).retrieve() == 10, "data kept");
        require(BoxV2(address(proxy)).version() == 2, "version 2");

        BoxV2(address(proxy)).increment();
        require(BoxV2(address(proxy)).retrieve() == 11, "incremented");
    }

    function testNonOwnerCannotUpgrade() public {
        BoxV2 boxV2 = new BoxV2();

        vm.prank(address(0xBEEF));
        vm.expectRevert(bytes("not owner"));
        BoxV1(address(proxy)).upgradeTo(address(boxV2));
    }
}