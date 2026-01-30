// SPDX-License-Identifier: SEE LICENSE IN LICENSE
pragma solidity ^0.8.20;

import {BorrowManager} from "../src/BorrowManager.sol";
import {LendingVault} from "../src/LendingVault.sol";
import {Test, console} from "forge-std/Test.sol";
import {MockERC20} from "./ERC2OMock.sol";

contract BorrowManagerTest is Test {
    event Borrowed(address indexed borrower, uint256 amount);
    event Repaid(address indexed borrower, uint256 amount, uint256 fee);
    event Liquidated(
        address indexed borrower, address indexed liquidator, uint256 amountRepaid, uint256 amountCollected
    );

    MockERC20 asset;
    MockERC20 collateral;
    BorrowManager manager;
    LendingVault vault;

    address borrower;
    address user;
    address liquidator;
    address treasury;

    function setUp() public {
        borrower = makeAddr("borrower");
        user = makeAddr("user");
        liquidator = makeAddr("liquidator");
        treasury = makeAddr("treasury");

        asset = new MockERC20("ASSET", "ast");
        collateral = new MockERC20("COLLATERAL", "col");

        vault = new LendingVault(asset);
        manager = new BorrowManager(vault, collateral, 5e16, treasury);

        // set borrowManager
        vault.setBorrowManager(address(manager));

        // seed vault liquidity
        asset.mint(address(this), 1_000_000e18);
        asset.approve(address(vault), type(uint256).max);
        vault.deposit(500_000e18, address(this));

        collateral.mint(borrower, 1_000e18);
        asset.mint(borrower, 1_000e18);
        asset.mint(user, 1_000e18);

        asset.mint(liquidator, 1_000e18);
    }

    modifier deposit() {
        // deposit first
        vm.startPrank(borrower);
        uint256 amount = 300e18;
        collateral.approve(address(manager), amount);
        manager.depositCollateral(amount);
        vm.stopPrank();
        _;
    }

    ////////////////////// DEPOSIT COLLATERAL ////////////
    function testDepositCollateral() public {
        vm.startPrank(borrower);
        uint256 amount = 100e18;
        collateral.approve(address(manager), amount);
        manager.depositCollateral(amount);
        vm.stopPrank();

        (,, uint256 collateralAmount) = manager.positions(borrower);
        assertEq(collateralAmount, amount);
    }

    function testDepositCollateralRevertsIfZero() public {
        vm.startPrank(borrower);
        uint256 amount = 0;
        collateral.approve(address(manager), amount);
        vm.expectRevert();
        manager.depositCollateral(amount);
        vm.stopPrank();
    }

    ///////////////////  WITHDRAW COLLATERAL ///////////////

    function testWithdraw() public deposit {
        uint256 amount = 300e18;
        console.log("Deposited amount:", amount);

        // withdraw
        uint256 withdrawAmount = 200e18;

        vm.startPrank(borrower);
        manager.withdrawCollateral(withdrawAmount);
        (,, uint256 collateralAmount) = manager.positions(borrower);
        vm.stopPrank();

        assertEq(collateralAmount, 100e18);
        assertEq(collateral.balanceOf(borrower), 1_000e18 - amount + withdrawAmount);
        console.log("Withdrawn amount:", withdrawAmount);
        console.log("Remaining collateral in position:", collateralAmount);
    }

    function testWithdrawCollateralRevertsIfExceedsBalance() public deposit {
        vm.startPrank(borrower);

        vm.expectRevert();
        manager.withdrawCollateral(600e18);

        vm.stopPrank();
    }

    function testWithdrawRevertsIfHFBroken() public deposit {
        // borrow
        vm.startPrank(borrower);
        manager.borrow(200e18); // 225 is 75% which is the max to borrow from 300
        // after borrow,
        vm.stopPrank();

        // trying withdrawing
        vm.startPrank(borrower);
        vm.expectRevert();
        manager.withdrawCollateral(100e18); // 50 passed, 100 above failed ?
        vm.stopPrank();
    }

    ////////////////////// BORROW TESTS ////////////////////////
    function testBorrow() public deposit {
        vm.startPrank(borrower);
        uint256 borrowAmount = 200e18;
        manager.borrow(borrowAmount);

        (uint256 principal,,) = manager.positions(borrower);
        assertEq(principal, borrowAmount);
    }

    function testBorrowRevertsOnZero() public deposit {
        vm.startPrank(borrower);
        uint256 borrowAmount = 0;
        vm.expectRevert();
        manager.borrow(borrowAmount);
    }

    function testBorrowRevertsIfAboveLTV() public deposit {
        vm.startPrank(borrower);
        uint256 borrowAmount = 250e18;
        vm.expectRevert();
        manager.borrow(borrowAmount);
    }

    function test_Borrowed_event_emitted() public deposit {
        vm.startPrank(borrower);
        uint256 borrowAmount = 200e18;

        vm.expectEmit(true, false, false, false);
        emit Borrowed(borrower, borrowAmount);

        manager.borrow(borrowAmount);
        vm.stopPrank();
    }

    ////////////////////////////// REPAY TESTS //////////////////////
    function testRepay() public deposit {
        // borrow first
        vm.startPrank(borrower);
        uint256 borrowAmount = 200e18;
        manager.borrow(borrowAmount);

        // repay
        asset.approve(address(manager), borrowAmount);
        manager.repay(borrowAmount);
        // since we've repaid, the balance should be zero now
        (uint256 principal,,) = manager.positions(borrower);
        assertEq(principal, 0);
    }

    function testRepayRevertsOnZero() public deposit {
        // borrow first
        vm.startPrank(borrower);
        uint256 borrowAmount = 200e18;
        manager.borrow(borrowAmount);

        // repay
        uint256 repayAmount = 0;
        asset.approve(address(manager), repayAmount);
        vm.expectRevert();
        manager.repay(borrowAmount);
    }

    // this shows users can repay more than they borrowed
    function testRepayCanNotBeAboveBorrow() public deposit {
        // borrow first
        vm.startPrank(borrower);
        uint256 borrowAmount = 200e18;
        manager.borrow(borrowAmount);

        // repay
        uint256 repayAmount = 300e18;
        asset.approve(address(manager), repayAmount);
        vm.expectRevert();
        manager.repay(repayAmount);
    }

    // Test Repaid event emission with zero fee (repaying only principal)
    function test_Repaid_event_emitted_without_fee() public deposit {
        // borrow first
        vm.startPrank(borrower);
        uint256 borrowAmount = 200e18;
        manager.borrow(borrowAmount);

        vm.startPrank(borrower);
        asset.approve(address(manager), 200e18);

        // Expect event with zero fee since no time has passed
        vm.expectEmit(true, false, false, false);
        emit Repaid(borrower, 200e18, 0);

        manager.repay(200e18);
        vm.stopPrank();
    }

    // how can we test that the fees go to the treasury tho?
    // also fees are removed and sent

    ///////////////////////// ACCRUE INTEREST TESTS ///////////////////////
    function testInterestAccruesOverTime() public deposit {
        vm.startPrank(borrower);

        manager.borrow(200e18);

        vm.warp(block.timestamp + 365 days);
        manager.accrueInterest();

        uint256 debt = manager.getCurrentDebt(borrower);

        vm.stopPrank();

        assertGt(debt, 200e18);
    }

    function testRepayPartialInterestDoesNotForgiveDebt() public deposit {
        vm.startPrank(borrower);
        manager.borrow(200e18);

        vm.warp(block.timestamp + 365 days);
        manager.accrueInterest();

        uint256 debtBefore = manager.getCurrentDebt(borrower);
        uint256 interestOwed = debtBefore - 200e18;
        uint256 repayAmount = interestOwed / 2;

        asset.approve(address(manager), repayAmount);
        manager.repay(repayAmount);
        vm.stopPrank();

        uint256 debtAfter = manager.getCurrentDebt(borrower);
        assertEq(debtAfter, debtBefore - repayAmount);
        assertGt(debtAfter, 200e18);
    }

    function testInterestDistributedToVaultAndTreasury() public deposit {
        vm.startPrank(borrower);
        manager.borrow(200e18);

        vm.warp(block.timestamp + 365 days);
        manager.accrueInterest();

        uint256 debtBefore = manager.getCurrentDebt(borrower);
        uint256 interestOwed = debtBefore - 200e18;
        uint256 repayAmount = interestOwed;

        uint256 vaultBalanceBefore = asset.balanceOf(address(vault));
        uint256 treasuryBalanceBefore = asset.balanceOf(treasury);

        asset.approve(address(manager), repayAmount);
        manager.repay(repayAmount);
        vm.stopPrank();

        uint256 fee = (interestOwed * manager.PROTOCOL_FEE_BPS()) / 10_000;
        uint256 interestToVault = interestOwed - fee;

        assertEq(asset.balanceOf(address(vault)) - vaultBalanceBefore, interestToVault);
        assertEq(asset.balanceOf(treasury) - treasuryBalanceBefore, fee);
        assertEq(manager.getCurrentDebt(borrower), 200e18);
    }

    function testProtocolFeeTakenFromInterestOnly() public deposit {
        vm.startPrank(borrower);

        manager.borrow(200e18);

        vm.warp(block.timestamp + 365 days);
        manager.accrueInterest();

        uint256 debtBefore = manager.getCurrentDebt(borrower);
        console.log("Total borrows before", vault.totalBorrows());

        asset.approve(address(manager), type(uint256).max);

        manager.repay(debtBefore);
        console.log("Repaid total debt:", debtBefore);
        console.log("Total borrows after", vault.totalBorrows());

        vm.stopPrank();

        assertGt(asset.balanceOf(treasury), 0);
    }

    ////////////////////////// LIQUIDATION TESTS ///////////////////////
    function testLiquidation() public deposit {
        // borrow first
        vm.startPrank(borrower);
        manager.borrow(225e18);
        vm.stopPrank();

        // warp time to accrue interest
        vm.warp(block.timestamp + 3 * 365 days); // 3 years
        manager.accrueInterest();

        uint256 debtBefore = manager.getCurrentDebt(borrower);

        uint256 repayAmount = debtBefore / 2;

        // liquidator
        vm.startPrank(liquidator);
        asset.approve(address(manager), type(uint256).max);
        manager.liquidate(borrower, repayAmount);
        vm.stopPrank();

        uint256 debtAfter = manager.getCurrentDebt(borrower);

        // assertions

        assertLt(debtAfter, debtBefore);
        // borrow index should be updated to global index
        (, uint256 borrowIndex,) = manager.positions(borrower);
        assertEq(borrowIndex, manager.globalBorrowIndex());

        // vault repaid
        assertLt(vault.totalBorrows(), debtBefore);
    }

    function testLiquidateRevertsIfNoDebt() public deposit {
        vm.startPrank(borrower);
        vm.expectRevert();
        manager.liquidate(borrower, 100e18);
        vm.stopPrank();
    }

    function testLiquidateRevertsIfBorrowerHealthy() public deposit {
        // borrow first
        vm.startPrank(borrower);
        manager.borrow(100e18);
        vm.stopPrank();

        // liquidator
        vm.startPrank(liquidator);
        asset.approve(address(manager), type(uint256).max);
        vm.expectRevert();
        manager.liquidate(borrower, 50e18);
        vm.stopPrank();
    }

    function testLiquidateRevertsIfBelowMinimum() public deposit {
        // borrow first
        vm.startPrank(borrower);
        manager.borrow(200e18);
        vm.stopPrank();

        // warp time to accrue interest
        vm.warp(block.timestamp + 365 days);
        manager.accrueInterest();

        uint256 debtBefore = manager.getCurrentDebt(borrower);

        uint256 repayAmount = debtBefore / 200; // below 1% minimum

        // liquidator
        vm.startPrank(liquidator);
        asset.approve(address(manager), type(uint256).max);
        vm.expectRevert();
        manager.liquidate(borrower, repayAmount);
        vm.stopPrank();
    }

    function testLiquidateRevertsIfAboveMaximum() public deposit {
        // borrow first
        vm.startPrank(borrower);
        manager.borrow(200e18);
        vm.stopPrank();

        // warp time to accrue interest
        vm.warp(block.timestamp + 365 days);
        manager.accrueInterest();

        uint256 debtBefore = manager.getCurrentDebt(borrower);

        uint256 repayAmount = debtBefore + 1e18; // above total debt

        // liquidator
        vm.startPrank(liquidator);
        asset.approve(address(manager), type(uint256).max);
        vm.expectRevert();
        manager.liquidate(borrower, repayAmount);
        vm.stopPrank();
    }

    function testLiquidateSeizesCorrectCollateralWithBonus() public deposit {
        vm.startPrank(borrower);
        manager.borrow(225e18);
        vm.stopPrank();

        vm.warp(block.timestamp + 3 * 365 days);
        manager.accrueInterest();

        uint256 debtBefore = manager.getCurrentDebt(borrower);
        uint256 repayAmount = debtBefore / 2;

        (,, uint256 collateralBefore) = manager.positions(borrower);
        uint256 liquidatorCollateralBefore = collateral.balanceOf(liquidator);

        vm.startPrank(liquidator);
        asset.approve(address(manager), type(uint256).max);
        manager.liquidate(borrower, repayAmount);
        vm.stopPrank();

        (,, uint256 collateralAfter) = manager.positions(borrower);
        uint256 collateralSeized = collateralBefore - collateralAfter;

        // Calculate expected collateral seizure with 5% bonus
        uint256 expectedSeizure = repayAmount * (1e18 + 5e16) / 1e18;

        assertEq(collateralSeized, expectedSeizure);
        assertEq(collateral.balanceOf(liquidator), liquidatorCollateralBefore + expectedSeizure);
    }

    function testMultiplePartialLiquidations() public deposit {
        vm.startPrank(borrower);
        manager.borrow(225e18);
        vm.stopPrank();

        vm.warp(block.timestamp + 3 * 365 days);
        manager.accrueInterest();

        uint256 initialDebt = manager.getCurrentDebt(borrower);

        // Destructure the tuple
        (,, uint256 initialCollateral) = manager.positions(borrower);

        // First liquidation
        vm.startPrank(liquidator);
        asset.approve(address(manager), type(uint256).max);
        manager.liquidate(borrower, initialDebt / 4); // 25%
        vm.stopPrank();

        uint256 debtAfterFirst = manager.getCurrentDebt(borrower);

        // Destructure again
        (,, uint256 collateralAfterFirst) = manager.positions(borrower);

        // Wait more time for more interest
        vm.warp(block.timestamp + 5 * 365 days);
        manager.accrueInterest();

        // Second liquidation (different liquidator)
        address liquidator2 = makeAddr("liquidator2");
        asset.mint(liquidator2, 1000e18);

        uint256 debtBeforeSecond = manager.getCurrentDebt(borrower);

        vm.startPrank(liquidator2);
        asset.approve(address(manager), type(uint256).max);
        manager.liquidate(borrower, debtBeforeSecond / 4); // 25% of current debt
        vm.stopPrank();

        // Destructure for final check
        (,, uint256 finalCollateral) = manager.positions(borrower);

        // Verify both liquidations worked
        assertLt(manager.getCurrentDebt(borrower), debtBeforeSecond);
        assertLt(finalCollateral, collateralAfterFirst);
    }

    // Test Liquidated event emission
    function test_Liquidated_event_emitted() public deposit {
        // borrow first
        vm.startPrank(borrower);
        manager.borrow(225e18);
        vm.stopPrank();
        // Warp time to make position unhealthy
        vm.warp(block.timestamp + 3 * 365 days);
        manager.accrueInterest();

        vm.startPrank(liquidator);
        asset.approve(address(manager), type(uint256).max);

        uint256 debt = manager.getCurrentDebt(borrower);
        uint256 repayAmount = debt / 2;

        // Expect liquidation event
        vm.expectEmit(true, true, false, false);
        emit Liquidated(borrower, liquidator, repayAmount, 0);

        manager.liquidate(borrower, repayAmount);
        vm.stopPrank();
    }
}
