// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "forge-std/Script.sol";
import "../src/TestToken.sol";
import "../src/SimpleSwap.sol";
import "../src/DcaClock.sol";
import "../src/DcaVault.sol";
import "../src/AutoDcaReactive.sol";

/// @notice Deploys the whole AutoDCA stack on Reactive Lasna (5318007).
///         Run:
///           forge script script/Deploy.s.sol --rpc-url lasna \
///             --private-key $PRIVATE_KEY --broadcast
///         The deployer needs lREACT (faucet: send Sepolia ETH to
///         0x9b9BB25f1A81078C544C829c5EB7822d747Cf434 on Ethereum Sepolia
///         or 0x2afaFD298b23b62760711756088F75B7409f5967 on Base Sepolia,
///         1 ETH -> 100 lREACT; 0.1 ETH is plenty).
contract Deploy is Script {
    address internal constant CALLBACK_PROXY_LASNA = 0x8888888888888888888888888888888888888888;

    function run() external {
        vm.startBroadcast();

        TestToken usd = new TestToken("DCA Dollar", "USDt", 6);
        TestToken asset = new TestToken("Reactive Ether", "rETHt", 18);
        SimpleSwap pool = new SimpleSwap(address(usd), address(asset));
        DcaClock clock = new DcaClock();
        DcaVault vault = new DcaVault(
            CALLBACK_PROXY_LASNA, address(usd), address(asset), address(pool)
        );
        // Fund the RSC so it can pay subscription/callback debt.
        AutoDcaReactive rsc = new AutoDcaReactive{value: 1 ether}(address(clock), address(vault));

        // Seed the swap pool with ASSET inventory and give the deployer
        // demo USD so the demo flow can run immediately.
        asset.mint(address(pool), 1_000 ether);
        usd.mint(msg.sender, 10_000e6);

        vm.stopBroadcast();

        console.log("USDt        ", address(usd));
        console.log("rETHt       ", address(asset));
        console.log("SimpleSwap  ", address(pool));
        console.log("DcaClock    ", address(clock));
        console.log("DcaVault    ", address(vault));
        console.log("AutoDcaRSC  ", address(rsc));
    }
}
