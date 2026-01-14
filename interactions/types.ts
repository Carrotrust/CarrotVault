import { type BigNumberish, type ContractTransaction } from "ethers";

export interface IBorrowManager {
  depositCollateral(amount: BigNumberish): Promise<ContractTransaction>;
  withdrawCollateral(amount: BigNumberish): Promise<ContractTransaction>;
  borrow(amount: BigNumberish): Promise<ContractTransaction>;
  repay(amount: BigNumberish): Promise<ContractTransaction>;
  liquidate(
    borrower: string,
    repayAmount: BigNumberish
  ): Promise<ContractTransaction>;
  getCurrentDebt(borrower: string): Promise<bigint>; // use bigint for Ethers v6
}
