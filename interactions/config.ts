import { ethers } from "ethers";
import * as dotenv from "dotenv";
import { IBorrowManager } from "./types";
dotenv.config();

if (!process.env.SEPOLIA_RPC_URL || !process.env.PRIVATE_KEY) {
  throw new Error("Missing .env values for SEPOLIA_RPC_URL or PRIVATE_KEY");
}

// Addresses
export const vaultAddress = "0xe9d3E60A390B1d43BD6bD3169bAB489D6dE6F932";
export const borrowManagerAddress =
  "0xE5132791EbB38370Ce54096B4e3797EEf0fb2B82";
export const USDCAddress = "0x94a9D9AC8a22534E3FaCa9F4e7F2E2cf85d5E4C8";
export const WETHAddress = "0x7b79995e5f793A07Bc00c21412e50Ecae098E7f9";

// Provider & wallet
export const provider = new ethers.JsonRpcProvider(process.env.SEPOLIA_RPC_URL);
export const wallet = new ethers.Wallet(process.env.PRIVATE_KEY, provider);

// Minimal ABIs
export const borrowManagerABI = [
  "function depositCollateral(uint256 amount) external",
  "function withdrawCollateral(uint256 amount) external",
  "function borrow(uint256 amount) external",
  "function repay(uint256 amount) external",
  "function liquidate(address borrower, uint256 repayAmount) external",
  "function getCurrentDebt(address borrower) external view returns (uint256)",
];

export const erc20ABI = [
  "function approve(address spender, uint256 amount) external returns (bool)",
  "function balanceOf(address account) external view returns (uint256)",
  "function transfer(address to, uint256 amount) external returns (bool)",
  "function transferFrom(address from, address to, uint256 amount) external returns (bool)",
  "function decimals() external view returns (uint8)",
];

// Typed contract instances
export const borrowManager = new ethers.Contract(
  borrowManagerAddress,
  borrowManagerABI,
  wallet
) as unknown as IBorrowManager;

export const USDC = new ethers.Contract(USDCAddress, erc20ABI, wallet);
export const WETH = new ethers.Contract(WETHAddress, erc20ABI, wallet);
