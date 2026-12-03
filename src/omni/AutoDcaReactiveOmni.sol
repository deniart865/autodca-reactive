// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import "./ISystemContract.sol";

/// @title AutoDcaReactiveOmni — the reactive brain of AutoDCA (Omni API).
/// @notice Deployed on Reactive Lasna (Omni fork). Subscribes to DcaClock
///         `Tick` events on the same chain and, for every tick, requests a
///         callback that makes DcaVaultOmni execute the user's scheduled
///         buy. No keeper, no off-chain bot: the schedule lives on-chain
///         and the vault itself enforces due times and balances.
contract AutoDcaReactiveOmni {
    error NotOwner(address caller_);
    error NotSystem(address caller_);

    /// @notice Reactive system contract (same address on Lasna and mainnet).
    address public constant SYSTEM_ADDR = 0x8888888888888888888888888888888888888888;
    /// @notice Wildcard for "any value" in a subscription topic position.
    uint256 public constant REACTIVE_IGNORE =
        0xa65f96fc951c35ead38878e0f0b7a3c744a6f5ccc1476b313353ce31712313ad;
    uint256 public constant TICK_TOPIC = uint256(keccak256("Tick(address,uint256)"));
    uint64 public constant CALLBACK_GAS_LIMIT = 1_000_000;

    ISystemContract internal constant SYSTEM = ISystemContract(SYSTEM_ADDR);

    address public immutable owner;
    address public immutable clock;
    address public vault;

    event TickForwarded(address indexed user, uint256 originTx);
    event VaultSet(address indexed vault);

    constructor(address clock_) payable {
        owner = msg.sender;
        clock = clock_;
        _subscribe();
    }

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner(msg.sender);
        _;
    }

    modifier onlySystem() {
        if (msg.sender != SYSTEM_ADDR) revert NotSystem(msg.sender);
        _;
    }

    /// @notice Point the callback recipient at the deployed vault.
    function setVault(address vault_) external onlyOwner {
        vault = vault_;
        emit VaultSet(vault_);
    }

    /// @notice Stop reacting (and paying for reactions).
    function pause() external onlyOwner {
        _unsubscribe();
    }

    /// @notice Resume: settle any debt from the balance, then re-subscribe.
    function resume() external payable onlyOwner {
        coverDebt();
        _subscribe();
    }

    /// @notice Settle outstanding debt from this contract's balance.
    function coverDebt() public {
        uint256 owed = SYSTEM.debt(address(this));
        if (owed > 0) {
            SYSTEM.depositTo{value: owed}(address(this));
        }
    }

    /// @notice Called by the system contract for every matching log.
    function react(LogRecord calldata log_) external onlySystem {
        if (log_.chainId != block.chainid) return;
        if (log_.contractAddress != clock) return;
        if (log_.topic0 != TICK_TOPIC) return;
        if (vault == address(0)) return;

        address user = address(uint160(log_.topic1));
        // The first argument is a placeholder: the network replaces it
        // with this contract's address on delivery.
        bytes memory payload = abi.encodeWithSignature(
            "executeBuy(address,address)", address(0), user
        );
        emit TickForwarded(user, log_.txHash);
        SYSTEM.requestCallbackV_1_0(
            ISystemContract.CallbackConfiguration_V_1_0({
                chainId: block.chainid,
                recipient: vault,
                gasLimit: CALLBACK_GAS_LIMIT,
                payload: payload
            })
        );
    }

    /// @notice Let the system contract collect payment shortfalls.
    function pay(uint256 amount) external onlySystem {
        require(address(this).balance >= amount, "Insufficient funds");
        if (amount > 0) {
            (bool success,) = payable(SYSTEM_ADDR).call{value: amount}(new bytes(0));
            require(success, "Transfer failed");
        }
    }

    receive() external payable {}

    function _subscribe() internal {
        SYSTEM.subscribe(
            block.chainid,
            clock,
            TICK_TOPIC,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE
        );
    }

    function _unsubscribe() internal {
        SYSTEM.unsubscribe(
            block.chainid,
            clock,
            TICK_TOPIC,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE
        );
    }
}
