// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {LendingVault} from "./LendingVault.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

/**
 * @title BorrowManager
 * @author TheC^rrot 🥕🦀
 * @notice User-facing borrowing logic for the lending protocol
 * @dev Handles collateral, debt accounting, interest accrual, and risk checks
 */
contract BorrowManager {
    using SafeERC20 for IERC20;

    /*//////////////////////////////////////////////////////////
                          STATE VARIABLES
    //////////////////////////////////////////////////////////*/

    // @notice Struct to represent a user's borrow position
    struct BorrowPosition {
        uint256 principal; // borrowed amount(no interest)
        uint256 borrowIndex; // globalBorrowIndex at time of last interaction
        uint256 collateralAmount; // amount of collateral deposited
    }

    uint256 public constant PROTOCOL_FEE_BPS = 50; // 0.5%
    address public treasury;

    // @notice Collateral token accepted by the vault
    IERC20 public immutable collateral;

    // @notice asset being borrowed
    IERC20 public immutable asset;

    // @notice Vault providing liquidity for borrowing
    LendingVault public immutable vault;

    // @notice Mapping of user addresses to their borrow positions
    mapping(address => BorrowPosition) public positions;

    //////////////////////// INTEREST STATE //////////////////////

    uint256 public globalBorrowIndex; // starts at 1e18
    uint256 public lastAccrualTimestamp;
    uint256 public annualInterestRate; // e.g., 5% = 5e16

    //////////////////////// RISK PARAMETERS///////////////////////

    uint256 public constant LTV = 75e16; // 75%.
    uint256 public constant LIQUIDATION_THRESHOLD = 85e16; // 85%.
    uint256 public constant LIQUIDITY_BONUS = 5e16; // 5%

    /* /////////////////////////////////////////////////////////////
                        ERRORS
    //////////////////////////////////////////////////////////////*/

    error InsufficientCollateral();
    error PositionHealthy();
    error ZeroAmount();
    error ZeroAddress();
    error NoDebt();
    error OverRepayment();
    error InsufficientLiquidation();

    /*////////////////////////////////////////////////////////////
                         EVENTS
    ////////////////////////////////////////////////////////////*/

    event Borrowed(address indexed borrower, uint256 amount);
    event Repaid(address indexed borrower, uint256 amount, uint256 fee);
    event Liquidated(
        address indexed borrower, address indexed liquidator, uint256 amountRepaid, uint256 amountCollected
    );

    /*/////////////////////////////////////////////////////////////
                       CONSTRUCTOR
    /////////////////////////////////////////////////////////////*/

    constructor(LendingVault _vault, IERC20 _collateral, uint256 _annualInterestRate, address _treasury) {
        vault = _vault;
        asset = IERC20(_vault.asset());
        collateral = _collateral;
        annualInterestRate = _annualInterestRate;
        globalBorrowIndex = 1e18;
        treasury = _treasury;
        lastAccrualTimestamp = block.timestamp;
    }

    /*/////////////////////////////////////////////////////////////
                         EXTERNAL/PUBLIC FUNCTIONS
    /////////////////////////////////////////////////////////////*/
    function depositCollateral(uint256 amount) external {
        if (amount == 0) revert ZeroAmount();

        collateral.safeTransferFrom(msg.sender, address(this), amount);
        positions[msg.sender].collateralAmount += amount;
    }

    function withdrawCollateral(uint256 amount) external {
        accrueInterest();

        BorrowPosition storage position = positions[msg.sender];
        if (amount > position.collateralAmount) revert InsufficientCollateral();
        position.collateralAmount -= amount;

        if (!_isSolvent(msg.sender)) revert InsufficientCollateral();
        collateral.safeTransfer(msg.sender, amount);
    }

    function borrow(uint256 amount) external {
        if (amount == 0) revert ZeroAmount();

        accrueInterest();

        BorrowPosition storage position = positions[msg.sender];

        uint256 newDebt = _currentDebt(msg.sender) + amount;

        if (!_isBorrowAllowed(position.collateralAmount, newDebt)) {
            revert InsufficientCollateral();
        }
        position.principal = newDebt;
        position.borrowIndex = globalBorrowIndex;

        vault.borrow(amount);
        emit Borrowed(msg.sender, amount);
    }

    // i think there's a bug in this function, just not sure where
    // bug found,we are sending the amount to vault before updating principal
    // we are allowing the borrower to send "amount" to this contract what stops them from sending without interest ?
    function repay(uint256 amount) external {
        if (amount == 0) revert ZeroAmount();

        accrueInterest();

        BorrowPosition storage position = positions[msg.sender];
        if (position.principal == 0) revert NoDebt();

        // total debt including interest
        uint256 debt = (position.principal * globalBorrowIndex) / position.borrowIndex;

        if (amount > debt) revert OverRepayment();

        // interest = debt - principal value
        uint256 interestOwed = debt - position.principal;

        uint256 interestPaid = amount > interestOwed ? interestOwed : amount;

        uint256 principalPaid = amount - interestPaid;

        // fee on interest only
        uint256 fee = (interestPaid * PROTOCOL_FEE_BPS) / 10_000;
        uint256 interestToVault = interestPaid - fee;

        // Transfers

        // borrower sends total amount
        asset.safeTransferFrom(msg.sender, address(this), amount);

        // send PRINCIPAL ONLY to vault
        if (principalPaid > 0) {
            asset.safeIncreaseAllowance(address(vault), principalPaid);
            vault.repay(principalPaid);
        }

        // send interest (less fee) to vault so LPs earn
        if (interestToVault > 0) {
            asset.safeTransfer(address(vault), interestToVault);
        }

        // pay fee
        if (fee > 0) {
            if (treasury == address(0)) revert ZeroAddress();
            asset.safeTransfer(treasury, fee);
        }

        // Update debt snapshot to preserve any unpaid interest
        uint256 newDebt = debt - amount;
        position.principal = newDebt;
        position.borrowIndex = globalBorrowIndex;

        emit Repaid(msg.sender, amount, fee);
    }

    function accrueInterest() public {
        uint256 timeElapsed = block.timestamp - lastAccrualTimestamp;

        if (timeElapsed == 0) return;

        uint256 interestFactor = (annualInterestRate * timeElapsed) / 365 days;

        globalBorrowIndex += (globalBorrowIndex * interestFactor) / 1e18;

        lastAccrualTimestamp = block.timestamp;
    }

    function liquidate(address borrower, uint256 repayAmount) external {
        accrueInterest();

        if (_isSolvent(borrower)) revert PositionHealthy();

        BorrowPosition storage position = positions[borrower];
        uint256 debt = _currentDebt(borrower);
        if (debt == 0) revert NoDebt();

        //  minimum liquidation amount
        uint256 minRepay = debt / 100; // 1% minimum
        if (repayAmount < minRepay) revert InsufficientLiquidation();

        // MAX DEBT TO BE PAID, which is 50%
        uint256 maxRepayAmount = debt / 2;
        if (repayAmount > maxRepayAmount) {
            repayAmount = maxRepayAmount;
        }

        // Calculate collateral to seize (IN COLLATERAL TOKENS)
        // Need to convert asset value to collateral value
        uint256 collateralValueToSeize = repayAmount * (1e18 + LIQUIDITY_BONUS) / 1e18;

        uint256 collateralSeized = collateralValueToSeize;

        if (collateralSeized > position.collateralAmount) {
            collateralSeized = position.collateralAmount;
        }

        // Split repayment into interest and principal, fee on interest only
        uint256 interestOwed = debt - position.principal;
        uint256 interestPaid = repayAmount > interestOwed ? interestOwed : repayAmount;
        uint256 principalPaid = repayAmount - interestPaid;
        uint256 fee = (interestPaid * PROTOCOL_FEE_BPS) / 10_000;
        uint256 interestToVault = interestPaid - fee;

        // Update position FIRST (CEI pattern)
        uint256 newDebt = debt - repayAmount;
        position.principal = newDebt;
        position.borrowIndex = globalBorrowIndex;
        position.collateralAmount -= collateralSeized;

        // Then make external calls
        asset.safeTransferFrom(msg.sender, address(this), repayAmount);
        if (principalPaid > 0) {
            asset.safeIncreaseAllowance(address(vault), principalPaid);
            vault.repay(principalPaid);
        }

        if (interestToVault > 0) {
            asset.safeTransfer(address(vault), interestToVault);
        }

        if (fee > 0) {
            if (treasury == address(0)) revert ZeroAddress();
            asset.safeTransfer(treasury, fee);
        }

        // FIX: Transfer COLLATERAL token, not asset!
        collateral.safeTransfer(msg.sender, collateralSeized);

        emit Liquidated(borrower, msg.sender, repayAmount, collateralSeized);
    }

    /*/////////////////////////////////////////////////////////////////// 
                          INTERNAL HELPER FUNCTIONS
    //////////////////////////////////////////////////////////////////*/

    function _currentDebt(address borrower) internal view returns (uint256) {
        BorrowPosition storage position = positions[borrower];

        if (position.principal == 0) return 0;
        return (position.principal * globalBorrowIndex) / position.borrowIndex;
    }

    function _isBorrowAllowed(uint256 amount, uint256 debt) internal pure returns (bool) {
        return amount * LTV >= debt * 1e18;
    }

    // serves as health factor
    function _isSolvent(address borrower) internal view returns (bool) {
        BorrowPosition storage position = positions[borrower];

        uint256 debt = _currentDebt(borrower);
        return position.collateralAmount * LIQUIDATION_THRESHOLD >= debt * 1e18;
    }

    //////////////////// GETTER FUNCTIONS //////////////////////
    function getCurrentDebt(address borrower) external view returns (uint256) {
        return _currentDebt(borrower);
    }
}
