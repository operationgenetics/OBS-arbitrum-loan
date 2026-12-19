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
 *  DEPLOYMENT PROFILES:
 *  ==================
 *  • Default  (FOUNDRY_PROFILE=default)   : optimizer_runs=200, via_ir=false
 *  • Production (FOUNDRY_PROFILE=production): optimizer_runs=1000, via_ir=true
 *    → SMALLEST bytecode & lowest deploy gas (~7% savings)
 *    → Recommended for mainnet/lowest-cost deploys
 *
 *  Usage (QR code flow with iPhone MetaMask):
 *    # Production profile (recommended - smallest contract size):
 *    FOUNDRY_PROFILE=production forge script script/Deploy.s.sol --rpc-url $ARB_RPC --broadcast
 *
 *    # OR set via environment:
 *    export FOUNDRY_PROFILE=production
 *    forge script script/Deploy.s.sol --rpc-url $ARB_RPC --broadcast
 *
 *  QR Code Deployment:
 *    # Native MetaMask SDK (no WalletConnect relay needed):
 *    forge script script/Deploy.s.sol --rpc-url $ARB_RPC --qr
 *
 *    # Or with this script:
 *    node deploy/deploy.js --qr
 *
 *    # iPhone MetaMask:
 *    # 1. Ensure FOUNDRY_PROFILE=production for smallest bytecode
 *    # 2. Run: node deploy/deploy.js --qr
 *    # 3. Scan QR with MetaMask iPhone app
 *    # 4. Confirm transaction on phone (key stays on device)
 *
 *  Environment Variables:
 *    OBS_TOKEN       OBS address (default: matches OBS_ARBITRUM_ONE constant)
 *    AI_ORACLE       AI oracle address, or empty for address(0) (disabled)
 *    PQC_VERIFIER    WOTS+ verifier contract, or empty for internal library
 *    FOUNDRY_PROFILE Set to "production" for lowest cost (recommended)
 *    ARB_RPC_URL     Arbitrum RPC (default: https://arb1.arbitrum.io/rpc)
 */
contract Deploy is Script {
    function run() external returns (ObscuraLoan pool) {
        // -- Deployment Profile Selection --
        // Force a specific profile; otherwise Foundry reads FOUNDRY_PROFILE env var
        string memory profile = environment("FOUNDRY_PROFILE");

        // address(0) selects ObscuraLoan.OBS_ARBITRUM_ONE
        address obs = vm.envOr("OBS_TOKEN", address(0));
        address ai  = vm.envOr("AI_ORACLE", address(0));
        // address(0) selects internal ObscuraPQC library; set to the PQC WOTS
        // Verifier address to use an external contract instead.
        address pqc = vm.envOr("PQC_VERIFIER", address(0));

        vm.startBroadcast();
        pool = new ObscuraLoan(obs, ai, pqc);
        vm.stopBroadcast();

        console2.log("ObscuraLoan :", address(pool));
        console2.log("OBS token   :", address(pool.OBS()));
        console2.log("AI oracle   :", pool.AI_ORACLE());
        console2.log("PQC verifier:", pool.pqcVerifier());
        if (pool.AI_ORACLE() == address(0)) {
            console2.log("AI scoring  : DISABLED (no privileged key exists)");
        }
    }
}
