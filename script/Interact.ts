// scripts/interact.ts
import { ethers } from "ethers";
import * as dotenv from "dotenv";

dotenv.config();

// Contract addresses
const CONTRACTS = {
  LendingVault: "0xe9d3E60A390B1d43BD6bD3169bAB489D6dE6F932",
  BorrowManager: "0xE5132791EbB38370Ce54096B4e3797EEf0fb2B82",
  USDC: "0x94a9D9AC8a22534E3FaCa9F4e7F2E2cf85d5E4C8",
  WETH: "0x7b79995e5f793A07Bc00c21412e50Ecae098E7f9",
};

// Simple solution: Use type assertions to bypass strict checking
type ERC20Contract = {
  balanceOf: (address: string) => Promise<bigint>;
  approve: (spender: string, amount: bigint) => Promise<any>;
  decimals: () => Promise<number>;
};

type VaultContract = {
  deposit: (assets: bigint, receiver: string) => Promise<any>;
  withdraw: (assets: bigint, receiver: string, owner: string) => Promise<any>;
  balanceOf: (account: string) => Promise<bigint>;
  totalAssets: () => Promise<bigint>;
  asset: () => Promise<string>;
};

type ManagerContract = {
  depositCollateral: (amount: bigint) => Promise<any>;
  withdrawCollateral: (amount: bigint) => Promise<any>;
  borrow: (amount: bigint) => Promise<any>;
  repay: (amount: bigint) => Promise<any>;
  getUserDebt: (user: string) => Promise<bigint>;
  getUserCollateral: (user: string) => Promise<bigint>;
};

async function main() {
  // Validate environment variables
  const RPC_URL = process.env.SEPOLIA_RPC_URL;
  const PRIVATE_KEY = process.env.PRIVATE_KEY;

  if (!RPC_URL || !PRIVATE_KEY) {
    throw new Error("Please set SEPOLIA_RPC_URL and PRIVATE_KEY in .env file");
  }

  const provider = new ethers.JsonRpcProvider(RPC_URL);
  const wallet = new ethers.Wallet(PRIVATE_KEY, provider);

  console.log("Testing contracts on Sepolia...");
  console.log("Wallet:", wallet.address);

  // Create contract instances with type assertions
  const usdc = new ethers.Contract(
    CONTRACTS.USDC,
    [
      "function balanceOf(address) view returns (uint256)",
      "function approve(address, uint256) returns (bool)",
      "function decimals() view returns (uint8)",
    ],
    wallet
  ) as ethers.Contract & ERC20Contract;

  const weth = new ethers.Contract(
    CONTRACTS.WETH,
    [
      "function balanceOf(address) view returns (uint256)",
      "function approve(address, uint256) returns (bool)",
      "function decimals() view returns (uint8)",
    ],
    wallet
  ) as ethers.Contract & ERC20Contract;

  const vault = new ethers.Contract(
    CONTRACTS.LendingVault,
    [
      "function deposit(uint256 assets, address receiver) returns (uint256)",
      "function withdraw(uint256 assets, address receiver, address owner) returns (uint256)",
      "function balanceOf(address) view returns (uint256)",
      "function totalAssets() view returns (uint256)",
      "function asset() view returns (address)",
    ],
    wallet
  ) as ethers.Contract & VaultContract;

  const manager = new ethers.Contract(
    CONTRACTS.BorrowManager,
    [
      "function depositCollateral(uint256 amount)",
      "function withdrawCollateral(uint256 amount)",
      "function borrow(uint256 amount)",
      "function repay(uint256 amount)",
      "function getUserDebt(address user) view returns (uint256)",
      "function getUserCollateral(address user) view returns (uint256)",
    ],
    wallet
  ) as ethers.Contract & ManagerContract;

  // Test 1: Check balances
  console.log("\n=== Checking Balances ===");

  try {
    // Get token decimals for formatting
    const usdcDecimals = await usdc.decimals();
    const wethDecimals = await weth.decimals();

    const usdcBalance = await usdc.balanceOf(wallet.address);
    const wethBalance = await weth.balanceOf(wallet.address);

    console.log("USDC Balance:", ethers.formatUnits(usdcBalance, usdcDecimals));
    console.log("WETH Balance:", ethers.formatUnits(wethBalance, wethDecimals));
  } catch (error: any) {
    console.error("Error checking balances:", error.message);
  }

  // Test 2: Deposit to vault
  console.log("\n=== Testing Deposit ===");

  try {
    const usdcDecimals = await usdc.decimals();
    const depositAmount = ethers.parseUnits("1", usdcDecimals); // 1 USDC (small amount for testing)

    // Approve
    console.log("Approving USDC...");
    const approveTx = await usdc.approve(CONTRACTS.LendingVault, depositAmount);
    await approveTx.wait();
    console.log("Approval confirmed");

    // Deposit
    console.log("Depositing...");
    const depositTx = await vault.deposit(depositAmount, wallet.address);
    const depositReceipt = await depositTx.wait();
    console.log("Deposit confirmed in block:", depositReceipt?.blockNumber);

    const vaultShares = await vault.balanceOf(wallet.address);
    console.log("Vault shares received:", vaultShares.toString());

    // Test 3: Check total assets
    const totalAssets = await vault.totalAssets();
    console.log(
      "Total assets in vault:",
      ethers.formatUnits(totalAssets, usdcDecimals)
    );
  } catch (error: any) {
    console.error("Error during deposit test:", error.message);
  }

  console.log("\n✅ Basic tests completed!");
  console.log("\nNote: Further tests require sufficient test tokens.");
  console.log("Get test tokens from Sepolia faucets if needed.");
}

// Run the script
main().catch((error) => {
  console.error("Error:", error);
  process.exit(1);
});
