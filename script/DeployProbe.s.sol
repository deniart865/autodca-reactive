// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import "forge-std/Script.sol";
import "../src/omni/SelfCallbackProbe.sol";

/// @notice Deploy the same-chain self-callback diagnostic probe.
contract DeployProbe is Script {
    address internal constant CLOCK = 0x2346eF54311f02D815D3dC2f958bddEe24C68C09;

    function run() external {
        vm.startBroadcast();
        SelfCallbackProbe probe = new SelfCallbackProbe(CLOCK);
        vm.stopBroadcast();
        console.log("SelfCallbackProbe:", address(probe));
    }
}
