// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

/// @notice Minimal stand-in for the Reactive system contract (0x8888...8888),
/// etched over that address in tests. Records calls as events (storage of the
/// etched copy is separate from this instance, so events are the channel).
contract MockSystem {
    event Subscribed(uint256 chainId, address contractAddr, uint256 topic0);
    event Unsubscribed(uint256 chainId, address contractAddr, uint256 topic0);
    event CallbackRequested(uint256 chainId, address recipient, uint64 gasLimit, bytes payload);

    receive() external payable {}

    function debt(address) external pure returns (uint256) {
        return 0;
    }

    function pay(uint256) external {}

    function subscribe(uint256 chainId_, address contract_, uint256 topic0_, uint256, uint256, uint256) external {
        emit Subscribed(chainId_, contract_, topic0_);
    }

    function unsubscribe(uint256 chainId_, address contract_, uint256 topic0_, uint256, uint256, uint256) external {
        emit Unsubscribed(chainId_, contract_, topic0_);
    }

    function requestCallbackV_1_0(CallbackConfig memory config_) external {
        emit CallbackRequested(config_.chainId, config_.recipient, config_.gasLimit, config_.payload);
    }

    function requestCallback(uint8, bytes memory) external {}

    struct CallbackConfig {
        uint256 chainId;
        address recipient;
        uint64 gasLimit;
        bytes payload;
    }
}
