// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { Script, console } from "forge-std/Script.sol";
import { IPayable } from "@reactive/interfaces/IPayable.sol";
import { LegacyVault } from "../src/LegacyVault.sol";

/// @notice Deploy LegacyVault to Sepolia (chain 11155111).
/// Env: REACTOR (Lasna reactor address), HEIR (heir address).
/// @dev forge script script/DeployVault.s.sol --rpc-url sepolia --broadcast --private-key $PRIVATE_KEY
contract DeployVault is Script {
    // Sepolia callback proxy per CURRENT docs (dev.reactive.network/origins-and-destinations)
    // + PROVEN on-chain 2 Dec 2026: the relayer delivered our loop-#1 callback via this
    // proxy (Sepolia tx 0xdb8d066264621e9d2359c7158e3b24b46d3e90d5f7afd0905a1294c19da3d1d5).
    // 0xc9f36411 is the LEGACY proxy (listed only on /legacy/ docs, zero activity in 10h)
    // — a vault deployed with it can NEVER receive a callback (proven: loop #1 rejected).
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
