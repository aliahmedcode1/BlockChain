// SPDX-License-Identifier: MIT
pragma solidity ^0.8.31;

import {MyNFT} from "../src/MyNFT.sol";

interface Vm {
    function prank(address) external;
    function expectRevert() external;
}

contract MyNFTTest {
    Vm constant vm = Vm(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);
    MyNFT nft;
    address ali = address(0xA11);
    address sara = address(0x5A9A);

    function setUp() public {
        nft = new MyNFT();
    }

    function testNameAndSymbol() public view {
        require(keccak256(bytes(nft.name())) == keccak256(bytes("My NFT")), "name");
        require(keccak256(bytes(nft.symbol())) == keccak256(bytes("MNFT")), "symbol");
    }

    function testMintNft() public {
        vm.prank(ali);
        uint256 tokenId = nft.mintNft("ipfs://token0");
        require(tokenId == 0, "first id 0");
        require(nft.ownerOf(0) == ali, "owner ali");
        require(nft.balanceOf(ali) == 1, "balance 1");
        require(keccak256(bytes(nft.tokenURI(0))) == keccak256(bytes("ipfs://token0")), "uri");
    }

    function testTokenIdsIncrease() public {
        vm.prank(ali);
        nft.mintNft("ipfs://a");
        vm.prank(sara);
        uint256 second = nft.mintNft("ipfs://b");
        require(second == 1, "second id 1");
        require(nft.getTokenCounter() == 2, "counter 2");
    }

    function testTransferNft() public {
        vm.prank(ali);
        nft.mintNft("ipfs://a");
        vm.prank(ali);
        nft.transferFrom(ali, sara, 0);
        require(nft.ownerOf(0) == sara, "sara owner");
        require(nft.balanceOf(ali) == 0, "ali 0");
    }

    function testApproveAndTransferFrom() public {
        vm.prank(ali);
        nft.mintNft("ipfs://a");
        vm.prank(ali);
        nft.approve(sara, 0);
        require(nft.getApproved(0) == sara, "approved");
        vm.prank(sara);
        nft.transferFrom(ali, sara, 0);
        require(nft.ownerOf(0) == sara, "transferred");
    }

    function testOwnerOfNonexistentReverts() public {
        vm.expectRevert();
        nft.ownerOf(99);
    }
}
    