// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {ERC4626} from "@openzeppelin/contracts/token/ERC20/extensions/ERC4626.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

/**
 * @title LendingVault
 * @author TheC^rrot 🥕🦀
 * @notice ERC4626 vault that acts as the liquidity pool for an over‑collateralized lending protocol
 * @dev This contract ONLY manages deposits, withdrawals, and liquidity accounting
 * Borrowing logic is handled externally in the BorrowManager Contract
 */
contract LendingVault is ERC4626 {
    using SafeERC20 for IERC20;
    /*//////////////////////////////////////////////////////////////
                          STATE VARIABLES
    ///////////////////////////////////////////////////////////*/

    /// @notice Total outstanding borrowed principal
    uint256 public totalBorrows;
    /// @notice Address allowed to borrow from the vault
    address public borrowManager;

    address public immutable DEPLOYER;

    /*//////////////////////////////////////////////////////////////
                             ERRORS
    ///////////////////////////////////////////////////////////*/
    error NotBorrowManager();
    error InsufficientLiquidity();
    error InvalidCaller();
    error InvalidAddress();
    error AlreadyInitialized();

    /*//////////////////////////////////////////////////////////////
                            CONSTRUCTOR & MODIFIER
    //////////////////////////////////////////////////////////////*/
    modifier onlyBorrower() {
        if (msg.sender != borrowManager) revert NotBorrowManager();
        _;
    }

    constructor(IERC20 _asset)
        ERC20(
            string(abi.encodePacked("Lending Vault ", ERC20(address(_asset)).name())),
            string(abi.encodePacked("lv", ERC20(address(_asset)).symbol()))
        )
        ERC4626(_asset)
    {
        DEPLOYER = msg.sender;
        borrowManager = address(0);
    }

    /*//////////////////////////////////////////////////////////////
                      ERC4626 OVERRIDES
    //////////////////////////////////////////////////////////////*/

    /// @notice Total assets including borrowed funds
    function totalAssets() public view override returns (uint256) {
        return IERC20(asset()).balanceOf(address(this)) + totalBorrows; // No.1 invariant
    }

    /// @notice Maximum amount that can be withdrawn
    function maxWithdraw(address owner) public view override returns (uint256) {
        uint256 available = IERC20(asset()).balanceOf(address(this));
        uint256 ownerAssets = convertToAssets(balanceOf(owner));

        return available < ownerAssets ? available : ownerAssets; // No.2 invariant
    }

    /*//////////////////////////////////////////////////////////////
                   BORROW MANAGER INTERFACE
    //////////////////////////////////////////////////////////////*/

    function setBorrowManager(address _manager) external {
        if (msg.sender != DEPLOYER) revert InvalidCaller();
        if (borrowManager != address(0)) revert AlreadyInitialized();
        if (_manager == address(0)) revert InvalidAddress();
        borrowManager = _manager;
    }

    /// @notice Pull liquidity from the vault
    /// @dev Only callable by BorrowManager
    function borrow(uint256 amount) external onlyBorrower {
        uint256 available = IERC20(asset()).balanceOf(address(this));
        if (amount > available) revert InsufficientLiquidity();

        totalBorrows += amount;
        IERC20(asset()).safeTransfer(msg.sender, amount);
    }

    /// @notice Repay borrowed liquidity
    /// @dev Interest handling happens in BorrowManager
    function repay(uint256 amount) external onlyBorrower {
        totalBorrows -= amount;
        IERC20(asset()).safeTransferFrom(msg.sender, address(this), amount);
    }
}
