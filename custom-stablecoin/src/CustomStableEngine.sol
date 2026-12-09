// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {CustomStableCoin} from "./CustomStableCoin.sol";

interface IERC20 {
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
    function transfer(address to, uint256 amount) external returns (bool);
}

// CustomStableEngine: threshold aur bonus tum apne rakh sakte ho.
// Learning version: price yahan setPrice se aati hai, asal mein Chainlink se aati hai.
contract CustomStableEngine {
    uint256 private constant PRECISION = 1e18;
    // Custom settings: 50 matlab 200% collateral, 75 matlab lagbhag 133% collateral
    uint256 public immutable liquidationThreshold;
    uint256 public immutable liquidationBonus;
    uint256 private constant MIN_HEALTH_FACTOR = 1e18;

    CustomStableCoin private immutable i_stable;
    address public owner;

    address[] private s_collateralTokens;
    mapping(address => uint256) private s_priceUsd; // token ki USD price, 18 decimals
    mapping(address => mapping(address => uint256)) private s_collateralDeposited;
    mapping(address => uint256) private s_stableMinted;

    event CollateralDeposited(address indexed user, address indexed token, uint256 amount);
    event CollateralRedeemed(address indexed user, address indexed token, uint256 amount);
    event StableMinted(address indexed user, uint256 amount);
    event StableBurned(address indexed user, uint256 amount);

    constructor(
        address[] memory tokenAddresses,
        uint256[] memory pricesUsd,
        address stableAddress,
        uint256 _liquidationThreshold,
        uint256 _liquidationBonus
    ) {
        require(tokenAddresses.length == pricesUsd.length, "length mismatch");
        require(_liquidationThreshold > 0 && _liquidationThreshold < 100, "bad threshold");
        require(_liquidationBonus <= 50, "bonus too high");
        liquidationThreshold = _liquidationThreshold;
        liquidationBonus = _liquidationBonus;
        owner = msg.sender;
        for (uint256 i = 0; i < tokenAddresses.length; i++) {
            s_collateralTokens.push(tokenAddresses[i]);
            s_priceUsd[tokenAddresses[i]] = pricesUsd[i];
        }
        i_stable = CustomStableCoin(stableAddress);
    }

    modifier onlyOwner() {
        require(msg.sender == owner, "only owner");
        _;
    }

    // Naya collateral token add karna ho to owner ye call karega
    function addCollateral(address token, uint256 priceUsd) public onlyOwner {
        require(s_priceUsd[token] == 0, "already added");
        require(priceUsd > 0, "price zero");
        s_collateralTokens.push(token);
        s_priceUsd[token] = priceUsd;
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

    function mintStable(uint256 amount) public {
        require(amount > 0, "amount zero");
        s_stableMinted[msg.sender] += amount;
        _revertIfHealthFactorIsBroken(msg.sender);
        bool minted = i_stable.mint(msg.sender, amount);
        require(minted, "mint failed");
        emit StableMinted(msg.sender, amount);
    }

    function depositCollateralAndMintStable(address token, uint256 collateralAmount, uint256 stableAmount) public {
        depositCollateral(token, collateralAmount);
        mintStable(stableAmount);
    }

    function burnStable(uint256 amount) public {
        _burnStable(amount, msg.sender, msg.sender);
    }

    function redeemCollateral(address token, uint256 amount) public {
        require(amount > 0, "amount zero");
        _redeemCollateral(token, amount, msg.sender, msg.sender);
        _revertIfHealthFactorIsBroken(msg.sender);
    }

    function redeemCollateralForStable(address token, uint256 collateralAmount, uint256 stableAmount) public {
        burnStable(stableAmount);
        redeemCollateral(token, collateralAmount);
    }

    // Health factor 1 se neeche ho to koi bhi liquidate kar sakta hai
    function liquidate(address collateral, address user, uint256 debtToCover) public {
        uint256 startingHealthFactor = _healthFactor(user);
        require(startingHealthFactor < MIN_HEALTH_FACTOR, "health factor ok");

        uint256 tokenAmountFromDebtCovered = getTokenAmountFromUsd(collateral, debtToCover);
        uint256 bonusCollateral = (tokenAmountFromDebtCovered * liquidationBonus) / 100;
        uint256 totalCollateralToRedeem = tokenAmountFromDebtCovered + bonusCollateral;

        _redeemCollateral(collateral, totalCollateralToRedeem, user, msg.sender);
        _burnStable(debtToCover, user, msg.sender);

        uint256 endingHealthFactor = _healthFactor(user);
        require(endingHealthFactor > startingHealthFactor, "health factor not improved");
    }

    function _burnStable(uint256 amount, address onBehalfOf, address stableFrom) internal {
        require(amount > 0, "amount zero");
        s_stableMinted[onBehalfOf] -= amount;
        bool success = i_stable.transferFrom(stableFrom, address(this), amount);
        require(success, "transfer failed");
        i_stable.burn(amount);
        emit StableBurned(onBehalfOf, amount);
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
        (uint256 totalStableMinted, uint256 collateralValueInUsd) = _getAccountInformation(user);
        return _calculateHealthFactor(totalStableMinted, collateralValueInUsd);
    }

    function _calculateHealthFactor(uint256 totalStableMinted, uint256 collateralValueInUsd)
        internal
        view
        returns (uint256)
    {
        if (totalStableMinted == 0) return type(uint256).max;
        uint256 collateralAdjusted = (collateralValueInUsd * liquidationThreshold) / 100;
        return (collateralAdjusted * PRECISION) / totalStableMinted;
    }

    function _getAccountInformation(address user)
        internal
        view
        returns (uint256 totalStableMinted, uint256 collateralValueInUsd)
    {
        totalStableMinted = s_stableMinted[user];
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
        returns (uint256 totalStableMinted, uint256 collateralValueInUsd)
    {
        return _getAccountInformation(user);
    }

    function getCollateralBalanceOfUser(address user, address token) public view returns (uint256) {
        return s_collateralDeposited[user][token];
    }
}