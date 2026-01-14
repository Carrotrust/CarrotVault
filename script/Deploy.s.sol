// SPDX-License-Identifier: SEE LICENSE IN LICENSE
pragma solidity ^0.8.20;

import {LendingVault} from "../src/LendingVault.sol";
import {BorrowManager} from "../src/BorrowManager.sol";
import {Script, console} from "forge-std/Script.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

contract Deploy is Script {
    function run() external {
        vm.startBroadcast();

        // Using Sepolia Testnet for deployment
        // USDC for asset, WETH for collateral
        // USDC has 6 decimals, WETH has 18 decimals

        // token addresses
        // USDC address on sepolia -> USDC contract
        IERC20 asset = IERC20(0x94a9D9AC8a22534E3FaCa9F4e7F2E2cf85d5E4C8);
        // WETH address on sepolia -> WETH9 contract
        IERC20 collateral = IERC20(0x7b79995e5f793A07Bc00c21412e50Ecae098E7f9);

        //  My personal address, // note should change to a multisig later(for mainnet)
        address treasury = address(0x660ce2173786841E200B435b0F9f0cb451c094f6);

        uint256 interestRate = 5e16; // 5% interest rate

        // deploy vault
        LendingVault vault = new LendingVault(asset);

        //deploy borrowManager
        BorrowManager manager = new BorrowManager(vault, collateral, interestRate, treasury);

        // set borrowManager in vault
        vault.setBorrowManager(address(manager));

        console.log("Deployment Complete!");
        console.log("Vault:", address(vault));
        console.log("Manager:", address(manager));
        console.log("Asset (USDC):", address(asset));
        console.log("Collateral (WETH):", address(collateral));

        vm.stopBroadcast();
    }
}
