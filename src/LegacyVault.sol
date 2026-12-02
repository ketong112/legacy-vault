// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { IPayable } from "@reactive/interfaces/IPayable.sol";
import { AbstractCallback } from "@reactive/base/AbstractCallback.sol";

/// @title LegacyVault — a dead man's switch for crypto inheritance (Ethereum Sepolia)
/// @notice The owner deposits ETH and checks in regularly. If the owner goes
/// silent for longer than `threshold`, a Reactive Network contract on Lasna
/// triggers a callback that releases the whole balance to the heir.
/// @dev The callback entry point `release(address)` is callable ONLY by the
/// Sepolia callback proxy, and only when the payload's first argument matches
/// the authorized reactive contract. The vault ALSO enforces the inactivity
/// threshold itself, so an early or mistaken callback can never release funds.
contract LegacyVault is AbstractCallback {
    event Deposited(address indexed from, uint256 amount);
    event CheckedIn(address indexed user, uint256 timestamp);
    event Released(address indexed heir, uint256 amount);

    address public immutable owner;
    address public immutable heir;
    uint256 public immutable threshold;
    uint256 public lastCheckIn;
    bool public released;

    error NotOwner(address caller);
    error AlreadyReleased();
    error EmptyDeposit();
    error TooEarly(uint256 remaining);

    constructor(IPayable callbackProxy_, address callbackSender_, address heir_, uint256 threshold_)
        AbstractCallback(callbackProxy_, callbackSender_)
    {
        owner = msg.sender;
        heir = heir_;
        threshold = threshold_;
        lastCheckIn = block.timestamp;
    }

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner(msg.sender);
        _;
    }

    receive() external payable override {
        _deposit();
    }

    function deposit() external payable {
        _deposit();
    }

    function _deposit() internal {
        if (released) revert AlreadyReleased();
        if (msg.value == 0) revert EmptyDeposit();
        emit Deposited(msg.sender, msg.value);
    }

    /// @notice Heartbeat: resets the inactivity timer. Only the owner can check in.
    function checkIn() external onlyOwner {
        lastCheckIn = block.timestamp;
        emit CheckedIn(msg.sender, block.timestamp);
    }

    /// @notice Callback from the Reactive Network. Pays the whole balance to the heir.
    /// @param callbackSender_ First payload argument — replaced by the system
    /// contract with the calling reactive contract's address.
    function release(address callbackSender_)
        external
        onlyServiceProvider
        onlyCallbackSender(callbackSender_)
    {
        if (released) revert AlreadyReleased();
        if (block.timestamp - lastCheckIn < threshold) {
            revert TooEarly(threshold - (block.timestamp - lastCheckIn));
        }
        released = true;
        uint256 amount = address(this).balance;
        emit Released(heir, amount);
        (bool ok,) = payable(heir).call{ value: amount }("");
        require(ok, "heir payout failed");
    }
}
