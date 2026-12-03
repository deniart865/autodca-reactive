// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import "./ISystemContract.sol";

/// @notice Diagnostic probe: does same-chain (Lasna -> Lasna) callback
///         delivery work at all right now? Subscribes to DcaClock ticks and
///         requests a callback to ITSELF; ping() emits Pinged when the
///         callback is delivered. Throwaway testnet diagnostic, not part
///         of the AutoDCA product contracts.
contract SelfCallbackProbe {
    address public constant SYSTEM = 0x8888888888888888888888888888888888888888;
    uint256 public constant REACTIVE_IGNORE =
        0xa65f96fc951c35ead38878e0f0b7a3c744a6f5ccc1476b313353ce31712313ad;

    address public immutable owner;
    address public immutable clock;
    uint256 public pingCount;

    event Reacted(address indexed user);
    event Pinged(address indexed reactiveSender, uint256 count);

    error NotSystem(address caller);
    error NotProxy(address caller);
    error BadSender(address sender);

    constructor(address clock_) payable {
        owner = msg.sender;
        clock = clock_;
        ISystemContract(SYSTEM).subscribe(
            block.chainid,
            clock_,
            uint256(keccak256("Tick(address,uint256)")),
            REACTIVE_IGNORE,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE
        );
    }

    function react(LogRecord calldata log) external {
        if (msg.sender != SYSTEM) revert NotSystem(msg.sender);
        if (log.contractAddress != clock) return;
        if (log.topic0 != uint256(keccak256("Tick(address,uint256)"))) return;
        address user = address(uint160(log.topic1));
        emit Reacted(user);
        ISystemContract(SYSTEM).requestCallbackV_1_0(
            ISystemContract.CallbackConfiguration_V_1_0({
                chainId: block.chainid,
                recipient: address(this),
                gasLimit: 1_000_000,
                payload: abi.encodeWithSignature("ping(address)", address(0))
            })
        );
    }

    function ping(address reactiveSender) external {
        if (msg.sender != SYSTEM) revert NotProxy(msg.sender);
        if (reactiveSender != address(this)) revert BadSender(reactiveSender);
        pingCount++;
        emit Pinged(reactiveSender, pingCount);
    }

    function pay(uint256 amount) external {
        if (msg.sender != SYSTEM) revert NotSystem(msg.sender);
        (bool ok,) = payable(SYSTEM).call{value: amount}("");
        require(ok, "pay failed");
    }

    receive() external payable {}
}
