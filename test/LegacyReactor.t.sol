// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { Test } from "forge-std/Test.sol";
import { Vm } from "forge-std/Vm.sol";
import { IReactive } from "@reactive/interfaces/IReactive.sol";
import { LegacyReactor } from "../src/LegacyReactor.sol";
import { MockSystem } from "./MockSystem.sol";

contract LegacyReactorTest is Test {
    address internal constant SYSTEM = 0x8888888888888888888888888888888888888888;
    address internal constant LEGACY_SYSTEM = 0x0000000000000000000000000000000000fffFfF;
    uint256 internal constant CRON10_TOPIC0 =
        0x04463f7c1651e6b9774d7f85c85bb94654e3c46ca79b0c16fb16d4183307b687;
    uint256 internal constant SEPOLIA = 11155111;
    uint256 internal constant THRESHOLD = 90;

    LegacyReactor internal reactor;
    address internal vault = makeAddr("vault");

    function setUp() public {
        MockSystem mock = new MockSystem();
        vm.etch(SYSTEM, address(mock).code);
        reactor = new LegacyReactor(THRESHOLD);
    }

    function _log(uint256 topic0_) internal view returns (IReactive.LogRecord memory) {
        return IReactive.LogRecord({
            chainId: SEPOLIA,
            contractAddress: vault,
            topic0: topic0_,
            topic1: 0,
            topic2: 0,
            topic3: 0,
            data: "",
            blockNumber: block.number,
            opCode: 0,
            blockHash: 0,
            txHash: 0,
            logIndex: 0
        });
    }

    function testWatchVaultSubscribes() public {
        vm.recordLogs();
        reactor.watchVault(vault);
        assertEq(reactor.vault(), vault);
        Vm.Log[] memory logs = vm.getRecordedLogs();
        bool found;
        for (uint256 i; i < logs.length; i++) {
            if (logs[i].topics[0] == MockSystem.Subscribed.selector) found = true;
        }
        assertTrue(found, "subscribe event not emitted");
    }

    function testWatchVaultOnlyOwnerOnce() public {
        reactor.watchVault(vault);
        vm.expectRevert(abi.encodeWithSelector(LegacyReactor.VaultAlreadySet.selector, vault));
        reactor.watchVault(makeAddr("vault2"));
        vm.prank(makeAddr("stranger"));
        vm.expectRevert();
        LegacyReactor r2 = new LegacyReactor(THRESHOLD);
        r2.watchVault(vault);
    }

    function testReactCheckInUpdatesLastSeen() public {
        reactor.watchVault(vault);
        vm.warp(block.timestamp + 1000);
        uint256 checkInTopic = uint256(keccak256("CheckedIn(address,uint256)"));
        vm.prank(SYSTEM);
        reactor.react(_log(checkInTopic));
        assertEq(reactor.lastSeen(), block.timestamp);
        assertFalse(reactor.released());
    }

    function testReactOnlySystem() public {
        vm.expectRevert();
        reactor.react(_log(CRON10_TOPIC0));
    }

    function testCronNoReleaseBeforeThresholdPlusMargin() public {
        reactor.watchVault(vault);
        vm.warp(block.timestamp + THRESHOLD + 59);
        vm.recordLogs();
        vm.prank(SYSTEM);
        reactor.react(_log(CRON10_TOPIC0));
        assertFalse(reactor.released());
        Vm.Log[] memory logs = vm.getRecordedLogs();
        for (uint256 i; i < logs.length; i++) {
            assertTrue(logs[i].topics[0] != MockSystem.CallbackRequested.selector, "callback fired too early");
        }
    }

    function testCronReleasesAfterThresholdPlusMargin() public {
        reactor.watchVault(vault);
        vm.warp(block.timestamp + THRESHOLD + 61);
        vm.recordLogs();
        vm.prank(SYSTEM);
        reactor.react(_log(CRON10_TOPIC0));
        assertTrue(reactor.released());
        Vm.Log[] memory logs = vm.getRecordedLogs();
        bool callback;
        bool unsub;
        for (uint256 i; i < logs.length; i++) {
            if (logs[i].topics[0] == MockSystem.CallbackRequested.selector) {
                callback = true;
                (uint256 chainId, address recipient, uint64 gasLimit, bytes memory payload) =
                    abi.decode(logs[i].data, (uint256, address, uint64, bytes));
                assertEq(chainId, SEPOLIA);
                assertEq(recipient, vault);
                assertTrue(gasLimit > 0);
                assertEq(bytes4(payload), bytes4(keccak256("release(address)")));
            }
            if (logs[i].topics[0] == MockSystem.Unsubscribed.selector) unsub = true;
        }
        assertTrue(callback, "no callback requested");
        assertTrue(unsub, "no unsubscribe after release");
    }

    function testNoSecondRelease() public {
        reactor.watchVault(vault);
        vm.warp(block.timestamp + THRESHOLD + 61);
        vm.prank(SYSTEM);
        reactor.react(_log(CRON10_TOPIC0));
        vm.recordLogs();
        vm.warp(block.timestamp + 1000);
        vm.prank(SYSTEM);
        reactor.react(_log(CRON10_TOPIC0));
        Vm.Log[] memory logs = vm.getRecordedLogs();
        for (uint256 i; i < logs.length; i++) {
            assertTrue(logs[i].topics[0] != MockSystem.CallbackRequested.selector, "second callback fired");
        }
    }
}
