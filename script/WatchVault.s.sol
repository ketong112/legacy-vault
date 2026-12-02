// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { Script, console } from "forge-std/Script.sol";
import { LegacyReactor } from "../src/LegacyReactor.sol";

/// @notice Attach the deployed vault to the reactor on Lasna.
/// Env: REACTOR, VAULT.
/// @dev forge script script/WatchVault.s.sol --rpc-url lasna --broadcast --private-key $PRIVATE_KEY
contract WatchVault is Script {
    function run() external {
        address reactor = vm.envAddress("REACTOR");
        address vault = vm.envAddress("VAULT");
        vm.startBroadcast();
        LegacyReactor(payable(reactor)).watchVault(vault);
        vm.stopBroadcast();
        console.log("watchVault done:", vault);
    }
}
