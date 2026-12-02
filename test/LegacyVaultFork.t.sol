// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { Test } from "forge-std/Test.sol";
import { IPayable } from "@reactive/interfaces/IPayable.sol";
import { LegacyVault } from "../src/LegacyVault.sol";

/// @notice Fork test against real Sepolia: deploys the vault pointing at the
/// REAL callback proxy and proves the proxy address carries code + the release
/// path works end to end (proxy pranked, as the real proxy would call it).
contract LegacyVaultForkTest is Test {
    address internal constant PROXY = 0xAa14d9Cd0f788Ca23d11805986C1d8bd035D23b4;
    address internal constant REACTOR = 0x00000000000000000000000000000000DeaDBeef;

    function testForkVaultAgainstRealProxy() public {
        vm.createSelectFork("sepolia");
        assertGt(PROXY.code.length, 0, "callback proxy has no code on Sepolia");
        address heir = makeAddr("heir");
        LegacyVault vault = new LegacyVault(IPayable(payable(PROXY)), REACTOR, heir, 90);
        // The CREATE-derived vault address may already hold ETH on real Sepolia.
        uint256 vaultPreExisting = address(vault).balance;
        vm.deal(address(this), 1 ether);
        vault.deposit{ value: 0.5 ether }();
        vault.checkIn();
        vm.warp(block.timestamp + 91);
        uint256 heirBefore = heir.balance;
        vm.prank(PROXY);
        vault.release(REACTOR);
        assertTrue(vault.released());
        assertEq(heir.balance - heirBefore, vaultPreExisting + 0.5 ether);
    }
}
