import { ethers } from "ethers";
import { liquidateBorrower } from "./borrowManager";

async function main() {
  const borrower = "0x..."; // replace with target borrower
  const repayAmount = ethers.parseUnits("10", 6); // 10 USDC
  await liquidateBorrower(borrower, repayAmount);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
