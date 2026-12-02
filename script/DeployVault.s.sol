// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { Script, console } from "forge-std/Script.sol";
import { IPayable } from "@reactive/interfaces/IPayable.sol";
import { LegacyVault } from "../src/LegacyVault.sol";

/// @notice Deploy LegacyVault to Sepolia (chain 11155111).
/// Env: REACTOR (Lasna reactor address), HEIR (heir address).
/// @dev forge script script/DeployVault.s.sol --rpc-url sepolia --broadcast --private-key $PRIVATE_KEY
contract DeployVault is Script {
    address internal constant CALLBACK_PROXY = 0xAa14d9Cd0f788Ca23d11805986C1d8bd035D23b4;
    uint256 internal constant THRESHOLD = 90; // demo: 90s inactivity

    function run() external returns (address vault) {
        address reactor = vm.envAddress("REACTOR");
        address heir = vm.envAddress("HEIR");
        vm.startBroadcast();
        LegacyVault v = new LegacyVault(IPayable(payable(CALLBACK_PROXY)), reactor, heir, THRESHOLD);
        vm.stopBroadcast();
        console.log("LegacyVault deployed:", address(v));
        console.log("heir:", v.heir());
        console.log("threshold:", v.threshold());
        return address(v);
    }
}
