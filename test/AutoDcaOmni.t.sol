// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import "forge-std/Test.sol";
import "../src/TestToken.sol";
import "../src/SimpleSwap.sol";
import "../src/DcaClock.sol";
import "../src/omni/ISystemContract.sol";
import "../src/omni/AutoDcaReactiveOmni.sol";
import "../src/omni/DcaVaultOmni.sol";

/// @notice Minimal stand-in for the Omni system contract, etched at
///         0x8888…8888 so the reactive contract can subscribe and request
///         callbacks against recorded state.
contract MockOmniSystem {
    struct Sub {
        uint256 chainId;
        address contractAddr;
        uint256 topic0;
    }

    Sub[] public subs;
    uint256 public callbackCount;
    uint256 public lastChainId;
    address public lastRecipient;
    uint64 public lastGasLimit;
    bytes public lastPayload;

    function subscribe(
        uint256 chainId_,
        address contract_,
        uint256 topic0_,
        uint256,
        uint256,
        uint256
    ) external {
        subs.push(Sub(chainId_, contract_, topic0_));
    }

    function unsubscribe(uint256, address, uint256, uint256, uint256, uint256) external {}

    function requestCallbackV_1_0(ISystemContract.CallbackConfiguration_V_1_0 memory config_)
        external
    {
        callbackCount++;
        lastChainId = config_.chainId;
        lastRecipient = config_.recipient;
        lastGasLimit = config_.gasLimit;
        lastPayload = config_.payload;
    }

    function depositTo(address) external payable {}

    function debt(address) external pure returns (uint256) {
        return 0;
    }

    function reserves(address) external pure returns (uint256) {
        return 0;
    }

    function subsCount() external view returns (uint256) {
        return subs.length;
    }
}

contract AutoDcaOmniTest is Test {
    address internal constant SYSTEM = 0x8888888888888888888888888888888888888888;

    TestToken usd;
    TestToken asset;
    SimpleSwap pool;
    DcaClock clock;
    AutoDcaReactiveOmni rsc;
    DcaVaultOmni vault;
    address user = address(0xA11CE);

    function setUp() public {
        MockOmniSystem mock = new MockOmniSystem();
        vm.etch(SYSTEM, address(mock).code);

        usd = new TestToken("DCA Dollar", "USDt", 6);
        asset = new TestToken("Reactive Ether", "rETHt", 18);
        pool = new SimpleSwap(address(usd), address(asset));
        asset.mint(address(pool), 1_000 ether);
        clock = new DcaClock();

        rsc = new AutoDcaReactiveOmni(address(clock));
        vault = new DcaVaultOmni(SYSTEM, address(rsc), address(usd), address(asset), address(pool));
        rsc.setVault(address(vault));

        usd.mint(user, 1_000e6);
        vm.startPrank(user);
        usd.approve(address(vault), type(uint256).max);
        vault.deposit(100e6);
        vault.createPlan(60, 10e6);
        vm.stopPrank();
    }

    function _tickLog(address u) internal view returns (LogRecord memory log) {
        log = LogRecord({
            chainId: block.chainid,
            contractAddress: address(clock),
            topic0: uint256(keccak256("Tick(address,uint256)")),
            topic1: uint256(uint160(u)),
            topic2: 0,
            topic3: 0,
            data: abi.encode(block.timestamp),
            blockNumber: block.number,
            opCode: 2,
            blockHash: 0,
            txHash: 0xabc,
            logIndex: 0
        });
    }

    function testSubscribesOnDeploy() public view {
        MockOmniSystem mock = MockOmniSystem(SYSTEM);
        assertEq(mock.subsCount(), 1);
        (uint256 chainId, address contractAddr, uint256 topic0) = mock.subs(0);
        assertEq(chainId, block.chainid);
        assertEq(contractAddr, address(clock));
        assertEq(topic0, uint256(keccak256("Tick(address,uint256)")));
    }

    function testReactRequestsCallbackToVault() public {
        vm.prank(SYSTEM);
        rsc.react(_tickLog(user));
        MockOmniSystem mock = MockOmniSystem(SYSTEM);
        assertEq(mock.callbackCount(), 1);
        assertEq(mock.lastChainId(), block.chainid);
        assertEq(mock.lastRecipient(), address(vault));
        assertEq(mock.lastGasLimit(), 1_000_000);
        assertEq(
            mock.lastPayload(),
            abi.encodeWithSignature("executeBuy(address,address)", address(0), user)
        );
    }

    function testReactRejectsStranger() public {
        vm.prank(address(0xBAD));
        vm.expectRevert(
            abi.encodeWithSelector(AutoDcaReactiveOmni.NotSystem.selector, address(0xBAD))
        );
        rsc.react(_tickLog(user));
    }

    function testReactIgnoresForeignLog() public {
        LogRecord memory log = _tickLog(user);
        log.topic0 = uint256(keccak256("Other()"));
        vm.prank(SYSTEM);
        rsc.react(log);
        assertEq(MockOmniSystem(SYSTEM).callbackCount(), 0);
    }

    function testExecuteBuyHappyPath() public {
        vm.prank(SYSTEM);
        vault.executeBuy(address(rsc), user);
        assertEq(vault.usdBalance(user), 90e6);
        assertEq(vault.assetBalance(user), 0.004 ether);
        (, uint64 nextDue,,) = vault.plans(user);
        assertEq(nextDue, uint64(block.timestamp) + 60);
    }

    function testExecuteBuyNotDueIsNoOp() public {
        vm.prank(SYSTEM);
        vault.executeBuy(address(rsc), user);
        vm.prank(SYSTEM);
        vault.executeBuy(address(rsc), user);
        assertEq(vault.usdBalance(user), 90e6);
        assertEq(vault.assetBalance(user), 0.004 ether);
    }

    function testExecuteBuyRejectsNonProxy() public {
        vm.prank(address(0xBAD));
        vm.expectRevert("only callback proxy");
        vault.executeBuy(address(rsc), user);
    }

    function testExecuteBuyRejectsWrongReactive() public {
        vm.prank(SYSTEM);
        vm.expectRevert("only reactive sender");
        vault.executeBuy(address(0xDEAD), user);
    }

    function testOutOfFundsCancelsPlan() public {
        vm.prank(user);
        vault.withdrawUsd(95e6);
        vm.prank(SYSTEM);
        vault.executeBuy(address(rsc), user);
        (,,, bool active) = vault.plans(user);
        assertFalse(active);
    }
}
