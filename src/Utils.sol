// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

/**
 * @title Utils - Helper functions for payment accounts
 * @notice Utilities for hashing user identifiers
 */
library Utils {
    
    /**
     * @notice Hash email address
     * @param email User's email address
     * @return bytes32 Keccak256 hash
     */
    // Example:
    // hashEmail("alice@example.com")
    // → 0x742d35cc6634c0532925a3b844bc454e4438f44e
    function hashEmail(string memory email) 
        internal 
        pure 
        returns (bytes32) 
    {
        return keccak256(bytes(email));
    }

    /**
     * @notice Hash phone number
     * @param phone User's phone number (with country code)
     * @return bytes32 Keccak256 hash
     */
    //
    // Example:
    // hashPhone("+1234567890")
    // → 0x8f4e3a5b...
    function hashPhone(string memory phone) 
        internal 
        pure 
        returns (bytes32) 
    {
        return keccak256(bytes(phone));
    }

    /**
     * @notice Hash email and phone combined
     * @param email User's email
     * @param phone User's phone
     * @return bytes32 Hash of "email:phone"
     */
    // Example:
    // hashEmailPhone("alice@example.com", "+1234567890")
    // → keccak256("alice@example.com:+1234567890")
    // 
    // WHY DELIMITER?
    // Prevents collision:
    // - "alice@example.com" + "+123" ≠ "alice@example.co" + "m+123"
    function hashEmailPhone(string memory email, string memory phone)
        internal
        pure
        returns (bytes32)
    {
        return keccak256(
            abi.encodePacked(email, ":", phone)
        );
    }

    /**
     * @notice Hash any custom identifier
     * @param identifier Any string identifier
     * @return bytes32 Keccak256 hash
     */
    function hashIdentifier(string memory identifier)
        internal
        pure
        returns (bytes32)
    {
        return keccak256(bytes(identifier));
    }
}