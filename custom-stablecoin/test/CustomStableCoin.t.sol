// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {CustomStableCoin} from "../src/CustomStableCoin.sol";
import {CustomStableEngine} from "../src/CustomStableEngine.sol";
import {MockERC20} from "../src/MockERC20.sol";

interface VmCustom {
    function prank(address msgSender) external;
    function startPrank(address msgSender) external;
    function stopPrank() external;
    function expectRevert(bytes calldata revertData) external;
}

contract CustomStableCoinTest {
    VmCustom constant vm = VmCustom(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);

    CustomStableCoin stable;
    CustomStableEngine engine;
    MockERC20 weth;

    address user = address(0xA11CE);
    address liquidator = address(0xB0B);

    function setUp() public {
        weth = new MockERC20("Wrapped Ether", "WETH");
        // Custom naam aur symbol: ye tum apna rakh sakte ho
        stable = new CustomStableCoin("Ali USD", "AUSD");

        address[] memory tokens = new address[](1);
        tokens[0] = address(weth);
        uint256[] memory prices = new uint256[](1);
        prices[0] = 2000e18; // ETH $2,000

        // Custom settings: threshold 75, liquidation bonus 5%
        engine = new CustomStableEngine(tokens, prices, address(stable), 75, 5);
        stable.transferOwnership(address(engine));

        weth.mint(user, 10 ether);
        weth.mint(liquidator, 10 ether);
    }

    function testCustomNameAndSettings() public view {
        require(keccak256(bytes(stable.name())) == keccak256(bytes("Ali USD")), "name");
        require(keccak256(bytes(stable.symbol())) == keccak256(bytes("AUSD")), "symbol");
        require(engine.liquidationThreshold() == 75, "threshold");
        require(engine.liquidationBonus() == 5, "bonus");
    }

    function testCustomThresholdMint() public {
        vm.startPrank(user);
        weth.approve(address(engine), 2 ether);
        // Collateral $4,000, threshold 75% matlab max $3,000 mint ho sakta hai
        engine.depositCollateralAndMintStable(address(weth), 2 ether, 1000e18);
        vm.stopPrank();

        require(stable.balanceOf(user) == 1000e18, "balance");
        // HF = 4000 x 75% / 1000 = 3
        require(engine.getHealthFactor(user) == 3e18, "hf 3");
    }

    function testCannotMintTooMuch() public {
        vm.startPrank(user);
        weth.approve(address(engine), 1 ether);
        engine.depositCollateral(address(weth), 1 ether);
        // $2,000 x 75% = max 1,500, is se zyada fail
        vm.expectRevert(bytes("health factor broken"));
        engine.mintStable(1600e18);
        vm.stopPrank();
    }

    function testCustomLiquidationBonus() public {
        vm.startPrank(user);
        weth.approve(address(engine), 2 ether);
        engine.depositCollateralAndMintStable(address(weth), 2 ether, 1000e18);
        vm.stopPrank();

        vm.startPrank(liquidator);
        weth.approve(address(engine), 5 ether);
        engine.depositCollateralAndMintStable(address(weth), 5 ether, 500e18);
        vm.stopPrank();

        // ETH $600 par gira. User collateral $1,200, HF = 1200 x 75% / 1000 = 0.9
        engine.setPrice(address(weth), 600e18);
        require(engine.getHealthFactor(user) == 0.9e18, "hf 0.9");

        // Liquidator 200 debt pay karega, bonus 5% matlab $210 ka ETH = 0.35 ETH
        vm.startPrank(liquidator);
        stable.approve(address(engine), 200e18);
        engine.liquidate(address(weth), user, 200e18);
        vm.stopPrank();

        // 1 wei ka farq rounding ki wajah se hai
        require(engine.getCollateralBalanceOfUser(user, address(weth)) == 1.65 ether + 1, "collateral bacha");
        (uint256 debtLeft, ) = engine.getAccountInformation(user);
        require(debtLeft == 800e18, "debt bacha");
    }

    function testAddCollateral() public {
        MockERC20 wbtc = new MockERC20("Wrapped BTC", "WBTC");
        engine.addCollateral(address(wbtc), 40000e18);
        require(engine.getUsdValue(address(wbtc), 1 ether) == 40000e18, "wbtc value");
    }
}