// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "forge-std/Test.sol";
import "../src/TestToken.sol";
import "../src/SimpleSwap.sol";
import "../src/DcaClock.sol";
import "../src/DcaVault.sol";
import "../src/AutoDcaReactive.sol";
import "reactive-lib/interfaces/IReactive.sol";

/// @notice Minimal stand-in for the Reactive system contract, etched at
///         the well-known service address so AbstractReactive detects
///         "not in VM" and records subscriptions against this mock.
contract MockSystemContract {
    struct Sub {
        uint256 chainId;
        address contractAddr;
        uint256 topic0;
    }

    Sub[] public subs;

    function subscribe(
        uint256 chain_id,
        address _contract,
        uint256 topic_0,
        uint256,
        uint256,
        uint256
    ) external {
        subs.push(Sub(chain_id, _contract, topic_0));
    }

    function unsubscribe(address, uint256, uint256, uint256, uint256) external {}

    function debt(address) external pure returns (uint256) {
        return 0;
    }

    function subsCount() external view returns (uint256) {
        return subs.length;
    }
}

contract AutoDcaTest is Test {
    address internal constant SERVICE = 0x0000000000000000000000000000000000fffFfF;
    address internal constant CALLBACK_PROXY = 0x8888888888888888888888888888888888888888;

    TestToken usd;
    TestToken asset;
    SimpleSwap pool;
    DcaClock clock;
    DcaVault vault;
    address user = address(0xA11CE);

    function setUp() public {
        usd = new TestToken("DCA Dollar", "USDt", 6);
        asset = new TestToken("Reactive Ether", "rETHt", 18);
        pool = new SimpleSwap(address(usd), address(asset));
        asset.mint(address(pool), 1_000 ether); // pool inventory
        clock = new DcaClock();
        vault = new DcaVault(CALLBACK_PROXY, address(usd), address(asset), address(pool));

        usd.mint(user, 1_000e6);
        vm.startPrank(user);
        usd.approve(address(vault), type(uint256).max);
        vault.deposit(100e6);
        vault.createPlan(60, 10e6);
        vm.stopPrank();
    }

    function testDepositAndPlan() public view {
        assertEq(vault.usdBalance(user), 100e6);
        (uint64 interval, uint64 nextDue, uint256 perBuy, bool active) = vault.plans(user);
        assertEq(interval, 60);
        assertEq(perBuy, 10e6);
        assertTrue(active);
        assertEq(nextDue, uint64(block.timestamp));
    }

    function testExecuteBuyHappyPath() public {
        vm.prank(CALLBACK_PROXY);
        vault.executeBuy(address(this), user);
        assertEq(vault.usdBalance(user), 90e6);
        // 10 USD at $2,500/ASSET = 0.004 ASSET
        assertEq(vault.assetBalance(user), 0.004 ether);
        (, uint64 nextDue,,) = vault.plans(user);
        assertEq(nextDue, uint64(block.timestamp) + 60);
    }

    function testExecuteBuyNotDueIsNoOp() public {
        vm.prank(CALLBACK_PROXY);
        vault.executeBuy(address(this), user);
        vm.prank(CALLBACK_PROXY);
        vault.executeBuy(address(this), user); // not due yet
        assertEq(vault.usdBalance(user), 90e6);
        assertEq(vault.assetBalance(user), 0.004 ether);
    }

    function testExecuteBuyRejectsStranger() public {
        vm.prank(address(0xBAD));
        vm.expectRevert("Authorized sender only");
        vault.executeBuy(address(this), user);
    }

    function testExecuteBuyRejectsWrongRvm() public {
        vm.prank(CALLBACK_PROXY);
        vm.expectRevert("Authorized RVM ID only");
        vault.executeBuy(address(0xDEAD), user);
    }

    function testOutOfFundsCancelsPlan() public {
        // Drain to below one buy, then execute.
        vm.prank(user);
        vault.withdrawUsd(95e6);
        vm.prank(CALLBACK_PROXY);
        vault.executeBuy(address(this), user);
        (,,, bool active) = vault.plans(user);
        assertFalse(active);
    }

    function testWithdrawAsset() public {
        vm.prank(CALLBACK_PROXY);
        vault.executeBuy(address(this), user);
        vm.prank(user);
        vault.withdrawAsset(0.004 ether);
        assertEq(asset.balanceOf(user), 0.004 ether);
    }

    function _tickLog(address u) internal view returns (IReactive.LogRecord memory log) {
        log = IReactive.LogRecord({
            chain_id: 5318007,
            _contract: address(clock),
            topic_0: uint256(keccak256("Tick(address,uint256)")),
            topic_1: uint256(uint160(u)),
            topic_2: 0,
            topic_3: 0,
            data: abi.encode(block.timestamp),
            block_number: block.number,
            op_code: 0,
            block_hash: 0,
            tx_hash: 0xabc,
            log_index: 0
        });
    }

    function testReactiveForwardsTick() public {
        // No system contract etched -> RSC deploys in "VM" mode.
        AutoDcaReactive rsc = new AutoDcaReactive(address(clock), address(vault));
        vm.expectEmit(true, true, true, false, address(rsc));
        emit IReactive.Callback(
            5318007,
            address(vault),
            1_000_000,
            abi.encodeWithSignature("executeBuy(address,address)", address(0), user)
        );
        rsc.react(_tickLog(user));
    }

    function testReactiveSubscribesOnChain() public {
        MockSystemContract mock = new MockSystemContract();
        vm.etch(SERVICE, address(mock).code);
        AutoDcaReactive rsc = new AutoDcaReactive(address(clock), address(vault));
        assertEq(MockSystemContract(SERVICE).subsCount(), 1);
        (uint256 chainId, address contractAddr, uint256 topic0) =
            MockSystemContract(SERVICE).subs(0);
        assertEq(chainId, 5318007);
        assertEq(contractAddr, address(clock));
        assertEq(topic0, uint256(keccak256("Tick(address,uint256)")));
        assertTrue(address(rsc) != address(0));
    }
}
