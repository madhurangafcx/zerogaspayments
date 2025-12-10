// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Test.sol";
import "../src/account/PaymentAccount.sol";
import "../src/Utils.sol";
import "lib/account-abstraction/contracts/interfaces/IEntryPoint.sol";

/**
 * @title PaymentAccountTest - Test suite for email/phone-based smart account
 * @notice Tests identifier validation logic and account setup
 * @dev Verifies hash-based signature validation for payment accounts
 * 
 * WHAT WE'RE TESTING:
 * - Account stores correct identifier hash
 * - Signature validation logic works
 * - Identifier hashing is deterministic
 * - Correct identifier matches stored hash
 */
contract PaymentAccountTest is Test {
    
    // Test fixtures - reset before each test
    PaymentAccount account;  // The account contract being tested
    IEntryPoint entry;       // EntryPoint interface reference

    /**
     * @notice Setup - runs before EACH test
     * @dev Deploys PaymentAccount with test email
     */
    // SETUP FLOW:
    // 1. Reference bundler's EntryPoint
    // 2. Hash test email: "test@example.com"
    // 3. Deploy PaymentAccount with that hash
    // 
    // WHY EMAIL INSTEAD OF PASSWORD?
    // - More user-friendly for payment systems
    // - Easier for users (they already know their email)
    // - Better for KYC/compliance (email tied to identity)
    // - No password management issues
    // 
    // TYPE CASTING:
    // IEntryPoint(address) = treat address as IEntryPoint
    // Allows calling interface functions
    // 
    // HASH STORAGE:
    // userIdentifierHash = keccak256("test@example.com")
    // Stored as immutable in account contract
    // Can't be changed after deployment
    function setUp() public {
        // Reference existing EntryPoint (bundler's)
        entry = IEntryPoint(0x4337084D9E255Ff0702461CF8895CE9E3b5Ff108);

        // Hash email: "test@example.com"
        // Utils.hashEmail() = keccak256(email)
        bytes32 userIdentifierHash = Utils.hashEmail("test@example.com");
        
        // Deploy account with this hash
        // Constructor: PaymentAccount(entryPoint, userIdentifierHash)
        account = new PaymentAccount(entry, userIdentifierHash);
    }

    /**
     * @notice Test that userIdentifierHash is stored correctly
     * @dev Verifies immutable variable was set in constructor
     */
    // 
    // TEST PURPOSE:
    // Confirm account stores the exact hash we provided
    // 
    // WHAT'S TESTED:
    // ✓ Constructor parameter passed correctly
    // ✓ Immutable variable stored
    // ✓ Public getter returns correct value
    // 
    // FLOW:
    // 1. Calculate expected hash: keccak256("test@example.com")
    // 2. Read stored hash from account: account.userIdentifierHash()
    // 3. Assert they match
    // 
    // PUBLIC IMMUTABLE:
    // bytes32 public immutable userIdentifierHash;
    // 
    // Compiler auto-generates getter:
    // function userIdentifierHash() public view returns (bytes32)
    // 
    // IMMUTABLE = set once in constructor, never changes
    // More gas efficient than storage variables
    // 
    // Example values:
    // expected = 0x742d35cc...
    // account.userIdentifierHash() = 0x742d35cc...
    // assertEq() → PASS ✓
    function testUserIdentifierHashStoredCorrectly() public {
        // Calculate what hash should be
        bytes32 expected = Utils.hashEmail("test@example.com");
        
        // Read what account actually stored
        // userIdentifierHash() = auto-generated public getter
        assertEq(account.userIdentifierHash(), expected);
    }

    /**
     * @notice Test signature validation mechanism
     * @dev Simulates how validation works in real UserOperation
     */
    // 
    // TEST PURPOSE:
    // Verify email validation logic is correct
    // 
    // REAL-WORLD FLOW:
    // 1. User provides "test@example.com" in userOp.signature
    // 2. Contract hashes it: keccak256("test@example.com")
    // 3. Compares with stored userIdentifierHash
    // 4. If match → valid, if not → invalid
    // 
    // THIS TEST SIMULATES STEP 2-3:
    // 
    // SIGNATURE FORMAT:
    // bytes("test@example.com") = convert string to bytes
    // - This is what user sends in userOp.signature
    // - Raw email bytes (NOT a cryptographic signature)
    // 
    // HASHING:
    // keccak256(sig) = hash the signature bytes
    // - Same function contract uses in _validateSignature()
    // 
    // COMPARISON:
    // provided (from signature) == stored (from constructor)
    // 
    // IF MATCH:
    // User provided correct email → validation passes
    // 
    // IF NO MATCH:
    // User provided wrong email → validation fails
    // 
    // Example:
    // User sends: "test@example.com"
    // Hash: keccak256("test@example.com") = 0x742d35cc...
    // Stored: 0x742d35cc...
    // Match! ✓
    // 
    // Wrong email:
    // User sends: "wrong@example.com"
    // Hash: keccak256("wrong@example.com") = 0x8f3a2b...
    // Stored: 0x742d35cc...
    // No match! ✗
    // 
    // SECURITY NOTE:
    // Email is not sensitive like password
    // Can be sent over network safely
    // Backend verifies email ownership (via OTP, magic link, etc.)
    // This test just verifies the validation logic
    function testSignatureMatches() public {
        // Simulate what user would send in userOp.signature
        // bytes("string") = convert string literal to bytes
        // This is the raw email bytes
        bytes memory sig = bytes("test@example.com");
        
        // Hash the signature (what contract does in validation)
        // keccak256() = hash function
        bytes32 provided = keccak256(sig);

        // Get hash stored on-chain (from constructor)
        bytes32 stored = account.userIdentifierHash();

        // Assert they match
        // If match → email is correct
        assertEq(provided, stored, "Signature hashing mismatch");
    }

    /**
     * @notice Test wrong email fails validation
     * @dev Verifies incorrect identifier is rejected
     */
    function testWrongEmailFailsValidation() public {
        // Try wrong email
        bytes memory wrongSig = bytes("wrong@example.com");
        bytes32 provided = keccak256(wrongSig);
        bytes32 stored = account.userIdentifierHash();

        // Should NOT match
        assertNotEq(provided, stored, "Wrong email should not match");
    }

    /**
     * @notice Test phone-based account
     * @dev Verifies phone number identifier works
     */
    function testPhoneBasedAccount() public {
        // Create phone-based account
        bytes32 phoneHash = Utils.hashPhone("+1234567890");
        PaymentAccount phoneAccount = new PaymentAccount(entry, phoneHash);

        // Verify stored correctly
        assertEq(phoneAccount.userIdentifierHash(), phoneHash);

        // Test signature validation
        bytes memory phoneSig = bytes("+1234567890");
        bytes32 provided = keccak256(phoneSig);
        assertEq(provided, phoneAccount.userIdentifierHash());
    }

    /**
     * @notice Test combined email+phone account
     * @dev Verifies combined identifier works
     */
    function testCombinedIdentifierAccount() public {
        // Create combined account
        bytes32 combinedHash = Utils.hashEmailPhone(
            "combo@example.com",
            "+9876543210"
        );
        PaymentAccount comboAccount = new PaymentAccount(entry, combinedHash);

        // Verify stored correctly
        assertEq(comboAccount.userIdentifierHash(), combinedHash);

        // Test signature validation (email:phone format)
        bytes memory combinedSig = bytes("combo@example.com:+9876543210");
        bytes32 provided = keccak256(combinedSig);
        assertEq(provided, comboAccount.userIdentifierHash());
    }

    /**
     * @notice Test account can receive ETH
     * @dev Verifies receive() function works
     */
    function testCanReceiveETH() public {
        // Send ETH to account
        vm.deal(address(this), 10 ether);
        (bool success,) = address(account).call{value: 1 ether}("");
        
        assertTrue(success, "ETH transfer should succeed");
        assertEq(address(account).balance, 1 ether, "Balance should be 1 ETH");
    }

    /**
     * @notice Test EntryPoint stored correctly
     * @dev Verifies entryPoint() getter
     */
    function testEntryPointStored() public {
        assertEq(
            address(account.entryPoint()),
            address(entry),
            "EntryPoint should match"
        );
    }

    /**
     * @notice Test different emails create different hashes
     * @dev Verifies hash uniqueness
     */
    function testDifferentEmailsCreateDifferentHashes() public {
        bytes32 hash1 = Utils.hashEmail("user1@example.com");
        bytes32 hash2 = Utils.hashEmail("user2@example.com");
        
        assertNotEq(hash1, hash2, "Different emails should have different hashes");
    }

    /**
     * @notice Test email case sensitivity
     * @dev Verifies case matters in hashing
     */
    function testEmailCaseSensitivity() public {
        bytes32 lowerHash = Utils.hashEmail("test@example.com");
        bytes32 upperHash = Utils.hashEmail("TEST@example.com");
        
        assertNotEq(lowerHash, upperHash, "Case should matter in email hash");
    }

    /**
     * @notice Test hash determinism
     * @dev Verifies same input produces same hash
     */
    function testHashDeterminism() public {
        bytes32 hash1 = Utils.hashEmail("test@example.com");
        bytes32 hash2 = Utils.hashEmail("test@example.com");
        
        assertEq(hash1, hash2, "Same email should produce same hash");
    }
}