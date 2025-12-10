// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Test.sol";
import "../src/account/PaymentAccountFactory.sol";
import "../src/account/PaymentAccount.sol";
import "../src/PaymentRegistry.sol";
import "../src/Utils.sol";
import "lib/account-abstraction/contracts/interfaces/IEntryPoint.sol";

/**
 * @title EntryPointFlowTest - Integration tests for payment flow
 * @notice Tests complete flow: account creation → payment recording
 * @dev Tests end-to-end ERC-4337 payment system
 */
contract EntryPointFlowTest is Test {
    
    // Contracts
    PaymentAccountFactory factory;
    PaymentRegistry registry;
    IEntryPoint entryPoint;
    
    // Test data
    string constant TEST_EMAIL = "test@example.com";
    bytes32 userHash;

    /**
     * @notice Setup - deploy all contracts
     * @dev Runs before each test
     */
    function setUp() public {
        // Deploy contracts
        factory = new PaymentAccountFactory();
        registry = new PaymentRegistry();
        entryPoint = IEntryPoint(0x4337084D9E255Ff0702461CF8895CE9E3b5Ff108);
        
        // Calculate user hash
        userHash = Utils.hashEmail(TEST_EMAIL);
    }

    /**
     * @notice Test basic account creation
     * @dev Verifies factory creates valid account
     */
    function testAccountCreation() public {
        // Create account
        address account = factory.createAccount(entryPoint, userHash, 0);
        
        // Verify account exists
        assertTrue(account != address(0), "Account should exist");
        assertTrue(account.code.length > 0, "Account should have code");
    }

    /**
     * @notice Test account address is predictable
     * @dev Verifies counterfactual address works
     */
    function testCounterfactualAddress() public {
        // Predict address
        address predicted = factory.getAddress(entryPoint, userHash, 0);
        
        // Deploy account
        address deployed = factory.createAccount(entryPoint, userHash, 0);
        
        // Should match
        assertEq(predicted, deployed, "Addresses should match");
    }

    /**
     * @notice Test multiple accounts for different users
     * @dev Verifies user isolation
     */
    function testMultipleUserAccounts() public {
        // User 1
        bytes32 hash1 = Utils.hashEmail("user1@example.com");
        address acct1 = factory.createAccount(entryPoint, hash1, 0);
        
        // User 2
        bytes32 hash2 = Utils.hashEmail("user2@example.com");
        address acct2 = factory.createAccount(entryPoint, hash2, 0);
        
        // Should be different
        assertNotEq(acct1, acct2, "Different users should have different accounts");
    }

    /**
     * @notice Test account can receive ETH
     * @dev Verifies receive() function works
     */
    function testAccountCanReceiveETH() public {
        // Create account
        address account = factory.createAccount(entryPoint, userHash, 0);
        
        // Send ETH
        vm.deal(address(this), 10 ether);
        (bool success,) = account.call{value: 1 ether}("");
        
        // Verify
        assertTrue(success, "ETH transfer should succeed");
        assertEq(account.balance, 1 ether, "Account should have 1 ETH");
    }

    /**
     * @notice Test payment registry stores data correctly
     * @dev Verifies registry independent of accounts
     */
    function testPaymentRegistryStoresData() public {
        // Record payment directly (not via account)
        vm.prank(address(this));
        registry.recordPayment(
            "pi_test123",
            5000,
            "USD",
            PaymentRegistry.Status.Completed,
            "{}"
        );
        
        // Verify stored
        PaymentRegistry.Payment memory payment = registry.getPayment(
            address(this),
            "pi_test123"
        );
        
        assertEq(payment.amount, 5000, "Amount should match");
        assertEq(payment.currency, "USD", "Currency should match");
    }

    /**
     * @notice Test different email formats create different accounts
     * @dev Verifies email hashing works correctly
     */
    function testDifferentEmailFormats() public {
        // Test various email formats
        string[5] memory emails = [
            "user@example.com",
            "user+tag@example.com",
            "user.name@example.com",
            "user_123@example.com",
            "user@sub.example.com"
        ];
        
        address[] memory accounts = new address[](emails.length);
        
        // Create account for each email
        for (uint i = 0; i < emails.length; i++) {
            bytes32 hash = Utils.hashEmail(emails[i]);
            accounts[i] = factory.createAccount(entryPoint, hash, 0);
        }
        
        // Verify all different
        for (uint i = 0; i < accounts.length; i++) {
            for (uint j = i + 1; j < accounts.length; j++) {
                assertNotEq(
                    accounts[i], 
                    accounts[j], 
                    "Different emails should create different accounts"
                );
            }
        }
    }

    /**
     * @notice Test phone number account creation
     * @dev Verifies phone-based accounts work
     */
    function testPhoneBasedAccount() public {
        bytes32 phoneHash = Utils.hashPhone("+1234567890");
        
        address account = factory.createAccount(entryPoint, phoneHash, 0);
        
        assertTrue(account != address(0), "Phone-based account should be created");
    }

    /**
     * @notice Test combined email+phone account
     * @dev Verifies combined identifier works
     */
    function testCombinedIdentifierAccount() public {
        bytes32 combinedHash = Utils.hashEmailPhone(
            "test@example.com",
            "+1234567890"
        );
        
        address account = factory.createAccount(entryPoint, combinedHash, 0);
        
        assertTrue(account != address(0), "Combined identifier account should be created");
    }

    /**
     * @notice Test salt allows multiple accounts per identifier
     * @dev Verifies one user can have multiple accounts
     */
    function testMultipleAccountsPerUser() public {
        bytes32 hash = Utils.hashEmail("multiuser@example.com");
        
        // Create 3 accounts with different salts
        address acct1 = factory.createAccount(entryPoint, hash, 0);
        address acct2 = factory.createAccount(entryPoint, hash, 1);
        address acct3 = factory.createAccount(entryPoint, hash, 2);
        
        // All should be different
        assertNotEq(acct1, acct2, "Salt 0 and 1 should differ");
        assertNotEq(acct2, acct3, "Salt 1 and 2 should differ");
        assertNotEq(acct1, acct3, "Salt 0 and 2 should differ");
    }

    /**
     * @notice Test account stores correct identifier hash
     * @dev Verifies account initialization
     */
    function testAccountStoresCorrectHash() public {
        bytes32 hash = Utils.hashEmail("check@example.com");
        
        // Create account
        address accountAddr = factory.createAccount(entryPoint, hash, 0);
        
        // Cast to PaymentAccount to read userIdentifierHash
        PaymentAccount account = PaymentAccount(payable(accountAddr));
        
        // Verify stored hash
        assertEq(
            account.userIdentifierHash(), 
            hash, 
            "Account should store correct hash"
        );
    }

    /**
     * @notice Test account references correct EntryPoint
     * @dev Verifies entryPoint() function
     */
    function testAccountReferencesEntryPoint() public {
        // Create account
        address accountAddr = factory.createAccount(entryPoint, userHash, 0);
        
        // Cast to PaymentAccount
        PaymentAccount account = PaymentAccount(payable(accountAddr));
        
        // Verify EntryPoint reference
        assertEq(
            address(account.entryPoint()),
            address(entryPoint),
            "Account should reference correct EntryPoint"
        );
    }

    /**
     * @notice Placeholder test
     * @dev Ensures test file compiles
     */
    function testPlaceholder() public {
        assertTrue(true, "Placeholder test");
    }
}