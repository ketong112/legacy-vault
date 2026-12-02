// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { ISystemContract } from "@reactive/interfaces/ISystemContract.sol";
import { IReactive } from "@reactive/interfaces/IReactive.sol";
import { AbstractReactive } from "@reactive/base/AbstractReactive.sol";

/// @title LegacyReactor — watches a LegacyVault on Sepolia from Lasna
/// @notice Subscribes to the vault's CheckedIn events and to Lasna Cron10
/// ticks. If no check-in is seen for `threshold + MARGIN` seconds, it requests
/// a single callback to release the vault to the heir, then unsubscribes from
/// everything so it stops being billed for Cron ticks.
/// @dev MARGIN (60s) covers cross-chain clock skew: the vault enforces
/// `threshold` on Sepolia time, the reactor only fires at threshold + 60s on
/// Lasna time, so the callback can never arrive "too early" at the vault.
contract LegacyReactor is AbstractReactive {
    uint256 public constant SEPOLIA = 11155111;
    uint256 public constant MARGIN = 60;

    uint256 internal constant CRON10_TOPIC0 =
        0x04463f7c1651e6b9774d7f85c85bb94654e3c46ca79b0c16fb16d4183307b687;
    address internal constant LEGACY_SYSTEM_ADDR =
        0x0000000000000000000000000000000000fffFfF;

    address public immutable owner;
    uint256 public immutable threshold;
    uint256 public immutable checkInTopic0;

    address public vault;
    uint256 public lastSeen;
    bool public released;

    error NotOwner(address caller);
    error VaultAlreadySet(address vault);

    event VaultWatched(address indexed vault);
    event ReleaseRequested(address indexed vault, uint256 timestamp);

    constructor(uint256 threshold_) {
        owner = msg.sender;
        threshold = threshold_;
        checkInTopic0 = uint256(keccak256("CheckedIn(address,uint256)"));
        lastSeen = block.timestamp;
        SYSTEM.subscribe(
            block.chainid,
            LEGACY_SYSTEM_ADDR,
            CRON10_TOPIC0,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE
        );
    }

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner(msg.sender);
        _;
    }

    /// @notice Attach a deployed LegacyVault (one-time). Subscribes to its check-ins.
    function watchVault(address vault_) external onlyOwner {
        if (vault != address(0)) revert VaultAlreadySet(vault);
        vault = vault_;
        lastSeen = block.timestamp;
        SYSTEM.subscribe(
            SEPOLIA,
            vault_,
            checkInTopic0,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE
        );
        emit VaultWatched(vault_);
    }

    /// @inheritdoc IReactive
    function react(LogRecord memory log_) external onlySystem {
        if (log_.topic0 == checkInTopic0) {
            lastSeen = block.timestamp;
        } else if (log_.topic0 == CRON10_TOPIC0) {
            if (vault != address(0) && !released && block.timestamp - lastSeen > threshold + MARGIN) {
                released = true;
                SYSTEM.unsubscribe(
                    block.chainid,
                    LEGACY_SYSTEM_ADDR,
                    CRON10_TOPIC0,
                    REACTIVE_IGNORE,
                    REACTIVE_IGNORE,
                    REACTIVE_IGNORE
                );
                SYSTEM.unsubscribe(
                    SEPOLIA,
                    vault,
                    checkInTopic0,
                    REACTIVE_IGNORE,
                    REACTIVE_IGNORE,
                    REACTIVE_IGNORE
                );
                bytes memory payload = abi.encodeWithSignature("release(address)", address(0));
                SYSTEM.requestCallbackV_1_0(
                    ISystemContract.CallbackConfiguration_V_1_0({
                        chainId: SEPOLIA,
                        recipient: vault,
                        gasLimit: 500000,
                        payload: payload
                    })
                );
                emit ReleaseRequested(vault, block.timestamp);
            }
        }
    }
}
