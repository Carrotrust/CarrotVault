// script/Interact.s.sol
pragma solidity ^0.8.20;

import {Script, console} from "forge-std/Script.sol";
import {LendingVault} from "../src/LendingVault.sol";
import {BorrowManager} from "../src/BorrowManager.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

contract Interact is Script {
    // Sepolia addresses from deployment
    address constant VAULT = 0xe9d3E60A390B1d43BD6bD3169bAB489D6dE6F932;
    address constant MANAGER = 0xE5132791EbB38370Ce54096B4e3797EEf0fb2B82;
    address constant USDC = 0x94a9D9AC8a22534E3FaCa9F4e7F2E2cf85d5E4C8;
    address constant WETH = 0x7b79995e5f793A07Bc00c21412e50Ecae098E7f9;

    function run() external {
        vm.startBroadcast();

        LendingVault vault = LendingVault(VAULT);
        BorrowManager manager = BorrowManager(MANAGER);
        IERC20 usdc = IERC20(USDC);
        IERC20 weth = IERC20(WETH);

        address user = msg.sender;

        console.log("Starting interaction tests...");
        console.log("User:", user);

        // 1. Check initial balances
        console.log("\n=== Initial Balances ===");
        console.log("USDC balance:", usdc.balanceOf(user));
        console.log("WETH balance:", weth.balanceOf(user));
        console.log("Vault shares:", vault.balanceOf(user));
        console.log("Total assets in vault:", vault.totalAssets());

        // 2. Deposit to vault
        console.log("\n=== Testing Deposit ===");
        uint256 depositAmount = 100 * 1e6; // 100 USDC

        usdc.approve(address(vault), depositAmount);
        vault.deposit(depositAmount, user);

        console.log("Deposited:", depositAmount);
        console.log("Vault shares after deposit:", vault.balanceOf(user));
        console.log("Total assets after deposit:", vault.totalAssets());

        // 3. Withdraw
        console.log("\n=== Testing Withdraw ===");
        uint256 shares = vault.balanceOf(user);
        vault.withdraw(shares, user, user);

        console.log("Withdrawn all shares");
        console.log("USDC balance after withdraw:", usdc.balanceOf(user));
        console.log("Vault shares after withdraw:", vault.balanceOf(user));

        // 4. Borrow flow
        console.log("\n=== Testing Borrow Flow ===");

        // Deposit again for liquidity
        usdc.approve(address(vault), depositAmount);
        vault.deposit(depositAmount, user);

        // Deposit collateral
        uint256 collateralAmount = 0.1 * 1e18; // 0.1 WETH
        weth.approve(address(manager), collateralAmount);
        manager.depositCollateral(collateralAmount);

        console.log("Collateral deposited:", collateralAmount);

        // Borrow
        uint256 borrowAmount = 50 * 1e6; // 50 USDC
        manager.borrow(borrowAmount);

        console.log("Borrowed:", borrowAmount);
        console.log("USDC balance after borrow:", usdc.balanceOf(user));

        // 5. Repay
        console.log("\n=== Testing Repay ===");
        usdc.approve(address(manager), borrowAmount);
        manager.repay(borrowAmount);

        console.log("Repaid:", borrowAmount);

        // 6. Withdraw collateral
        console.log("\n=== Testing Collateral Withdrawal ===");
        manager.withdrawCollateral(collateralAmount);

        vm.stopBroadcast();

        console.log("\n All interactions completed!");

        //         # Run interaction script
        // forge script script/Interact.s.sol:Interact \
        //   --rpc-url $SEPOLIA_RPC_URL \
        //   --private-key $PRIVATE_KEY \
        //   --broadcast \
        //   -vvvv
    }
}
