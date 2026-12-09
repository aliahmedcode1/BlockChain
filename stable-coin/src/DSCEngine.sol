// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {DecentralizedStableCoin} from "./DecentralizedStableCoin.sol";

interface IERC20 {
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
    function transfer(address to, uint256 amount) external returns (bool);
}

// DSCEngine: asal dimagh. Collateral, mint, burn, health factor, liquidation.
// Learning version: price yahan setPrice se aati hai, asal DSC mein Chainlink se aati hai.
contract DSCEngine {
    uint256 private constant PRECISION = 1e18;
    uint256 private constant LIQUIDATION_THRESHOLD = 50; // 50% matlab 200% collateral
    uint256 private constant LIQUIDATION_BONUS = 10; // liquidator ko 10% bonus
    uint256 private constant MIN_HEALTH_FACTOR = 1e18;

    DecentralizedStableCoin private immutable i_dsc;
    address public owner;

    address[] private s_collateralTokens;
    mapping(address => uint256) private s_priceUsd; // token ki USD price, 18 decimals
    mapping(address => mapping(address => uint256)) private s_collateralDeposited;
    mapping(address => uint256) private s_dscMinted;

    event CollateralDeposited(address indexed user, address indexed token, uint256 amount);
    event CollateralRedeemed(address indexed user, address indexed token, uint256 amount);
    event DscMinted(address indexed user, uint256 amount);
    event DscBurned(address indexed user, uint256 amount);

    constructor(address[] memory tokenAddresses, uint256[] memory pricesUsd, address dscAddress) {
        require(tokenAddresses.length == pricesUsd.length, "length mismatch");
        owner = msg.sender;
        for (uint256 i = 0; i < tokenAddresses.length; i++) {
            s_collateralTokens.push(tokenAddresses[i]);
            s_priceUsd[tokenAddresses[i]] = pricesUsd[i];
        }
        i_dsc = DecentralizedStableCoin(dscAddress);
    }

    modifier onlyOwner() {
        require(msg.sender == owner, "only owner");
        _;
    }

    // Learning mock price. Asal mein Chainlink price feed hoga.
    function setPrice(address token, uint256 priceUsd) public onlyOwner {
        require(s_priceUsd[token] > 0, "token not allowed");
        s_priceUsd[token] = priceUsd;
    }

    function depositCollateral(address token, uint256 amount) public {
        require(amount > 0, "amount zero");
        require(s_priceUsd[token] > 0, "token not allowed");
        s_collateralDeposited[msg.sender][token] += amount;
        emit CollateralDeposited(msg.sender, token, amount);
        bool success = IERC20(token).transferFrom(msg.sender, address(this), amount);
        require(success, "transfer failed");
    }

    function mintDsc(uint256 amount) public {
        require(amount > 0, "amount zero");
        s_dscMinted[msg.sender] += amount;
        _revertIfHealthFactorIsBroken(msg.sender);
        bool minted = i_dsc.mint(msg.sender, amount);
        require(minted, "mint failed");
        emit DscMinted(msg.sender, amount);
    }

    function depositCollateralAndMintDsc(address token, uint256 collateralAmount, uint256 dscAmount) public {
        depositCollateral(token, collateralAmount);
        mintDsc(dscAmount);
    }

    function burnDsc(uint256 amount) public {
        _burnDsc(amount, msg.sender, msg.sender);
    }

    function redeemCollateral(address token, uint256 amount) public {
        require(amount > 0, "amount zero");
        _redeemCollateral(token, amount, msg.sender, msg.sender);
        _revertIfHealthFactorIsBroken(msg.sender);
    }

    function redeemCollateralForDsc(address token, uint256 collateralAmount, uint256 dscAmount) public {
        burnDsc(dscAmount);
        redeemCollateral(token, collateralAmount);
    }

    // Health factor 1 se neeche ho to koi bhi liquidate kar sakta hai
    function liquidate(address collateral, address user, uint256 debtToCover) public {
        uint256 startingHealthFactor = _healthFactor(user);
        require(startingHealthFactor < MIN_HEALTH_FACTOR, "health factor ok");

        uint256 tokenAmountFromDebtCovered = getTokenAmountFromUsd(collateral, debtToCover);
        uint256 bonusCollateral = (tokenAmountFromDebtCovered * LIQUIDATION_BONUS) / 100;
        uint256 totalCollateralToRedeem = tokenAmountFromDebtCovered + bonusCollateral;

        _redeemCollateral(collateral, totalCollateralToRedeem, user, msg.sender);
        _burnDsc(debtToCover, user, msg.sender);

        uint256 endingHealthFactor = _healthFactor(user);
        require(endingHealthFactor > startingHealthFactor, "health factor not improved");
    }

    function _burnDsc(uint256 amount, address onBehalfOf, address dscFrom) internal {
        require(amount > 0, "amount zero");
        s_dscMinted[onBehalfOf] -= amount;
        bool success = i_dsc.transferFrom(dscFrom, address(this), amount);
        require(success, "transfer failed");
        i_dsc.burn(amount);
        emit DscBurned(onBehalfOf, amount);
    }

    function _redeemCollateral(address token, uint256 amount, address from, address to) internal {
        s_collateralDeposited[from][token] -= amount;
        emit CollateralRedeemed(from, token, amount);
        bool success = IERC20(token).transfer(to, amount);
        require(success, "transfer failed");
    }

    function _revertIfHealthFactorIsBroken(address user) internal view {
        require(_healthFactor(user) >= MIN_HEALTH_FACTOR, "health factor broken");
    }

    function _healthFactor(address user) internal view returns (uint256) {
        (uint256 totalDscMinted, uint256 collateralValueInUsd) = _getAccountInformation(user);
        return _calculateHealthFactor(totalDscMinted, collateralValueInUsd);
    }

    function _calculateHealthFactor(uint256 totalDscMinted, uint256 collateralValueInUsd)
        internal
        pure
        returns (uint256)
    {
        if (totalDscMinted == 0) return type(uint256).max;
        uint256 collateralAdjusted = (collateralValueInUsd * LIQUIDATION_THRESHOLD) / 100;
        return (collateralAdjusted * PRECISION) / totalDscMinted;
    }

    function _getAccountInformation(address user)
        internal
        view
        returns (uint256 totalDscMinted, uint256 collateralValueInUsd)
    {
        totalDscMinted = s_dscMinted[user];
        collateralValueInUsd = getAccountCollateralValue(user);
    }

    function getAccountCollateralValue(address user) public view returns (uint256 totalValueInUsd) {
        for (uint256 i = 0; i < s_collateralTokens.length; i++) {
            address token = s_collateralTokens[i];
            uint256 amount = s_collateralDeposited[user][token];
            totalValueInUsd += getUsdValue(token, amount);
        }
    }

    function getUsdValue(address token, uint256 amount) public view returns (uint256) {
        return (s_priceUsd[token] * amount) / PRECISION;
    }

    function getTokenAmountFromUsd(address token, uint256 usdAmountInWei) public view returns (uint256) {
        return (usdAmountInWei * PRECISION) / s_priceUsd[token];
    }

    function getHealthFactor(address user) public view returns (uint256) {
        return _healthFactor(user);
    }

    function getAccountInformation(address user)
        public
        view
        returns (uint256 totalDscMinted, uint256 collateralValueInUsd)
    {
        return _getAccountInformation(user);
    }

    function getCollateralBalanceOfUser(address user, address token) public view returns (uint256) {
        return s_collateralDeposited[user][token];
    }
}