// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { Script, console } from "forge-std/Script.sol";
import { LegacyReactor } from "../src/LegacyReactor.sol";

/// @notice Deploy LegacyReactor to Lasna (chain 5318007).
/// @dev forge script script/DeployReactor.s.sol --rpc-url lasna --broadcast --private-key $PRIVATE_KEY
contract DeployReactor is Script {
    uint256 internal constant THRESHOLD = 90; // demo: 90s inactivity

    function run() external returns (address reactor) {
        vm.startBroadcast();
        LegacyReactor r = new LegacyReactor(THRESHOLD);
        vm.stopBroadcast();
        console.log("LegacyReactor deployed:", address(r));
        console.log("threshold:", r.threshold());
        return address(r);
    }
}
