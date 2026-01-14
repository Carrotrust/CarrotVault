import { ethers } from "ethers";
import { borrowAsset } from "./borrowManager";

async function main() {
  const amount = ethers.parseUnits("100", 6); // 100 USDC
  await borrowAsset(amount);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
