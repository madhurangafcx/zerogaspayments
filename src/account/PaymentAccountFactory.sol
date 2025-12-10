// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "./PaymentAccount.sol";

/**
 * @title PaymentAccountFactory - Creates payment accounts
 * @notice Uses CREATE2 for deterministic addresses
 * @dev One factory creates unlimited accounts
 */
contract PaymentAccountFactory {

    /**
     * @notice Emitted when account is created
     * @param account Address of deployed PaymentAccount
     * @param userIdentifierHash Hash used for authentication
     */
    event AccountCreated(
        address indexed account, 
        bytes32 indexed userIdentifierHash
    );

    /**
     * @notice Deploy new PaymentAccount
     * @dev Called by EntryPoint via initCode on first transaction
     * 
     * @param entryPoint The ERC-4337 EntryPoint address
     * @param userIdentifierHash Hash of email/phone
     * @param salt Unique value for address generation
     * @return address The deployed account address
     */
    //
    // CREATE2 DEPLOYMENT:
    // - Deterministic addresses
    // - Same address across all chains
    // - Can calculate before deploying
    // 
    // Example:
    // createAccount(
    //   entryPoint,
    //   keccak256("alice@example.com"),
    //   0
    // )
    function createAccount(
        IEntryPoint entryPoint,
        bytes32 userIdentifierHash,
        uint256 salt
    ) external returns (address) {
        
        // Deploy with CREATE2
        address accountAddress = address(
            new PaymentAccount{salt: bytes32(salt)}(
                entryPoint,
                userIdentifierHash
            )
        );

        // Emit event
        emit AccountCreated(accountAddress, userIdentifierHash);
        
        return accountAddress;
    }

    /**
     * @notice Calculate account address WITHOUT deploying
     * @dev Counterfactual address - predict deployment address
     * 
     * @param entryPoint EntryPoint address
     * @param userIdentifierHash User identifier hash
     * @param salt Salt for uniqueness
     * @return address Predicted account address
     */
    // 
    // USE CASE:
    // - Show user their wallet address immediately
    // - User can receive payments before account exists
    // - Account deploys on first transaction
    // 
    // CREATE2 FORMULA:
    // address = keccak256(
    //   0xff + factory_address + salt + bytecode_hash
    // )[12:]
    function getAddress(
        IEntryPoint entryPoint,
        bytes32 userIdentifierHash,
        uint256 salt
    ) external view returns (address) {
        
        // Calculate bytecode hash
        bytes32 bytecodeHash = keccak256(
            abi.encodePacked(
                type(PaymentAccount).creationCode,
                abi.encode(entryPoint, userIdentifierHash)
            )
        );

        // Apply CREATE2 formula
        return address(
            uint160(
                uint(
                    keccak256(
                        abi.encodePacked(
                            bytes1(0xff),
                            address(this),
                            bytes32(salt),
                            bytecodeHash
                        )
                    )
                )
            )
        );
    }
}