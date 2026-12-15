// SPDX-License-Identifier: MIT
pragma solidity ^0.8.31;

import {EscrowV1} from "./EscrowV1.sol";

contract EscrowV2 is EscrowV1 {
    uint256 public totalReleased;
    uint256 public totalRefunded;

    function version() external pure override returns (uint256) {
        return 2;
    }

    function releaseFunds(uint256 id) external override {
        Deal storage deal = deals[id];
        require(msg.sender == deal.buyer, "Only buyer");
        require(deal.state == State.Accepted || deal.state == State.Funded, "Cannot release");
        deal.state = State.Released;
        totalReleased += deal.amount;
        _payout(deal.seller, deal.amount);
        emit Released(id, deal.seller, deal.amount);
    }
}