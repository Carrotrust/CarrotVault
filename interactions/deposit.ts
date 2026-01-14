import { ethers } from "ethers";
import { depositCollateral } from "./borrowManager";

async function main() {
  const amount = ethers.parseUnits("0.1", 18); // 0.1 WETH
  await depositCollateral(amount);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
