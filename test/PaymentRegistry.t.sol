// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Test.sol";
import "../src/PaymentRegistry.sol";

/**
 * @title PaymentRegistryTest - Complete test suite for PaymentRegistry
 * @notice Tests all payment recording, status updates, and query functions
 * @dev Covers success cases, edge cases, and failure scenarios
 */
contract PaymentRegistryTest is Test {
    // Contract under test
    PaymentRegistry registry;
    
    // Test data
    address user1 = address(0x1);
    address user2 = address(0x2);
    
    /**
     * @notice Setup - runs before each test
     * @dev Deploys fresh PaymentRegistry instance
     */
    function setUp() public {
        registry = new PaymentRegistry();
    }

    // ========================================================================
    // RECORDING PAYMENT TESTS
    // ========================================================================

    /**
     * @notice Test basic payment recording
     * @dev Verifies payment is saved and retrievable
     */
    function testRecordPayment() public {
        // Arrange
        string memory paymentId = "pi_test123";
        uint256 amount = 5000; // $50.00 in cents
        string memory currency = "USD";
        PaymentRegistry.Status status = PaymentRegistry.Status.Completed;
        string memory metadata = '{"customer":"alice"}';

        // Act - record payment
        vm.prank(user1); // Call as user1
        registry.recordPayment(paymentId, amount, currency, status, metadata);

        // Assert - verify payment saved correctly
        PaymentRegistry.Payment memory payment = registry.getPayment(user1, paymentId);
        
        assertEq(payment.paymentId, paymentId);
        assertEq(payment.amount, amount);
        assertEq(payment.currency, currency);
        assertTrue(payment.status == status);
        assertEq(payment.metadata, metadata);
        assertGt(payment.timestamp, 0); // timestamp > 0
    }

    /**
     * @notice Test payment ID is added to user's list
     * @dev Verifies getUserPayments returns recorded payment
     */
    function testPaymentIdAddedToUserList() public {
        string memory paymentId = "pi_test456";
        
        vm.prank(user1);
        registry.recordPayment(
            paymentId,
            1000,
            "EUR",
            PaymentRegistry.Status.Completed,
            "{}"
        );

        // Check payment ID is in user's list
        string[] memory paymentIds = registry.getUserPayments(user1);
        
        assertEq(paymentIds.length, 1);
        assertEq(paymentIds[0], paymentId);
    }

    /**
     * @notice Test multiple payments for same user
     * @dev Verifies all payments are tracked separately
     */
    function testMultiplePayments() public {
        // Record 3 payments
        vm.startPrank(user1);
        
        registry.recordPayment("pi_1", 100, "USD", PaymentRegistry.Status.Completed, "{}");
        registry.recordPayment("pi_2", 200, "EUR", PaymentRegistry.Status.Pending, "{}");
        registry.recordPayment("pi_3", 300, "GBP", PaymentRegistry.Status.Failed, "{}");
        
        vm.stopPrank();

        // Verify count
        assertEq(registry.getPaymentCounts(user1), 3);

        // Verify all payment IDs present
        string[] memory ids = registry.getUserPayments(user1);
        assertEq(ids.length, 3);
        assertEq(ids[0], "pi_1");
        assertEq(ids[1], "pi_2");
        assertEq(ids[2], "pi_3");

        // Verify individual payments
        PaymentRegistry.Payment memory p1 = registry.getPayment(user1, "pi_1");
        PaymentRegistry.Payment memory p2 = registry.getPayment(user1, "pi_2");
        PaymentRegistry.Payment memory p3 = registry.getPayment(user1, "pi_3");
        
        assertEq(p1.amount, 100);
        assertEq(p2.amount, 200);
        assertEq(p3.amount, 300);
    }

    /**
     * @notice Test different users have separate payment records
     * @dev Verifies user isolation
     */
    function testSeparateUserRecords() public {
        // User1 records payment
        vm.prank(user1);
        registry.recordPayment("pi_user1", 100, "USD", PaymentRegistry.Status.Completed, "{}");

        // User2 records payment
        vm.prank(user2);
        registry.recordPayment("pi_user2", 200, "EUR", PaymentRegistry.Status.Completed, "{}");

        // Verify counts
        assertEq(registry.getPaymentCounts(user1), 1);
        assertEq(registry.getPaymentCounts(user2), 1);

        // Verify user1 can't see user2's payment
        PaymentRegistry.Payment memory p = registry.getPayment(user1, "pi_user2");
        assertEq(bytes(p.paymentId).length, 0); // Payment doesn't exist

        // Verify each user has their own payment
        PaymentRegistry.Payment memory p1 = registry.getPayment(user1, "pi_user1");
        PaymentRegistry.Payment memory p2 = registry.getPayment(user2, "pi_user2");
        
        assertEq(p1.amount, 100);
        assertEq(p2.amount, 200);
    }

    /**
     * @notice Test duplicate payment ID updates existing record
     * @dev Same paymentId should overwrite, not duplicate
     */
    function testDuplicatePaymentIdUpdates() public {
        string memory paymentId = "pi_duplicate";

        vm.startPrank(user1);
        
        // First record
        registry.recordPayment(paymentId, 100, "USD", PaymentRegistry.Status.Pending, "{}");
        
        // Second record with same ID (should update)
        registry.recordPayment(paymentId, 200, "EUR", PaymentRegistry.Status.Completed, "{}");
        
        vm.stopPrank();

        // Should only have 1 payment ID in list
        assertEq(registry.getPaymentCounts(user1), 1);

        // Should have updated values
        PaymentRegistry.Payment memory p = registry.getPayment(user1, paymentId);
        assertEq(p.amount, 200); // Updated amount
        assertEq(p.currency, "EUR"); // Updated currency
    }

    /**
     * @notice Test event is emitted on payment recording
     * @dev Verifies PaymentRecords event emission
     */
    function testRecordPaymentEmitsEvent() public {
        string memory paymentId = "pi_event_test";
        uint256 amount = 1000;
        string memory currency = "USD";

        // Expect event
        vm.expectEmit(true, true, false, true);
        emit PaymentRegistry.PaymentRecords(
            user1,
            paymentId,
            amount,
            currency,
            block.timestamp
        );

        // Trigger event
        vm.prank(user1);
        registry.recordPayment(
            paymentId,
            amount,
            currency,
            PaymentRegistry.Status.Completed,
            "{}"
        );
    }

    /**
     * @notice Test all status enums work
     * @dev Verifies each Status enum value can be saved
     */
    function testAllStatusEnums() public {
        vm.startPrank(user1);

        registry.recordPayment("pi_pending", 100, "USD", PaymentRegistry.Status.Pending, "{}");
        registry.recordPayment("pi_completed", 200, "USD", PaymentRegistry.Status.Completed, "{}");
        registry.recordPayment("pi_failed", 300, "USD", PaymentRegistry.Status.Failed, "{}");
        registry.recordPayment("pi_refunded", 400, "USD", PaymentRegistry.Status.Refunded, "{}");

        vm.stopPrank();

        // Verify each status
        assertTrue(registry.getPayment(user1, "pi_pending").status == PaymentRegistry.Status.Pending);
        assertTrue(registry.getPayment(user1, "pi_completed").status == PaymentRegistry.Status.Completed);
        assertTrue(registry.getPayment(user1, "pi_failed").status == PaymentRegistry.Status.Failed);
        assertTrue(registry.getPayment(user1, "pi_refunded").status == PaymentRegistry.Status.Refunded);
    }

    // ========================================================================
    // VALIDATION TESTS (REVERTS)
    // ========================================================================

    /**
     * @notice Test empty payment ID reverts
     * @dev Should reject empty string
     */
    function testRevertEmptyPaymentId() public {
        vm.expectRevert("Invaid Payment ID");
        
        vm.prank(user1);
        registry.recordPayment(
            "", // Empty payment ID
            1000,
            "USD",
            PaymentRegistry.Status.Completed,
            "{}"
        );
    }

    /**
     * @notice Test zero amount reverts
     * @dev Should reject 0 amount
     */
    function testRevertZeroAmount() public {
        vm.expectRevert("Amount must be Positive");
        
        vm.prank(user1);
        registry.recordPayment(
            "pi_test",
            0, // Zero amount
            "USD",
            PaymentRegistry.Status.Completed,
            "{}"
        );
    }

    // ========================================================================
    // STATUS UPDATE TESTS
    // ========================================================================

    /**
     * @notice Test updating payment status
     * @dev Verifies status can be changed after creation
     */
    function testUpdatePaymentStatus() public {
        string memory paymentId = "pi_status_update";

        vm.startPrank(user1);
        
        // Create with Pending status
        registry.recordPayment(
            paymentId,
            1000,
            "USD",
            PaymentRegistry.Status.Pending,
            "{}"
        );

        // Update to Completed
        registry.updatePaymentStatus(paymentId, PaymentRegistry.Status.Completed);
        
        vm.stopPrank();

        // Verify status changed
        PaymentRegistry.Payment memory p = registry.getPayment(user1, paymentId);
        assertTrue(p.status == PaymentRegistry.Status.Completed);
    }

    /**
     * @notice Test updating to Refunded status
     * @dev Simulates refund flow
     */
    function testUpdateToRefunded() public {
        string memory paymentId = "pi_refund";

        vm.startPrank(user1);
        
        // Create completed payment
        registry.recordPayment(
            paymentId,
            5000,
            "USD",
            PaymentRegistry.Status.Completed,
            "{}"
        );

        // Refund
        registry.updatePaymentStatus(paymentId, PaymentRegistry.Status.Refunded);
        
        vm.stopPrank();

        // Verify refunded
        assertTrue(
            registry.getPayment(user1, paymentId).status == 
            PaymentRegistry.Status.Refunded
        );
    }

    /**
     * @notice Test status update emits event
     * @dev Verifies PaymentStatusUpdated event
     */
    function testUpdateStatusEmitsEvent() public {
        string memory paymentId = "pi_event_update";

        vm.startPrank(user1);
        
        registry.recordPayment(
            paymentId,
            1000,
            "USD",
            PaymentRegistry.Status.Pending,
            "{}"
        );

        // Expect event
        vm.expectEmit(true, true, false, true);
        emit PaymentRegistry.PaymentStatusUpdated(
            user1,
            paymentId,
            PaymentRegistry.Status.Completed
        );

        // Update status
        registry.updatePaymentStatus(paymentId, PaymentRegistry.Status.Completed);
        
        vm.stopPrank();
    }

    /**
     * @notice Test updating non-existent payment reverts
     * @dev Should fail if payment doesn't exist
     */
    function testRevertUpdateNonExistentPayment() public {
        vm.expectRevert("Payment ID does not exist");
        
        vm.prank(user1);
        registry.updatePaymentStatus(
            "pi_does_not_exist",
            PaymentRegistry.Status.Completed
        );
    }

    /**
     * @notice Test user can't update another user's payment
     * @dev Verifies access control by msg.sender
     */
    function testCannotUpdateOtherUserPayment() public {
        string memory paymentId = "pi_user1_payment";

        // User1 creates payment
        vm.prank(user1);
        registry.recordPayment(
            paymentId,
            1000,
            "USD",
            PaymentRegistry.Status.Completed,
            "{}"
        );

        // User2 tries to update (should fail - payment doesn't exist for user2)
        vm.expectRevert("Payment ID does not exist");
        
        vm.prank(user2);
        registry.updatePaymentStatus(paymentId, PaymentRegistry.Status.Refunded);
    }

    // ========================================================================
    // QUERY TESTS
    // ========================================================================

    /**
     * @notice Test getPaymentCounts returns correct count
     * @dev Verifies count function
     */
    function testGetPaymentCounts() public {
        vm.startPrank(user1);
        
        // Initially 0
        assertEq(registry.getPaymentCounts(user1), 0);

        // Add 5 payments
        for (uint i = 0; i < 5; i++) {
            registry.recordPayment(
                string(abi.encodePacked("pi_", vm.toString(i))),
                100,
                "USD",
                PaymentRegistry.Status.Completed,
                "{}"
            );
        }
        
        vm.stopPrank();

        // Should be 5
        assertEq(registry.getPaymentCounts(user1), 5);
    }

    /**
     * @notice Test getUserPayments returns all payment IDs
     * @dev Verifies payment ID list retrieval
     */
    function testGetUserPayments() public {
        vm.startPrank(user1);
        
        registry.recordPayment("pi_1", 100, "USD", PaymentRegistry.Status.Completed, "{}");
        registry.recordPayment("pi_2", 200, "EUR", PaymentRegistry.Status.Completed, "{}");
        registry.recordPayment("pi_3", 300, "GBP", PaymentRegistry.Status.Completed, "{}");
        
        vm.stopPrank();

        string[] memory ids = registry.getUserPayments(user1);
        
        assertEq(ids.length, 3);
        assertEq(ids[0], "pi_1");
        assertEq(ids[1], "pi_2");
        assertEq(ids[2], "pi_3");
    }

    /**
     * @notice Test getPayment for non-existent payment
     * @dev Should return empty struct
     */
    function testGetNonExistentPayment() public {
        PaymentRegistry.Payment memory p = registry.getPayment(
            user1,
            "pi_does_not_exist"
        );

        // Should have empty/default values
        assertEq(bytes(p.paymentId).length, 0);
        assertEq(p.amount, 0);
        assertEq(bytes(p.currency).length, 0);
        assertEq(p.timestamp, 0);
        assertTrue(p.status == PaymentRegistry.Status.Pending); // Default enum
    }

    /**
     * @notice Test empty user has no payments
     * @dev Verifies default state
     */
    function testEmptyUserHasNoPayments() public {
        address emptyUser = address(0x999);

        assertEq(registry.getPaymentCounts(emptyUser), 0);
        
        string[] memory ids = registry.getUserPayments(emptyUser);
        assertEq(ids.length, 0);
    }

    // ========================================================================
    // EDGE CASE TESTS
    // ========================================================================

    /**
     * @notice Test very large amount
     * @dev Verifies uint256 max works
     */
    function testLargeAmount() public {
        uint256 maxAmount = type(uint256).max;

        vm.prank(user1);
        registry.recordPayment(
            "pi_large",
            maxAmount,
            "USD",
            PaymentRegistry.Status.Completed,
            "{}"
        );

        PaymentRegistry.Payment memory p = registry.getPayment(user1, "pi_large");
        assertEq(p.amount, maxAmount);
    }

    /**
     * @notice Test long payment ID string
     * @dev Verifies string handling
     */
    function testLongPaymentId() public {
        string memory longId = "pi_very_long_payment_id_with_lots_of_characters_0123456789";

        vm.prank(user1);
        registry.recordPayment(
            longId,
            1000,
            "USD",
            PaymentRegistry.Status.Completed,
            "{}"
        );

        PaymentRegistry.Payment memory p = registry.getPayment(user1, longId);
        assertEq(p.paymentId, longId);
    }

    /**
     * @notice Test complex JSON metadata
     * @dev Verifies metadata string storage
     */
    function testComplexMetadata() public {
        string memory metadata = '{"customer":"alice","email":"alice@example.com","items":[{"id":1,"name":"Product A"}]}';

        vm.prank(user1);
        registry.recordPayment(
            "pi_metadata",
            5000,
            "USD",
            PaymentRegistry.Status.Completed,
            metadata
        );

        PaymentRegistry.Payment memory p = registry.getPayment(user1, "pi_metadata");
        assertEq(p.metadata, metadata);
    }

    /**
     * @notice Test empty metadata
     * @dev Verifies empty string works
     */
    function testEmptyMetadata() public {
        vm.prank(user1);
        registry.recordPayment(
            "pi_no_metadata",
            1000,
            "USD",
            PaymentRegistry.Status.Completed,
            "" // Empty metadata
        );

        PaymentRegistry.Payment memory p = registry.getPayment(user1, "pi_no_metadata");
        assertEq(bytes(p.metadata).length, 0);
    }

    /**
     * @notice Test various currency codes
     * @dev Verifies different currency strings
     */
    function testVariousCurrencies() public {
        string[5] memory currencies = ["USD", "EUR", "GBP", "JPY", "BTC"];

        vm.startPrank(user1);
        
        for (uint i = 0; i < currencies.length; i++) {
            registry.recordPayment(
                string(abi.encodePacked("pi_", vm.toString(i))),
                1000,
                currencies[i],
                PaymentRegistry.Status.Completed,
                "{}"
            );
        }
        
        vm.stopPrank();

        // Verify all currencies saved correctly
        for (uint i = 0; i < currencies.length; i++) {
            PaymentRegistry.Payment memory p = registry.getPayment(
                user1,
                string(abi.encodePacked("pi_", vm.toString(i)))
            );
            assertEq(p.currency, currencies[i]);
        }
    }

    /**
     * @notice Test timestamp is set correctly
     * @dev Verifies block.timestamp usage
     */
    function testTimestamp() public {
        uint256 timeBefore = block.timestamp;

        vm.prank(user1);
        registry.recordPayment(
            "pi_time",
            1000,
            "USD",
            PaymentRegistry.Status.Completed,
            "{}"
        );

        PaymentRegistry.Payment memory p = registry.getPayment(user1, "pi_time");
        
        assertGe(p.timestamp, timeBefore); // Greater than or equal
        assertLe(p.timestamp, block.timestamp); // Less than or equal
    }

    // ========================================================================
    // FUZZ TESTS
    // ========================================================================

    /**
     * @notice Fuzz test with random payment data
     * @dev Foundry runs with random inputs
     */
    function testFuzz_RecordPayment(
        string memory paymentId,
        uint256 amount,
        string memory currency
    ) public {
        // Skip invalid inputs
        vm.assume(bytes(paymentId).length > 0);
        vm.assume(amount > 0);

        vm.prank(user1);
        registry.recordPayment(
            paymentId,
            amount,
            currency,
            PaymentRegistry.Status.Completed,
            "{}"
        );

        PaymentRegistry.Payment memory p = registry.getPayment(user1, paymentId);
        assertEq(p.amount, amount);
    }

    /**
     * @notice Fuzz test status updates
     * @dev Tests with random status values
     */
    function testFuzz_UpdateStatus(
        string memory paymentId,
        uint8 statusIndex
    ) public {
        // Skip invalid inputs
        vm.assume(bytes(paymentId).length > 0);
        vm.assume(statusIndex <= 3); // 0-3 for enum values

        PaymentRegistry.Status status = PaymentRegistry.Status(statusIndex);

        vm.startPrank(user1);
        
        registry.recordPayment(
            paymentId,
            1000,
            "USD",
            PaymentRegistry.Status.Pending,
            "{}"
        );

        registry.updatePaymentStatus(paymentId, status);
        
        vm.stopPrank();

        assertTrue(registry.getPayment(user1, paymentId).status == status);
    }        
}

