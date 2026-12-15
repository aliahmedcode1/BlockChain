// SPDX-License-Identifier: MIT
pragma solidity ^0.8.31;

import {EscrowV1} from "../src/EscrowV1.sol";
import {EscrowV2} from "../src/EscrowV2.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

interface Vm {
    function deal(address, uint256) external;
    function prank(address) external;
    function expectRevert() external;
}

contract EscrowTest {
    Vm constant vm = Vm(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);
    EscrowV1 escrow;
    address owner = address(0x0A11);
    address buyer = address(0xB1);
    address seller = address(0x5E11);
    address arbitrator = address(0xA9B1);

    function setUp() public {
        EscrowV1 impl = new EscrowV1();
        bytes memory data = abi.encodeWithSignature("initialize(address)", owner);
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), data);
        escrow = EscrowV1(address(proxy));
        vm.deal(buyer, 10 ether);
    }

    function createAndFund() internal returns (uint256 id) {
        vm.prank(buyer);
        id = escrow.createEscrow(seller, arbitrator);
        vm.prank(buyer);
        escrow.deposit{value: 1 ether}(id);
    }

    function testCreateDepositAcceptRelease() public {
        uint256 id = createAndFund();
        vm.prank(seller);
        escrow.acceptEscrow(id);
        uint256 before = seller.balance;
        vm.prank(buyer);
        escrow.releaseFunds(id);
        require(seller.balance == before + 1 ether, "seller paid");
    }

    function testOnlyBuyerCanRelease() public {
        uint256 id = createAndFund();
        vm.prank(seller);
        escrow.acceptEscrow(id);
        vm.prank(seller);
        vm.expectRevert();
        escrow.releaseFunds(id);
    }

    function testDisputeResolveToSeller() public {
        uint256 id = createAndFund();
        vm.prank(buyer);
        escrow.raiseDispute(id);
        uint256 before = seller.balance;
        vm.prank(arbitrator);
        escrow.resolveDispute(id, true);
        require(seller.balance == before + 1 ether, "seller paid by arbitrator");
    }

    function testDisputeResolveRefundBuyer() public {
        uint256 id = createAndFund();
        vm.prank(seller);
        escrow.raiseDispute(id);
        uint256 before = buyer.balance;
        vm.prank(arbitrator);
        escrow.resolveDispute(id, false);
        require(buyer.balance == before + 1 ether, "buyer refunded");
    }

    function testRefundBuyer() public {
        uint256 id = createAndFund();
        uint256 before = buyer.balance;
        vm.prank(seller);
        escrow.refundBuyer(id);
        require(buyer.balance == before + 1 ether, "buyer refunded");
    }

    function testUpgradeToV2KeepsDeal() public {
        uint256 id = createAndFund();
        require(escrow.version() == 1, "v1");
        EscrowV2 implV2 = new EscrowV2();
        vm.prank(owner);
        escrow.upgradeToAndCall(address(implV2), "");
        EscrowV2 escrowV2 = EscrowV2(address(escrow));
        require(escrowV2.version() == 2, "v2");
        (, , , uint256 amount, ) = escrowV2.getDeal(id);
        require(amount == 1 ether, "deal preserved");
        vm.prank(seller);
        escrowV2.acceptEscrow(id);
        vm.prank(buyer);
        escrowV2.releaseFunds(id);
        require(escrowV2.totalReleased() == 1 ether, "total released");
    }

    function testOnlyOwnerCanUpgrade() public {
        EscrowV2 implV2 = new EscrowV2();
        vm.prank(buyer);
        vm.expectRevert();
        escrow.upgradeToAndCall(address(implV2), "");
    }
}