// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import "forge-std/Script.sol";
import "../src/omni/AutoDcaReactiveOmni.sol";
import "../src/omni/DcaVaultOmni.sol";

/// @notice Deploys the Omni AutoDCA pair on Reactive Lasna (5318007),
///         reusing the already-live tokens, swap pool and clock from the
///         2026-11-18 legacy deploy (see DEPLOY-LOG.md). After this script:
///         fund both contracts' reserves via
///         `cast send 0x8888…8888 "depositTo(address)" <addr> --value …`
///         and run the demo (approve → deposit → createPlan → tick).
///         Run:
///           forge script script/DeployOmni.s.sol --rpc-url lasna \
///             --private-key $PRIVATE_KEY --broadcast
contract DeployOmni is Script {
    address internal constant SYSTEM = 0x8888888888888888888888888888888888888888;
    // Live since 2026-11-18 (DEPLOY-LOG.md §2); plain EVM contracts whose
    // state carried over the Lasna Omni migration.
    address internal constant USDT = 0xa0Fc3740a90ae793494718f8bbE1e29022B9eb8F;
    address internal constant RETH = 0xBd93dF91b0ebf8C344A7eA82f078078Bce15f23c;
    address internal constant POOL = 0x3a90341db4Ba0b76041570410857A6c136983F8d;
    address internal constant CLOCK = 0x2346eF54311f02D815D3dC2f958bddEe24C68C09;

    function run() external {
        vm.startBroadcast();

        AutoDcaReactiveOmni rsc = new AutoDcaReactiveOmni(CLOCK);
        DcaVaultOmni vault = new DcaVaultOmni(SYSTEM, address(rsc), USDT, RETH, POOL);
        rsc.setVault(address(vault));

        vm.stopBroadcast();

        console.log("AutoDcaReactiveOmni", address(rsc));
        console.log("DcaVaultOmni       ", address(vault));
    }
}
