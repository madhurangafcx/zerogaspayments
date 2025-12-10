// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "lib/account-abstraction/contracts/core/BaseAccount.sol";
import "lib/account-abstraction/contracts/interfaces/IEntryPoint.sol";

/**
 * @title PaymentAccount - Email/Phone-based Smart Account for payments
 * @notice Validates using hash of email or phone number
 * @dev More user-friendly than password for payment systems
 */
// 
// AUTHENTICATION METHODS:
// - Email: keccak256("alice@example.com")
// - Phone: keccak256("+1234567890")
// - Combined: keccak256("alice@example.com:+1234567890")
contract PaymentAccount is BaseAccount {
    
    // Immutable = set once, never changes, saves gas
    address public immutable ENTRY_POINT;
    bytes32 public immutable userIdentifierHash; // Hash of email/phone

    /**
     * @notice Constructor - deploy account with user identifier
     * @param _entryPoint The ERC-4337 EntryPoint address
     * @param _userIdentifierHash Hash of email, phone, or both
     */
    // 
    // Example deployment:
    // userIdentifierHash = keccak256("alice@example.com")
    constructor(IEntryPoint _entryPoint, bytes32 _userIdentifierHash) {
        ENTRY_POINT = address(_entryPoint);
        userIdentifierHash = _userIdentifierHash;
    }

    /**
     * @notice Allow account to receive ETH
     * @dev receive() = called when ETH sent with no data
     */
    receive() external payable {}

    /**
     * @notice Returns EntryPoint this account uses
     * @dev Required by BaseAccount interface
     */
    function entryPoint() public view override returns (IEntryPoint) {
        return IEntryPoint(ENTRY_POINT);
    }

    /**
     * @notice Validate user signature
     * @dev Compares hash of signature with stored identifier hash
     * 
     * @param userOp The UserOperation to validate
     * @return uint256 0 = valid, 1 = invalid
     * 
     * VALIDATION:
     * keccak256(userOp.signature) must equal stored userIdentifierHash
     */
    // 
    // SIGNATURE FORMAT:
    // userOp.signature should contain raw identifier bytes
    // - For email: "alice@example.com"
    // - For phone: "+1234567890"
    // - For combined: "alice@example.com:+1234567890"
    function _validateSignature(
        PackedUserOperation calldata userOp,
        bytes32 /*userOpHash*/  // Unused in this simple validation
    ) internal view override returns (uint256) {
        // Hash the provided signature
        bytes32 providedHash = keccak256(userOp.signature);

        // Compare with stored hash
        if (providedHash != userIdentifierHash) {
            return SIG_VALIDATION_FAILED;  // 1
        }

        return SIG_VALIDATION_SUCCESS;  // 0
    }

    /**
     * @notice Execute a transaction from this account
     * @dev Only EntryPoint can call this (security critical!)
     * 
     * @param dest Target contract address
     * @param value ETH amount to send (in wei)
     * @param func Encoded function call data
     * 
     * FLOW:
     * EntryPoint → execute() → _call() → Target contract
     * 
     * Example:
     * execute(paymentRegistry, 0, savePaymentCallData)
     */
    function execute(
        address dest,
        uint256 value,
        bytes calldata func
    ) external override {
        _requireFromEntryPoint();  // Must be called by EntryPoint
        _call(dest, value, func);   // Perform the call
    }

    /**
     * @notice Execute multiple transactions in one call
     * @dev Batch operations save gas
     * 
     * @param dest Array of target addresses
     * @param value Array of ETH amounts (can be empty for all 0)
     * @param func Array of encoded function calls
     * 
     * USE CASES:
     * - Record payment + update user profile
     * - Multiple payment records at once
     * - Payment + refund in one transaction
     * 
     * Example:
     * executeBatch(
     *   [paymentRegistry, userProfile],
     *   [0, 0],
     *   [recordPaymentData, updateProfileData]
     * )
     */
    function executeBatch(
        address[] calldata dest,
        uint256[] calldata value,
        bytes[] calldata func
    ) external {
        _requireFromEntryPoint();
        
        // Validate array lengths match
        require(
            dest.length == func.length && 
            (value.length == 0 || value.length == func.length),
            "Array length mismatch"
        );
        
        // Execute with all zero values
        if (value.length == 0) {
            for (uint256 i = 0; i < dest.length; i++) {
                _call(dest[i], 0, func[i]);
            }
        } 
        // Execute with specified values
        else {
            for (uint256 i = 0; i < dest.length; i++) {
                _call(dest[i], value[i], func[i]);
            }
        }
    }

    /**
     * @notice Internal helper to execute low-level call
     * @dev Performs call and bubbles up revert reason
     * 
     * @param target Contract to call
     * @param value ETH to send
     * @param data Encoded function call
     * 
     * LOW-LEVEL CALL:
     * target.call{value: value}(data)
     * - Calls any function on target
     * - Sends value amount of ETH
     * - Returns (bool success, bytes memory result)
     * 
     * REVERT HANDLING:
     * If call fails, bubble up original error message
     * assembly block extracts revert reason from result
     */
    function _call(address target, uint256 value, bytes memory data) internal {
        // Execute low-level call
        (bool success, bytes memory result) = target.call{value: value}(data);
        
        // If failed, revert with original error
        if (!success) {
            assembly {
                // Bubble up revert reason
                // add(result, 32) = skip length prefix
                // mload(result) = get length
                revert(add(result, 32), mload(result))
            }
        }
    }
}