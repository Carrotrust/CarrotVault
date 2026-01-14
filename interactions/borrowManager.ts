// import { ethers } from "ethers";
// import { borrowManager, USDC, WETH } from "./config";

// export type BigNumberish = ethers.BigNumberish;

// // Helper to send a tx and wait for it
// async function sendTx(tx: Promise<ethers.TransactionResponse>) {
//   const receipt = await (await tx).wait(); // in Ethers v6, this is correct
//   return receipt;
// }

// // ==========================
// // COLLATERAL
// // ==========================
// export async function depositCollateral(amount: BigNumberish) {
//   console.log("Depositing collateral...");
//   const tx = borrowManager.depositCollateral(amount);
//   await sendTx(tx);
//   console.log(`Collateral deposited: ${ethers.formatUnits(amount, 18)} WETH`);
// }

// export async function withdrawCollateral(amount: BigNumberish) {
//   console.log("Withdrawing collateral...");
//   const tx = borrowManager.withdrawCollateral(amount);
//   await sendTx(tx);
//   console.log(`Collateral withdrawn: ${ethers.formatUnits(amount, 18)} WETH`);
// }

// // ==========================
// // BORROW
// // ==========================
// export async function borrowAsset(amount: BigNumberish) {
//   console.log("Borrowing asset...");
//   const tx = borrowManager.borrow(amount);
//   await sendTx(tx);
//   console.log(`Borrowed: ${ethers.formatUnits(amount, 6)} USDC`);
// }

// // ==========================
// // REPAY
// // ==========================
// export async function repayDebt(amount: BigNumberish) {
//   console.log("Approving USDC to repay...");
//   const approveTx = USDC.approve(borrowManager.address, amount);
//   await sendTx(approveTx);

//   console.log("Repaying debt...");
//   const tx = borrowManager.repay(amount);
//   await sendTx(tx);
//   console.log(`Debt repaid: ${ethers.formatUnits(amount, 6)} USDC`);
// }

// // ==========================
// // LIQUIDATION
// // ==========================
// export async function liquidateBorrower(
//   borrower: string,
//   repayAmount: BigNumberish
// ) {
//   console.log(`Liquidating borrower ${borrower}...`);
//   const approveTx = USDC.approve(borrowManager.address, repayAmount);
//   await sendTx(approveTx);

//   const tx = borrowManager.liquidate(borrower, repayAmount);
//   await sendTx(tx);
//   console.log(`Liquidated ${borrower} for ${ethers.formatUnits(repayAmount, 6)} USDC`);
// }

// // ==========================
// // GETTER
// // ==========================
// export async function getDebt(borrower: string): Promise<bigint> {
//   const debt: bigint = await borrowManager.getCurrentDebt(borrower);
//   return debt;
// }
