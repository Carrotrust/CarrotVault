import { ethers } from "ethers";
import { repayDebt } from "./borrowManager";

async function main() {
  const amount = ethers.parseUnits("50", 6); // 50 USDC
  await repayDebt(amount);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
