// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Test.sol";
import "../src/account/Paymaster.sol";
import "lib/openzeppelin-contracts/contracts/interfaces/IERC165.sol";
import "lib/account-abstraction/contracts/interfaces/IEntryPoint.sol";

/**
 * @title DummyEntryPoint - Mock EntryPoint for testing
 * @notice Minimal EntryPoint implementation for isolated testing
 * @dev Simulates only the functions Paymaster needs
 */
contract DummyEntryPoint is IERC165 {
    
    // Internal balance tracking
    // mapping = address → balance
    mapping(address => uint256) internal _balances;

    /**
     * @notice ERC165 interface detection - always returns true
     * @dev Required by BasePaymaster validation
     * @return bool Always true (accepts all interfaces)
     */
    function supportsInterface(bytes4 /* interfaceId */) external pure returns (bool) {
        return true;  // Accept all interface checks
    }

    /**
     * @notice Deposit ETH for an account
     * @dev Simulates EntryPoint's deposit mechanism
     * @param account Address to credit the deposit to
     */
    function depositTo(address account) external payable {
        // += operator: add msg.value to existing balance
        _balances[account] += msg.value;
    }

    /**
     * @notice Withdraw funds from deposit (no-op for testing)
     * @dev Empty implementation - not needed for deposit test
     */
    function withdrawTo(
        address payable /* withdrawAddress */, 
        uint256 /* amount */
    ) external {
        // Empty - not needed for deposit test
    }

    /**
     * @notice Check deposit balance for an account
     * @param account Address to check balance for
     * @return uint256 The deposited balance
     */
    function balanceOf(address account) external view returns (uint256) {
        return _balances[account];
    }
}

/**
 * @title PaymasterTest - Test suite for Paymaster contract
 * @notice Tests deposit functionality and balance tracking
 * @dev Uses dummy EntryPoint to isolate Paymaster logic
 */
contract PaymasterTest is Test {
    
    Paymaster paymaster;      // Contract being tested
    IEntryPoint entry;        // Interface for EntryPoint
    DummyEntryPoint dummy;    // Mock implementation

    /**
     * @notice Setup - runs before each test
     * @dev Deploys mock EntryPoint and Paymaster
     */
    function setUp() public {
        // Deploy mock EntryPoint
        dummy = new DummyEntryPoint();
        
        // Cast to interface
        // IEntryPoint(address) = type casting
        entry = IEntryPoint(address(dummy));
        
        // Deploy Paymaster with mock EntryPoint
        paymaster = new Paymaster(entry);
    }

    /**
     * @notice Test depositing ETH to Paymaster
     * @dev Verifies deposit tracking works correctly
     * 
     * FLOW:
     * 1. Call paymaster.deposit{value: 1 ether}()
     * 2. Paymaster forwards to entry.depositTo()
     * 3. DummyEntryPoint updates _balances
     * 4. Read back via getDeposit()
     * 5. Assert equals 1 ether
     */
    function testDeposit() public {
        // Deposit 1 ETH
        // {value: 1 ether} = send 1 ETH with call
        paymaster.deposit{value: 1 ether}();
        
        // Verify balance tracked correctly
        assertEq(paymaster.getDeposit(), 1 ether);
    }
}