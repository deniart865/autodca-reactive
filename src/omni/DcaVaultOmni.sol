// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import "./ISystemContract.sol";
import "../TestToken.sol";
import "../SimpleSwap.sol";

/// @title DcaVaultOmni — "set it and forget it" DCA vault (Omni API).
/// @notice Users deposit USD, set a plan (amount per buy + interval), and
///         then never touch it again. A reactive contract watches DcaClock
///         ticks and calls back into `executeBuy`, which performs the buy
///         through SimpleSwap. Only the Reactive callback proxy may call
///         `executeBuy`, and only for the authorized reactive contract
///         (checked via the address the proxy injects as first argument).
contract DcaVaultOmni {
    struct Plan {
        uint64 interval; // seconds between buys
        uint64 nextDue; // timestamp of the next scheduled buy
        uint256 amountPerBuy; // USD (6 dp) spent per buy
        bool active;
    }

    /// @notice Callback proxy / service provider that bills this contract.
    address public immutable callbackProxy;
    /// @notice The reactive contract authorized to trigger buys.
    address public immutable reactiveSender;
    TestToken public immutable usd;
    TestToken public immutable asset;
    SimpleSwap public immutable swapPool;

    mapping(address => Plan) public plans;
    mapping(address => uint256) public usdBalance;
    mapping(address => uint256) public assetBalance;

    event Deposited(address indexed user, uint256 amount);
    event PlanCreated(address indexed user, uint64 interval, uint256 amountPerBuy);
    event PlanCancelled(address indexed user);
    event BuyExecuted(address indexed user, uint256 usdSpent, uint256 assetBought, uint64 nextDue);
    event Withdrawn(address indexed user, address indexed token, uint256 amount);

    constructor(
        address callbackProxy_,
        address reactiveSender_,
        address usd_,
        address asset_,
        address swapPool_
    ) {
        callbackProxy = callbackProxy_;
        reactiveSender = reactiveSender_;
        usd = TestToken(usd_);
        asset = TestToken(asset_);
        swapPool = SimpleSwap(swapPool_);
    }

    modifier onlyProxy() {
        require(msg.sender == callbackProxy, "only callback proxy");
        _;
    }

    function deposit(uint256 amount) external {
        require(usd.transferFrom(msg.sender, address(this), amount), "transfer");
        usdBalance[msg.sender] += amount;
        emit Deposited(msg.sender, amount);
    }

    /// @notice Create (or replace) a DCA plan. The first buy is due
    ///         immediately, so the next tick executes it.
    function createPlan(uint64 interval, uint256 amountPerBuy) external {
        require(interval >= 10, "interval too small");
        require(amountPerBuy > 0, "amount");
        require(usdBalance[msg.sender] >= amountPerBuy, "fund plan first");
        plans[msg.sender] = Plan({
            interval: interval,
            nextDue: uint64(block.timestamp),
            amountPerBuy: amountPerBuy,
            active: true
        });
        emit PlanCreated(msg.sender, interval, amountPerBuy);
    }

    function cancelPlan() external {
        plans[msg.sender].active = false;
        emit PlanCancelled(msg.sender);
    }

    /// @notice Called through the Reactive callback proxy when the reactive
    ///         contract reacts to a DcaClock tick. The first argument is
    ///         replaced by the proxy with the reactive contract's address.
    function executeBuy(address reactive_, address user) external onlyProxy {
        require(reactive_ == reactiveSender, "only reactive sender");
        Plan storage plan = plans[user];
        if (!plan.active) return;
        if (block.timestamp < plan.nextDue) return;
        if (usdBalance[user] < plan.amountPerBuy) {
            plan.active = false; // out of funds: stop the plan quietly
            emit PlanCancelled(user);
            return;
        }

        usdBalance[user] -= plan.amountPerBuy;
        usd.approve(address(swapPool), plan.amountPerBuy);
        uint256 bought = swapPool.swap(plan.amountPerBuy);
        assetBalance[user] += bought;

        uint64 next = plan.nextDue + plan.interval;
        // If we fell behind (missed ticks), snap forward instead of
        // bursting several buys in a row.
        plan.nextDue = next > block.timestamp ? next : uint64(block.timestamp) + plan.interval;
        emit BuyExecuted(user, plan.amountPerBuy, bought, plan.nextDue);
    }

    function withdrawUsd(uint256 amount) external {
        require(usdBalance[msg.sender] >= amount, "balance");
        usdBalance[msg.sender] -= amount;
        require(usd.transfer(msg.sender, amount), "transfer");
        emit Withdrawn(msg.sender, address(usd), amount);
    }

    function withdrawAsset(uint256 amount) external {
        require(assetBalance[msg.sender] >= amount, "balance");
        assetBalance[msg.sender] -= amount;
        require(asset.transfer(msg.sender, amount), "transfer");
        emit Withdrawn(msg.sender, address(asset), amount);
    }

    /// @notice Let the callback proxy collect payment shortfalls.
    function pay(uint256 amount) external onlyProxy {
        require(address(this).balance >= amount, "Insufficient funds");
        if (amount > 0) {
            (bool success,) = payable(callbackProxy).call{value: amount}(new bytes(0));
            require(success, "Transfer failed");
        }
    }

    /// @notice Settle outstanding debt to the proxy from the balance.
    function coverDebt() external {
        uint256 owed = ISystemContract(callbackProxy).debt(address(this));
        if (owed > 0) {
            ISystemContract(callbackProxy).depositTo{value: owed}(address(this));
        }
    }

    receive() external payable {}
}
