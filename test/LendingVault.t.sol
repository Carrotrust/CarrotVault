// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test, console} from "forge-std/Test.sol";
import {LendingVault} from "../src/LendingVault.sol";
import {MockERC20} from "./ERC2OMock.sol";

contract LendingVaultTest is Test {
    LendingVault public vault;
    MockERC20 public asset;

    address deployer = address(this);
    address user = makeAddr("user");
    address borrowManager = makeAddr("borrowManager");

    uint256 constant INITIAL_LIQUIDITY = 1_000e18;

    function setUp() public {
        asset = new MockERC20("Mock USD", "mUSD");
        vault = new LendingVault(asset);

        // mint tokens
        asset.mint(deployer, INITIAL_LIQUIDITY);
        asset.mint(borrowManager, INITIAL_LIQUIDITY);

        // approve
        asset.approve(address(vault), INITIAL_LIQUIDITY);
        vault.deposit(INITIAL_LIQUIDITY, deployer);
    }

    ///////////////// setBorrowManager tests ///////////////

    function testSetBorrowManager() public {
        vault.setBorrowManager(borrowManager);
        assertEq(vault.borrowManager(), borrowManager);
    }

    function testSetBorrowManagerRevertsIfNotDeployer() public {
        vm.prank(user);
        vm.expectRevert();
        vault.setBorrowManager(borrowManager);
    }

    function testSetBorrowRevertsOnZeroAddress() public {
        vm.expectRevert();
        vault.setBorrowManager(address(0));
    }

    function testSetBorrowManagerOnlyOnce() public {
        vault.setBorrowManager(borrowManager);
        vm.expectRevert();
        vault.setBorrowManager(user);
    }

    ////////////////////// BORROW TESTS ////////////
    function testBorrow() public {
        vault.setBorrowManager(borrowManager);

        uint256 borrowAmount = 100e18;

        vm.prank(borrowManager);
        vault.borrow(borrowAmount);

        assertEq(vault.totalBorrows(), borrowAmount);
        assertEq(asset.balanceOf(borrowManager), INITIAL_LIQUIDITY + borrowAmount);
    }

    function testOnlyBorrowerCanCallBorrow() public {
        vault.setBorrowManager(borrowManager);

        uint256 borrowAmount = 100e18;

        vm.prank(user);
        vm.expectRevert();
        vault.borrow(borrowAmount);
    }

    function testBorrowRevertsOnInsufficientLiquidity() public {
        vault.setBorrowManager(borrowManager);

        uint256 borrowAmount = INITIAL_LIQUIDITY + 1e18;
        vm.prank(borrowManager);
        vm.expectRevert();
        vault.borrow(borrowAmount);
    }

    ////////////////////////// REPAY TESTS ///////////////
    function testRepay() public {
        // first borrow
        vault.setBorrowManager(borrowManager);

        uint256 borrowAmount = 200e18;

        vm.startPrank(borrowManager);
        vault.borrow(borrowAmount);

        uint256 beforeBalance = asset.balanceOf(borrowManager);
        console.log("After borrow, BM balance:", beforeBalance);

        // repay
        asset.approve(address(vault), borrowAmount);
        vault.repay(borrowAmount);

        uint256 afterBalance = asset.balanceOf(borrowManager);
        console.log("After repay, BM balance:", afterBalance);

        assertEq(afterBalance, INITIAL_LIQUIDITY);
        assertEq(vault.totalBorrows(), 0);
        vm.stopPrank();
    }

    function testRepayRevertsIfNotBorrowManger() public {
        vault.setBorrowManager(borrowManager);

        vm.prank(user);
        vm.expectRevert();
        vault.repay(10e18);
    }

    ///////////////////// INAVRIANTS TEST ////////////////////
    function testTotalAssetsInvariant() external {
        vault.setBorrowManager(borrowManager);

        vm.prank(borrowManager);
        vault.borrow(300e18);

        uint256 expected = asset.balanceOf(address(vault)) + vault.totalBorrows();

        assertEq(vault.totalAssets(), expected);
    }

    function testMaxWithdrawRespectsLiquidity() external {
        vault.setBorrowManager(borrowManager);

        vm.prank(borrowManager);
        vault.borrow(800e18);

        uint256 max = vault.maxWithdraw(deployer);

        // only 200 left in vault out of 1000 -> 1000 - 800 = 200
        assertEq(max, 200e18);
    }
}
