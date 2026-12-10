// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {DecentralizedStableCoin} from "../src/DecentralizedStableCoin.sol";
import {DSCEngine} from "../src/DSCEngine.sol";
import {MockERC20} from "./mocks/MockERC20.sol";
import {MockV3Aggregator} from "./mocks/MockV3Aggregator.sol";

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
    MockV3Aggregator ethUsdPriceFeed;
    MockV3Aggregator btcUsdPriceFeed;

    address user = address(0xA11CE);
    address liquidator = address(0xB0B);

    uint256 constant AMOUNT_COLLATERAL = 10 ether;
    uint256 constant STARTING_ERC20_BALANCE = 10 ether;

    function setUp() public {
        ethUsdPriceFeed = new MockV3Aggregator(8, 2000e8);
        btcUsdPriceFeed = new MockV3Aggregator(8, 1000e8);
        weth = new MockERC20("Wrapped Ether", "WETH");
        wbtc = new MockERC20("Wrapped Bitcoin", "WBTC");

        address[] memory tokenAddresses = new address[](2);
        address[] memory priceFeedAddresses = new address[](2);
        tokenAddresses[0] = address(weth);
        tokenAddresses[1] = address(wbtc);
        priceFeedAddresses[0] = address(ethUsdPriceFeed);
        priceFeedAddresses[1] = address(btcUsdPriceFeed);

        dsc = new DecentralizedStableCoin();
        engine = new DSCEngine(tokenAddresses, priceFeedAddresses, address(dsc));
        dsc.transferOwnership(address(engine));

        weth.mint(user, STARTING_ERC20_BALANCE);
        weth.mint(liquidator, STARTING_ERC20_BALANCE);
    }

    function testGetUsdValue() public view {
        uint256 ethAmount = 15e18;
        uint256 expectedUsd = 30000e18;
        uint256 actualUsd = engine.getUsdValue(address(weth), ethAmount);
        require(actualUsd == expectedUsd, "usd value");
    }

    function testGetTokenAmountFromUsd() public view {
        uint256 usdAmount = 100 ether;
        uint256 expectedWeth = 0.05 ether;
        uint256 actualWeth = engine.getTokenAmountFromUsd(address(weth), usdAmount);
        require(actualWeth == expectedWeth, "token amount");
    }

    function testRevertsIfCollateralZero() public {
        vm.startPrank(user);
        weth.approve(address(engine), AMOUNT_COLLATERAL);
        vm.expectRevert(abi.encodeWithSelector(DSCEngine.DSCEngine__NeedsMoreThanZero.selector));
        engine.depositCollateral(address(weth), 0);
        vm.stopPrank();
    }

    function testDepositCollateralAndMintDsc() public {
        vm.startPrank(user);
        weth.approve(address(engine), AMOUNT_COLLATERAL);
        engine.depositCollateralAndMintDsc(address(weth), AMOUNT_COLLATERAL, 100 ether);
        vm.stopPrank();

        require(dsc.balanceOf(user) == 100 ether, "dsc balance");
        (uint256 totalDscMinted, uint256 collateralValueInUsd) = engine.getAccountInformation(user);
        require(totalDscMinted == 100 ether, "debt");
        require(collateralValueInUsd == 20000 ether, "collateral usd");
        require(engine.getHealthFactor(user) == 100 ether, "health factor");
    }

    function testCannotMintTooMuch() public {
        vm.startPrank(user);
        weth.approve(address(engine), AMOUNT_COLLATERAL);
        engine.depositCollateral(address(weth), AMOUNT_COLLATERAL);
        vm.expectRevert(
            abi.encodeWithSelector(DSCEngine.DSCEngine__BreaksHealthFactor.selector, 909090909090909090)
        );
        engine.mintDsc(11000 ether);
        vm.stopPrank();
    }

    function testBurnDscAndRedeemCollateral() public {
        vm.startPrank(user);
        weth.approve(address(engine), AMOUNT_COLLATERAL);
        engine.depositCollateralAndMintDsc(address(weth), AMOUNT_COLLATERAL, 100 ether);
        dsc.approve(address(engine), 100 ether);
        engine.redeemCollateralForDsc(address(weth), AMOUNT_COLLATERAL, 100 ether);
        vm.stopPrank();

        require(dsc.balanceOf(user) == 0, "dsc burned");
        require(weth.balanceOf(user) == STARTING_ERC20_BALANCE, "collateral back");
    }

    function testLiquidation() public {
        vm.startPrank(user);
        weth.approve(address(engine), AMOUNT_COLLATERAL);
        engine.depositCollateralAndMintDsc(address(weth), AMOUNT_COLLATERAL, 100 ether);
        vm.stopPrank();

        vm.startPrank(liquidator);
        weth.approve(address(engine), AMOUNT_COLLATERAL);
        engine.depositCollateralAndMintDsc(address(weth), AMOUNT_COLLATERAL, 100 ether);
        vm.stopPrank();

        ethUsdPriceFeed.updateAnswer(18e8);
        require(engine.getHealthFactor(user) == 0.9 ether, "health factor 0.9");

        weth.mint(liquidator, AMOUNT_COLLATERAL);
        vm.startPrank(liquidator);
        weth.approve(address(engine), AMOUNT_COLLATERAL);
        engine.depositCollateral(address(weth), AMOUNT_COLLATERAL);
        dsc.approve(address(engine), 100 ether);
        uint256 liquidatorWethBefore = weth.balanceOf(liquidator);
        engine.liquidate(address(weth), user, 100 ether);
        vm.stopPrank();

        uint256 debtToCover = 100 ether;
        uint256 tokenAmount = (debtToCover * 1e18) / (18e8 * 1e10);
        uint256 expectedBonus = tokenAmount + (tokenAmount * 10 / 100);
        require(weth.balanceOf(liquidator) == liquidatorWethBefore + expectedBonus, "liquidator bonus");
    }
}