// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { Test } from "forge-std/Test.sol";
import { IPayable } from "@reactive/interfaces/IPayable.sol";
import { LegacyVault } from "../src/LegacyVault.sol";

contract LegacyVaultTest is Test {
    address internal constant PROXY = 0xc9f36411C9897e7F959D99ffca2a0Ba7ee0D7bDA; // Sepolia callback proxy
    address internal constant REACTOR = 0x00000000000000000000000000000000DeaDBeef;

    LegacyVault internal vault;
    address internal heir = makeAddr("heir");
    uint256 internal constant THRESHOLD = 90;

    event Deposited(address indexed from, uint256 amount);
    event CheckedIn(address indexed user, uint256 timestamp);
    event Released(address indexed heir, uint256 amount);

    function setUp() public {
        vault = new LegacyVault(IPayable(payable(PROXY)), REACTOR, heir, THRESHOLD);
    }

    function testDepositAndCheckIn() public {
        vm.deal(address(this), 1 ether);
        vm.expectEmit(true, false, false, true, address(vault));
        emit Deposited(address(this), 0.5 ether);
        vault.deposit{ value: 0.5 ether }();
        assertEq(address(vault).balance, 0.5 ether);

        vm.warp(block.timestamp + 10);
        vm.expectEmit(true, false, false, true, address(vault));
        emit CheckedIn(address(this), block.timestamp);
        vault.checkIn();
        assertEq(vault.lastCheckIn(), block.timestamp);
    }

    function testCheckInOnlyOwner() public {
        vm.prank(makeAddr("stranger"));
        vm.expectRevert(abi.encodeWithSelector(LegacyVault.NotOwner.selector, makeAddr("stranger")));
        vault.checkIn();
    }

    function testReleaseRevertsWhenCalledDirectly() public {
        vm.deal(address(this), 1 ether);
        vault.deposit{ value: 1 ether }();
        vm.warp(block.timestamp + THRESHOLD + 1);
        vm.expectRevert();
        vault.release(REACTOR);
    }

    function testReleaseRevertsWithWrongSender() public {
        vm.deal(address(this), 1 ether);
        vault.deposit{ value: 1 ether }();
        vm.warp(block.timestamp + THRESHOLD + 1);
        vm.prank(PROXY);
        vm.expectRevert();
        vault.release(address(0x1234));
    }

    function testReleaseRevertsTooEarly() public {
        vm.deal(address(this), 1 ether);
        vault.deposit{ value: 1 ether }();
        vm.prank(PROXY);
        vm.expectRevert(abi.encodeWithSelector(LegacyVault.TooEarly.selector, THRESHOLD));
        vault.release(REACTOR);
    }

    function testReleaseSucceedsAfterThreshold() public {
        vm.deal(address(this), 1 ether);
        vault.deposit{ value: 1 ether }();
        vault.checkIn();
        vm.warp(block.timestamp + THRESHOLD + 1);
        uint256 heirBefore = heir.balance;
        vm.prank(PROXY);
        vm.expectEmit(true, false, false, true, address(vault));
        emit Released(heir, 1 ether);
        vault.release(REACTOR);
        assertTrue(vault.released());
        assertEq(heir.balance - heirBefore, 1 ether);
        assertEq(address(vault).balance, 0);
    }

    function testDepositAfterReleaseReverts() public {
        vm.deal(address(this), 2 ether);
        vault.deposit{ value: 1 ether }();
        vm.warp(block.timestamp + THRESHOLD + 1);
        vm.prank(PROXY);
        vault.release(REACTOR);
        vm.expectRevert(LegacyVault.AlreadyReleased.selector);
        vault.deposit{ value: 1 ether }();
    }
}
