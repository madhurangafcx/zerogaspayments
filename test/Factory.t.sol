// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Test.sol";
import "../src/account/PaymentAccountFactory.sol";
import "../src/Utils.sol";
import "lib/account-abstraction/contracts/interfaces/IEntryPoint.sol";

/**
 * @title FactoryTest - Test suite for PaymentAccountFactory
 * @notice Tests account creation and address prediction for payment accounts
 * @dev Tests email/phone-based account creation
 */
contract FactoryTest is Test {
    
    PaymentAccountFactory factory;  // Factory being tested
    IEntryPoint entry;               // EntryPoint interface

    /**
     * @notice Setup - runs before each test
     * @dev Deploys fresh PaymentAccountFactory and references EntryPoint
     */
    function setUp() public {
        // Deploy fresh factory
        factory = new PaymentAccountFactory();
        
        // Reference bundler's EntryPoint
        entry = IEntryPoint(0x4337084D9E255Ff0702461CF8895CE9E3b5Ff108);
    }

    /**
     * @notice Test factory can create accounts with email identifier
     * @dev Verifies createAccount() returns non-zero address
     */
    function testCreateAccountWithEmail() public {
        // Hash email as user identifier
        bytes32 userHash = Utils.hashEmail("alice@example.com");
        
        // Create account
        address acct = factory.createAccount(entry, userHash, 0);
        
        // Assert account was created
        assertTrue(acct != address(0), "Account address should not be zero");
    }

    /**
     * @notice Test factory can create accounts with phone identifier
     * @dev Verifies phone-based account creation
     */
    function testCreateAccountWithPhone() public {
        // Hash phone as user identifier
        bytes32 userHash = Utils.hashPhone("+1234567890");
        
        // Create account
        address acct = factory.createAccount(entry, userHash, 0);
        
        // Assert account was created
        assertTrue(acct != address(0), "Account address should not be zero");
    }

    /**
     * @notice Test factory can create accounts with combined email+phone
     * @dev Verifies combined identifier works
     */
    function testCreateAccountWithEmailAndPhone() public {
        // Hash email and phone together
        bytes32 userHash = Utils.hashEmailPhone("bob@example.com", "+9876543210");
        
        // Create account
        address acct = factory.createAccount(entry, userHash, 0);
        
        // Assert account was created
        assertTrue(acct != address(0), "Account address should not be zero");
    }

    /**
     * @notice Test address prediction matches deployment
     * @dev Verifies getAddress() returns correct counterfactual address
     */
    function testAddressPredictionMatchesDeployment() public {
        bytes32 userHash = Utils.hashEmail("charlie@example.com");
        uint256 salt = 5;
        
        // Predict address before deployment
        address predicted = factory.getAddress(entry, userHash, salt);
        
        // Actually deploy
        address deployed = factory.createAccount(entry, userHash, salt);
        
        // Should match
        assertEq(predicted, deployed, "Predicted address should match deployed");
    }

    /**
     * @notice Test different salts create different addresses
     * @dev Verifies salt changes address
     */
    function testDifferentSaltsCreateDifferentAddresses() public {
        bytes32 userHash = Utils.hashEmail("dave@example.com");
        
        // Create with salt 0
        address acct1 = factory.createAccount(entry, userHash, 0);
        
        // Create with salt 1
        address acct2 = factory.createAccount(entry, userHash, 1);
        
        // Should be different
        assertNotEq(acct1, acct2, "Different salts should produce different addresses");
    }

    /**
     * @notice Test different identifiers create different addresses
     * @dev Verifies user isolation
     */
    function testDifferentIdentifiersCreateDifferentAddresses() public {
        bytes32 hash1 = Utils.hashEmail("user1@example.com");
        bytes32 hash2 = Utils.hashEmail("user2@example.com");
        
        // Create accounts
        address acct1 = factory.createAccount(entry, hash1, 0);
        address acct2 = factory.createAccount(entry, hash2, 0);
        
        // Should be different
        assertNotEq(acct1, acct2, "Different identifiers should produce different addresses");
    }

    /**
     * @notice Test event is emitted on account creation
     * @dev Verifies AccountCreated event
     */
    function testAccountCreatedEventEmitted() public {
        bytes32 userHash = Utils.hashEmail("eve@example.com");
    
        // Calculate what the account address WILL BE
        address predictedAccount = factory.getAddress(entry, userHash, 0);
        
        // Expect event with ACTUAL address (not placeholder)
        // Parameters: (bool topic1, bool topic2, bool topic3, bool checkData)
        // true = check indexed params, true = check data params
        vm.expectEmit(true, true, false, false);
        emit PaymentAccountFactory.AccountCreated(predictedAccount, userHash);
        
        // Create account (should emit event with predicted address)
        factory.createAccount(entry, userHash, 0);
    }

    /**
     * @notice Test same parameters produce same predicted address
     * @dev Verifies deterministic address generation
     */
    function testDeterministicAddressPrediction() public {
        bytes32 userHash = Utils.hashEmail("frank@example.com");
        uint256 salt = 10;
        
        // Get address twice
        address addr1 = factory.getAddress(entry, userHash, salt);
        address addr2 = factory.getAddress(entry, userHash, salt);
        
        // Should be identical
        assertEq(addr1, addr2, "Same parameters should predict same address");
    }

    /**
     * @notice Test cannot deploy same account twice with same parameters
     * @dev Verifies CREATE2 fails on duplicate deployment
     */
    function testCannotDeployDuplicateAccount() public {
        bytes32 userHash = Utils.hashEmail("grace@example.com");
        uint256 salt = 0;
        
        // First deployment succeeds
        factory.createAccount(entry, userHash, salt);
        
        // Second deployment with same params should revert
        vm.expectRevert();
        factory.createAccount(entry, userHash, salt);
    }

    /**
     * @notice Test account address is valid Ethereum address
     * @dev Verifies address format
     */
    function testAccountAddressIsValid() public {
        bytes32 userHash = Utils.hashEmail("helen@example.com");
        
        address acct = factory.createAccount(entry, userHash, 0);
        
        // Check address is not zero
        assertTrue(acct != address(0), "Address should not be zero");
        
        // Check address has code (contract deployed)
        assertTrue(acct.code.length > 0, "Account should have bytecode");
    }

    /**
     * @notice Fuzz test with random identifiers
     * @dev Tests with random user identifiers
     */
    function testFuzz_CreateAccount(bytes32 userHash, uint256 salt) public {
        // Create account with random params
        address acct = factory.createAccount(entry, userHash, salt);
        
        // Should always return non-zero address
        assertTrue(acct != address(0), "Should create valid account");
    }

    /**
     * @notice Fuzz test address prediction
     * @dev Verifies prediction always matches deployment
     */
    function testFuzz_AddressPrediction(bytes32 userHash, uint256 salt) public {
        // Skip if already deployed (would revert)
        address predicted = factory.getAddress(entry, userHash, salt);
        
        // Only test if not already deployed
        if (predicted.code.length == 0) {
            address deployed = factory.createAccount(entry, userHash, salt);
            assertEq(predicted, deployed, "Prediction should match deployment");
        }
    }
}