// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

/// @title DcaClock — the origin event source for the automation.
/// @notice Anyone may call `tick(user)` to announce "check this user's plan".
///         In production this role is played by any periodic event source —
///         a keeper, an oracle price update, a cron contract. The reactive
///         contract subscribes to `Tick` and the vault itself enforces the
///         schedule, so stray ticks are harmless no-ops.
contract DcaClock {
    event Tick(address indexed user, uint256 timestamp);

    function tick(address user) external {
        emit Tick(user, block.timestamp);
    }
}
