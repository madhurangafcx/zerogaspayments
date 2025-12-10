// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Script.sol";
import "../src/account/PaymentAccountFactory.sol";
import "../src/account/Paymaster.sol";
import "../src/PaymentRegistry.sol";
import "lib/account-abstraction/contracts/interfaces/IEntryPoint.sol";

contract DeployPayment is Script {
    function run() external {
        uint256 key = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(key);

        // Reference bundler's EntryPoint (don't deploy new one)
        IEntryPoint entryPoint = IEntryPoint(
            0x4337084D9E255Ff0702461CF8895CE9E3b5Ff108
        );

        // Deploy Factory (creates smart wallets)
        PaymentAccountFactory factory = new PaymentAccountFactory();
        
        // Deploy PaymentRegistry (stores payment data)
        PaymentRegistry registry = new PaymentRegistry();
        
        // Deploy Paymaster (sponsors gas)
        Paymaster paymaster = new Paymaster(entryPoint);

        // Log addresses
        console.log("EntryPoint:", address(entryPoint));
        console.log("Factory:", address(factory));
        console.log("PaymentRegistry:", address(registry));
        console.log("Paymaster:", address(paymaster));

        vm.stopBroadcast();
    }
}