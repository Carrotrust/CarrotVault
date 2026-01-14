# Project Vault – Lending Protocol

A minimal, modular lending protocol deployed on **Ethereum Sepolia** for experimentation, auditing practice, and protocol design iteration.

The system consists of a **LendingVault** that holds liquidity and a **BorrowManager** that manages collateralized borrowing, interest, and treasury fee routing.

> ⚠️ **Testnet-only**: This deployment is for Sepolia testing and learning. Do **not** use on mainnet without further hardening, audits, and governance controls.

---

##  Architecture Overview

### Core Contracts

| Contract        | Responsibility                                                                          |
| --------------- | --------------------------------------------------------------------------------------- |
| `LendingVault`  | Holds the asset liquidity (USDC), manages deposits, and delegates borrowing logic       |
| `BorrowManager` | Handles collateral (WETH), borrowing, repayment, interest rate logic, and treasury fees |

The vault is **asset-specific** and configured with a single `BorrowManager`, enforcing a clean separation of concerns.

---

##  Sepolia Deployment Details

### Network

* **Chain**: Ethereum Sepolia
* **Chain ID**: `11155111`

### Tokens Used

* **Asset (USDC)**: `0x94a9D9AC8a22534E3FaCa9F4e7F2E2cf85d5E4C8`

  * Decimals: 6
* **Collateral (WETH)**: `0x7b79995e5f793A07Bc00c21412e50Ecae098E7f9`

  * Decimals: 18

### Deployed Contracts

| Contract          | Address                                      |
| ----------------- | -------------------------------------------- |
| **LendingVault**  | `0xe9d3E60A390B1d43BD6bD3169bAB489D6dE6F932` |
| **BorrowManager** | `0xE5132791EbB38370Ce54096B4e3797EEf0fb2B82` |

Both contracts are **verified on Etherscan**.

---

## ⚙️ Deployment Configuration

### Parameters Used

* **Interest Rate**: `5e16` (5% annualized, fixed)
* **Treasury**: External EOA (protocol fee receiver)

>  For testnet and MVP usage, the treasury being an EOA is acceptable. For production, this should be replaced with a multisig (e.g, Gnosis Safe) or a timelock-controlled governance contract.

---

## Deployment Script

Deployment is handled via a Foundry script:

```
script/Deploy.s.sol
```

The script performs:

1. Deployment of `LendingVault` with USDC as the asset
2. Deployment of `BorrowManager` with:

   * Vault reference
   * WETH collateral
   * Fixed interest rate
   * Treasury address
3. Wiring the `BorrowManager` into the vault

---

### Ethers.js (v6) + TypeScript Integration

This repository includes a TypeScript interaction script built with ethers.js v6 for end-to-end protocol interaction on Sepolia

---

## Build & Test

### Install Dependencies

```
forge install
```

### Build

```
make build
```

### Test

```
make test
```

---

##  Deployment (Makefile)

### Environment Variables (`.env`)

```
SEPOLIA_RPC_URL=...
PRIVATE_KEY=...
ETHERSCAN_API_KEY=... (optional, but helps verify )
```

### Makefile

```
-include .env

.PHONY: build test deploy

build :; forge build

test :; forge test

deploy :;
	forge script script/Deploy.s.sol:Deploy \
	  --rpc-url $(SEPOLIA_RPC_URL) \
	  --private-key $(PRIVATE_KEY) \
	  --broadcast \
	  --verify \
	  --etherscan-api-key $(ETHERSCAN_API_KEY)
```

---

## 🔐 Important Security Note (Makefile & Private Key Exposure)

Although the private key is stored in `.env`, **Make expands variables at execution time**, and Foundry logs the full command when using high verbosity (`-vvvv`).

This caused the private key to appear in terminal output.

###  Recommended Fix

**Do NOT pass private keys as CLI arguments.**

Instead, use Foundry’s keystore system:

```
cast wallet import deployer --interactive
```

Then deploy with:

```
forge script script/Deploy.s.sol:Deploy \
  --rpc-url $(SEPOLIA_RPC_URL) \
  --account deployer \
  --broadcast \
  --verify
```

This prevents private keys from ever appearing in logs, shell history, or Make output.

---

##  Post-Deployment Checklist

Before interacting with the protocol:

* [ ] Fund the `LendingVault` with USDC liquidity
* [ ] Approve USDC deposits
* [ ] Deposit WETH as collateral
* [ ] Test borrow / repay flow
* [ ] Validate interest accrual math
* [ ] Test edge cases (repay full debt, withdraw max collateral)

---

##  Security Considerations

This protocol is intentionally minimal. Before any mainnet usage, consider:

* Reentrancy protection
* Pausing / circuit breakers (ERC-7265-style)
* Oracle hardening (if introduced)
* Interest rate governance
* Treasury multisig + timelock
* Comprehensive invariant & fork-based testing

---

##  Intended Use

This project is designed for:

* Solidity learning
* Lending protocol architecture exploration
* Smart contract auditing practice
* Exploit surface analysis

---


