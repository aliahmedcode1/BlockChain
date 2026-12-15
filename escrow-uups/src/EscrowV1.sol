// SPDX-License-Identifier: MIT
pragma solidity ^0.8.31;

import {Initializable} from "@openzeppelin/contracts/proxy/utils/Initializable.sol";
import {UUPSUpgradeable} from "@openzeppelin/contracts/proxy/utils/UUPSUpgradeable.sol";

contract EscrowV1 is Initializable, UUPSUpgradeable {
    enum State { Created, Funded, Accepted, Released, Disputed, Refunded }

    struct Deal {
        address buyer;
        address seller;
        address arbitrator;
        uint256 amount;
        State state;
    }

    address public owner;
    uint256 public dealCount;
    mapping(uint256 => Deal) public deals;

    event EscrowCreated(uint256 indexed id, address buyer, address seller, address arbitrator);
    event Deposited(uint256 indexed id, uint256 amount);
    event Accepted(uint256 indexed id);
    event Released(uint256 indexed id, address seller, uint256 amount);
    event DisputeRaised(uint256 indexed id, address by);
    event DisputeResolved(uint256 indexed id, bool releasedToSeller);
    event Refunded(uint256 indexed id, address buyer, uint256 amount);

    modifier onlyOwner() {
        require(msg.sender == owner, "Not owner");
        _;
    }

    constructor() {
        _disableInitializers();
    }

    function initialize(address _owner) external initializer {
        require(_owner != address(0), "Zero owner");
        owner = _owner;
    }

    function _authorizeUpgrade(address) internal override onlyOwner {}

    function createEscrow(address seller, address arbitrator) external returns (uint256 id) {
        require(seller != address(0) && arbitrator != address(0), "Zero address");
        require(seller != msg.sender, "Seller is buyer");
        id = dealCount++;
        deals[id] = Deal(msg.sender, seller, arbitrator, 0, State.Created);
        emit EscrowCreated(id, msg.sender, seller, arbitrator);
    }

    function deposit(uint256 id) external payable {
        Deal storage deal = deals[id];
        require(msg.sender == deal.buyer, "Only buyer");
        require(deal.state == State.Created, "Not created state");
        require(msg.value > 0, "Zero amount");
        deal.amount = msg.value;
        deal.state = State.Funded;
        emit Deposited(id, msg.value);
    }

    function acceptEscrow(uint256 id) external {
        Deal storage deal = deals[id];
        require(msg.sender == deal.seller, "Only seller");
        require(deal.state == State.Funded, "Not funded");
        deal.state = State.Accepted;
        emit Accepted(id);
    }

    function releaseFunds(uint256 id) external virtual {
        Deal storage deal = deals[id];
        require(msg.sender == deal.buyer, "Only buyer");
        require(deal.state == State.Accepted || deal.state == State.Funded, "Cannot release");
        deal.state = State.Released;
        _payout(deal.seller, deal.amount);
        emit Released(id, deal.seller, deal.amount);
    }

    function raiseDispute(uint256 id) external {
        Deal storage deal = deals[id];
        require(msg.sender == deal.buyer || msg.sender == deal.seller, "Only buyer or seller");
        require(deal.state == State.Funded || deal.state == State.Accepted, "Cannot dispute");
        deal.state = State.Disputed;
        emit DisputeRaised(id, msg.sender);
    }

    function resolveDispute(uint256 id, bool releaseToSeller) external {
        Deal storage deal = deals[id];
        require(msg.sender == deal.arbitrator, "Only arbitrator");
        require(deal.state == State.Disputed, "Not disputed");
        if (releaseToSeller) {
            deal.state = State.Released;
            _payout(deal.seller, deal.amount);
            emit Released(id, deal.seller, deal.amount);
        } else {
            deal.state = State.Refunded;
            _payout(deal.buyer, deal.amount);
            emit Refunded(id, deal.buyer, deal.amount);
        }
        emit DisputeResolved(id, releaseToSeller);
    }

    function refundBuyer(uint256 id) external {
        Deal storage deal = deals[id];
        require(msg.sender == deal.seller || msg.sender == deal.arbitrator, "Only seller or arbitrator");
        require(deal.state == State.Funded || deal.state == State.Accepted, "Cannot refund");
        deal.state = State.Refunded;
        _payout(deal.buyer, deal.amount);
        emit Refunded(id, deal.buyer, deal.amount);
    }

    function getDeal(uint256 id) external view returns (address, address, address, uint256, State) {
        Deal storage deal = deals[id];
        return (deal.buyer, deal.seller, deal.arbitrator, deal.amount, deal.state);
    }

    function version() external pure virtual returns (uint256) {
        return 1;
    }

    function _payout(address to, uint256 amount) internal virtual {
        (bool success, ) = to.call{value: amount}("");
        require(success, "Payout failed");
    }

    uint256[48] private __gap;
}