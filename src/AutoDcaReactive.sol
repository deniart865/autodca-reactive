// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "reactive-lib/abstract-base/AbstractReactive.sol";

/// @title AutoDcaReactive — the reactive brain of the DCA automation.
/// @notice Deployed on Reactive Lasna. Subscribes to DcaClock `Tick`
///         events on Lasna and, for every tick, emits a Callback that
///         makes DcaVault execute the user's scheduled buy. No keeper,
///         no off-chain bot: the schedule lives on-chain and the vault
///         itself enforces due times and balances.
contract AutoDcaReactive is AbstractReactive {
    uint256 public constant LASNA_CHAIN_ID = 5318007;
    uint64 public constant CALLBACK_GAS = 1_000_000;
    uint256 public constant TICK_TOPIC = uint256(keccak256("Tick(address,uint256)"));

    address public immutable clock;
    address public immutable vault;

    event TickForwarded(address indexed user, uint256 originTx);

    constructor(address _clock, address _vault) payable {
        clock = _clock;
        vault = _vault;
        if (!vm) {
            service.subscribe(
                LASNA_CHAIN_ID,
                _clock,
                TICK_TOPIC,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE,
                REACTIVE_IGNORE
            );
        }
    }

    function react(LogRecord calldata log) external override vmOnly {
        require(log.chain_id == LASNA_CHAIN_ID, "origin");
        require(log._contract == clock, "source");
        require(log.topic_0 == TICK_TOPIC, "topic");
        address user = address(uint160(log.topic_1));
        // The first argument is a placeholder: the Reactive Network
        // replaces it with this contract's RVM ID on delivery.
        bytes memory payload = abi.encodeWithSignature(
            "executeBuy(address,address)", address(0), user
        );
        emit TickForwarded(user, log.tx_hash);
        emit Callback(LASNA_CHAIN_ID, vault, CALLBACK_GAS, payload);
    }
}
