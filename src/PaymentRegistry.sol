// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

contract PaymentRegistry {

    enum Status {
        Pending,
        Completed,
        Failed,
        Refunded
    }
    
    struct Payment{
        string paymentId;      // Stripe payment_intent_id or transaction ID
        uint256 amount;        // Amount in smallest unit (cents for fiat, wei for crypto)
        string currency;       // USD, EUR, ETH, etc.
        uint256 timestamp;     // When payment was recorded on-chain
        Status status;         // succeeded, failed, refunded, pending
        string metadata;       // JSON string with extra data
    }

    mapping(address => mapping(string => Payment)) public payments; // user address => paymentId => Payment
    mapping(address => string[]) public userPaymentIds; // user address => list of paymentIds


    event PaymentRecords(
        address indexed user,
        string indexed paymentId,
        uint256 amount,
        string currency,
        uint256 timestamp
    );

    event PaymentStatusUpdated(
        address indexed user,
        string indexed paymentId,
        Status newStatus
    );

    //=== Internal Helper Functions ====
    /**
     * @notice Internal helper to check if payment ID exists
     * @dev Checks if payment ID is in user's list
     */
    function _paymentExists(
        address user, 
        string memory paymentId
    ) internal view returns (bool) {
        string[] memory ids = userPaymentIds[user];
        for (uint256 i = 0; i < ids.length; i++) {
            // String comparison via keccak256 hash
            if (keccak256(bytes(ids[i])) == keccak256(bytes(paymentId))) {
                return true;
            }
        }
        return false;
    }

    /**
     * @notice Get total payment count for user
     * @param user User's smart account address
     * @return Number of payments
     */
    function getPaymentCounts(
        address user
    ) external view returns (uint256) {
        return userPaymentIds[user].length;
    }

    /**
     * @notice Get all payment IDs for a user
     * @param user User's smart account address
     * @return Array of payment IDs
     */
    function getUserPayments(
        address user
    ) external view returns (string[] memory) {
        return userPaymentIds[user];
    }

    /**
     * @notice Get payment details by ID
     * @param user User's smart account address
     * @param paymentId Payment identifier
     * @return Payment struct with all details
     */
    function getPayment(
        address user, 
        string memory paymentId
    ) external view returns (Payment memory) {
        return payments[user][paymentId];
    }

    //=== Public Functions ====

    /**
     * @notice Save payment data on-chain (gasless via Paymaster)
     * @dev Called by smart account, msg.sender = account address
     * @param paymentId Unique payment identifier (e.g., Stripe payment_intent_id)
     * @param amount Payment amount in smallest unit
     * @param currency Payment currency code
     * @param status Payment status (succeeded, failed, etc.)
     * @param metadata Additional data as JSON string
     */
    function recordPayment(
        string memory paymentId,
        uint256 amount,
        string memory currency, 
        Status status, // enum must be pass by values // already validating because it's an enum
        string memory metadata
    ) external {
        require(bytes(paymentId).length >0, "Invaid Payment ID");
        require(amount > 0, "Amount must be Positive");
        
        Payment memory newPayment = Payment({
            paymentId: paymentId,
            amount: amount,
            currency: currency,
            timestamp: block.timestamp, // Current block time
            status: status,
            metadata: metadata
        });

         // Save to mapping
        payments[msg.sender][paymentId] = newPayment;

        if (!_paymentExists(msg.sender, paymentId)) {
            userPaymentIds[msg.sender].push(paymentId);
        }

        emit PaymentRecords(
            msg.sender,
            paymentId,
            amount,
            currency,
            block.timestamp
        );
    }

    function updatePaymentStatus(
        string memory paymentId,
        Status status
    ) external{
        // Check payment exists
        require(
            bytes(payments[msg.sender][paymentId].paymentId).length >0,
            "Payment ID does not exist"
        );

        // Update status
        payments[msg.sender][paymentId].status = status;
        
        // Emit event
        emit PaymentStatusUpdated(
            msg.sender,
            paymentId,
            status
        );
    }
}