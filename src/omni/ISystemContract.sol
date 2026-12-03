// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

/// @title Minimal interface to the Reactive Network (Omni) system contract.
/// @notice Hand-written subset of the public system-contract API, following
///         the official Reactive documentation (dev.reactive.network,
///         "Reactive Contracts" / "Callback Contracts"). Only the methods
///         AutoDCA uses are declared.
interface ISystemContract {
    /// @notice Configuration for a version 1.0 callback request.
    struct CallbackConfiguration_V_1_0 {
        uint256 chainId; // destination network
        address recipient; // target contract on the destination chain
        uint64 gasLimit; // execution gas limit
        bytes payload; // ABI-encoded function call
    }

    /// @notice Subscribe the calling reactive contract to matching logs.
    function subscribe(
        uint256 chainId_,
        address contract_,
        uint256 topic0_,
        uint256 topic1_,
        uint256 topic2_,
        uint256 topic3_
    ) external;

    /// @notice Remove a subscription matching all six arguments exactly.
    function unsubscribe(
        uint256 chainId_,
        address contract_,
        uint256 topic0_,
        uint256 topic1_,
        uint256 topic2_,
        uint256 topic3_
    ) external;

    /// @notice Ask the network to deliver a callback on the destination chain.
    function requestCallbackV_1_0(CallbackConfiguration_V_1_0 memory config_) external;

    /// @notice Credit an account's reserves (clears its debt first).
    function depositTo(address account_) external payable;

    /// @notice Outstanding debt of an account.
    function debt(address account_) external view returns (uint256);

    /// @notice Reserve balance of an account.
    function reserves(address account_) external view returns (uint256);
}

/// @notice Normalized form of an EVM log delivered to `react()`.
struct LogRecord {
    uint256 chainId;
    address contractAddress;
    uint256 topic0;
    uint256 topic1;
    uint256 topic2;
    uint256 topic3;
    bytes data;
    uint256 blockNumber;
    uint256 opCode;
    uint256 blockHash;
    uint256 txHash;
    uint256 logIndex;
}
