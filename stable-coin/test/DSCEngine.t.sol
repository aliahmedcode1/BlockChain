// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {DecentralizedStableCoin} from "../src/DecentralizedStableCoin.sol";
import {DSCEngine} from "../src/DSCEngine.sol";
import {MockERC20} from "../src/MockERC20.sol";

interface VmDsc {
    function prank(address msgSender) external;
    function startPrank(address msgSender) external;
    function stopPrank() external;
    function expectRevert(bytes calldata revertData) external;
}

contract DSCEngineTest {
    VmDsc constant vm = VmDsc(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);

    DecentralizedStableCoin dsc;
    DSCEngine engine;
    MockERC20 weth;
    MockERC20 wbtc;

    address user = address(0xA11CE);
    address liquidator = address(0xB0B);

    uint256 constant ETH_PRICE = 2000e18; // $2,000
    uint256 constant BTC_PRICE = 40000e18; // $40,000

    function setUp() public {
        weth = new MockERC20("Wrapped Ether", "WETH");
        wbtc = new MockERC20("Wrapped BTC", "WBTC");
        dsc = new DecentralizedStableCoin();

        address[] memory tokens = new address[](2);
        tokens[0] = address(weth);
        tokens[1] = address(wbtc);
        uint256[] memory prices = new uint256[](2);
        prices[0] = ETH_PRICE;
        prices[1] = BTC_PRICE;

        engine = new DSCEngine(tokens, prices, address(dsc));
        dsc.transferOwnership(address(engine));

        weth.mint(user, 10 ether);
        weth.mint(liquidator, 10 ether);
    }

    function testGetUsdValue() public view {
        // 1 WETH at $2,000 = $2,000
        require(engine.getUsdValue(address(weth), 1 ether) == 2000e18, "usd value");
        // $2,000 mein 1 WETH aata hai
        require(engine.getTokenAmountFromUsd(address(weth), 2000e18) == 1 ether, "token amount");
    }

    function testDepositAndMint() public {
        vm.startPrank(user);
        weth.approve(address(engine), 2 ether);
        engine.depositCollateralAndMintDsc(address(weth), 2 ether, 500e18);
        vm.stopPrank();

        require(dsc.balanceOf(user) == 500e18, "dsc balance");
        // Collateral $4,000, debt 500, health factor = 4000 x 50% / 500 = 4
        require(engine.getHealthFactor(user) == 4e18, "health factor 4");
    }

    function testCannotMintTooMuch() public {
        vm.startPrank(user);
        weth.approve(address(engine), 1 ether);
        engine.depositCollateral(address(weth), 1 ether);
        // $2,000 collateral par max 1,000 DSC, 1,500 mangna fail hoga
        vm.expectRevert(bytes("health factor broken"));
        engine.mintDsc(1500e18);
        vm.stopPrank();
    }

    function testBurnAndRedeem() public {
        vm.startPrank(user);
        weth.approve(address(engine), 2 ether);
        engine.depositCollateralAndMintDsc(address(weth), 2 ether, 500e18);

        dsc.approve(address(engine), 500e18);
        engine.redeemCollateralForDsc(address(weth), 2 ether, 500e18);
        vm.stopPrank();

        require(dsc.balanceOf(user) == 0, "dsc burned");
        require(weth.balanceOf(user) == 10 ether, "collateral wapas");
    }

    function testLiquidation() public {
        // User: 2 ETH ($4,000) par 500 DSC
        vm.startPrank(user);
        weth.approve(address(engine), 2 ether);
        engine.depositCollateralAndMintDsc(address(weth), 2 ether, 500e18);
        vm.stopPrank();

        // Liquidator ke paas DSC hona chahiye debt pay karne ke liye
        vm.startPrank(liquidator);
        weth.approve(address(engine), 5 ether);
        engine.depositCollateralAndMintDsc(address(weth), 5 ether, 500e18);
        vm.stopPrank();

        // ETH gir gaya: $2,000 se $400. User collateral $800, HF = 800 x 50% / 500 = 0.8
        engine.setPrice(address(weth), 400e18);
        require(engine.getHealthFactor(user) == 0.8e18, "hf 0.8 liquidatable");

        // Liquidator 200 DSC debt pay karta hai, badle mein $220 ka ETH = 0.55 ETH
        vm.startPrank(liquidator);
        dsc.approve(address(engine), 200e18);
        engine.liquidate(address(weth), user, 200e18);
        vm.stopPrank();

        require(engine.getCollateralBalanceOfUser(user, address(weth)) == 1.45 ether, "user collateral bacha");
        (uint256 debtLeft, ) = engine.getAccountInformation(user);
        require(debtLeft == 300e18, "debt 300 bacha");
    }
}