// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import "../src/ObscuraLoan.sol";

/**
 * @notice Arbitrum One deployment.
 *
 *  PRECONDITION: the OBS ERC-20 must already be deployed. The constructor
 *  probes `code.length` and `totalSupply()` and reverts with TokenNotDeployed
 *  otherwise — deliberately, so a pool can never be pointed at an empty address.
 *
 *  Credit scoring is entirely on-chain: the constructor deploys and enables
 *  the immutable deterministic `ObscuraAiOracle` (bounded +/-50 adjustment) on
 *  top of the algorithmic earned score. The contract has no owner, no pause,
 *  no upgrade path, no parameter setter and no off-chain signer.
 *
 *  DEPLOYMENT PROFILES:
 *  ==================
 *  • Default  (FOUNDRY_PROFILE=default)   : optimizer_runs=200, via_ir=false
 *  • Production (FOUNDRY_PROFILE=production): optimizer_runs=1000, via_ir=true
 *    → SMALLEST bytecode & lowest deploy gas
 *    → Recommended for mainnet/lowest-cost deploys
 *
 *  Usage:
 *    FOUNDRY_PROFILE=production forge script script/Deploy.s.sol \
 *      --rpc-url $ARB_RPC_URL --broadcast
 *
 *  Or use the interactive QR deploy flow:
 *    node deploy/deploy.js --qr
 *
 *  Environment Variables:
 *    OBS_TOKEN       OBS address (default: matches OBS_ARBITRUM_ONE constant)
 *    ARB_RPC_URL     Arbitrum RPC (default: https://arb1.arbitrum.io/rpc)
 */
contract Deploy is Script {
    function run() external returns (ObscuraLoan pool) {
        // address(0) selects ObscuraLoan.OBS_ARBITRUM_ONE
        address obs = vm.envOr("OBS_TOKEN", address(0));

        vm.startBroadcast();
        pool = new ObscuraLoan(obs);
        vm.stopBroadcast();

        console2.log("ObscuraLoan :", address(pool));
        console2.log("OBS token   :", address(pool.OBS()));
        console2.log("PQCHOTS     :", pool.PQCHOTS_VERIFIER());
        console2.log("AI oracle   :", pool.AI_ORACLE());
        console2.log("AI enabled  :", pool.AI_ORACLE_ENABLED());
    }
}
