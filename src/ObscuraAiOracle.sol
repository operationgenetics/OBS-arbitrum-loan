// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/**
 * @title IObscuraAiOracle
 * @notice Read-only interface to the on-chain credit-risk model used by
 *         ObscuraLoan. All inputs are on-chain credit features maintained by
 *         the pool itself; there is no off-chain signer.
 */
interface IObscuraAiOracle {
    struct CreditFeatures {
        uint256 earnedScore;    // on-chain earned score (500..850)
        uint256 fullRepayments; // completed loans that paid interest
        uint256 defaults;       // liquidated loans
        uint256 interestPaid;   // cumulative interest paid, token base units
        uint256 tenure;         // seconds since the first loan was opened
        bool    pqcEnrolled;    // hybrid PQC key registered
    }

    function modelVersion() external pure returns (string memory);
    function maxDelta() external pure returns (uint256);
    function scoreAdjustment(CreditFeatures calldata features) external pure returns (int256);
}

/**
 * @title ObscuraAiOracle
 * @notice Deterministic on-chain AI credit-risk model for ObscuraLoan.
 *
 *  The pool deploys this contract automatically in its constructor and wires
 *  the address as its immutable `AI_ORACLE`. The oracle is always enabled,
 *  stateless, ownerless, non-upgradeable and makes no external calls. It takes
 *  only on-chain borrower features and returns a bounded score adjustment of
 *  at most +/-50 points; the pool clamps the effective score to 500..850.
 *
 *  Model (version "obscura-onchain-ai-v1"):
 *    Positive signals
 *      - completed interest-paying loans: +3 each, up to 5 loans (+15 max)
 *      - cumulative interest paid:        +4 to +20 across OBS thresholds
 *      - hybrid PQC enrolment:            +5
 *      - tenure after a paid full repayment: +1 per 30 days, max +10
 *    Negative signal
 *      - defaults:                        -25 each, max -50
 *
 *  The maximum positive adjustment is exactly +50, so an earned score of 800
 *  can reach the 850 effective ceiling — but never unlock the 150% top tier
 *  without the other gates (earned score >= 800, PQC enrolment, pool capacity
 *  and reserve coverage).
 */
contract ObscuraAiOracle is IObscuraAiOracle {
    uint256 public constant MAX_DELTA = 50;
    uint256 private constant DAY = 1 days;
    uint256 private constant OBS_UNIT = 1e18;

    /// @inheritdoc IObscuraAiOracle
    function modelVersion() external pure returns (string memory) {
        return "obscura-onchain-ai-v1";
    }

    /// @inheritdoc IObscuraAiOracle
    function maxDelta() external pure returns (uint256) {
        return MAX_DELTA;
    }

    /// @inheritdoc IObscuraAiOracle
    function scoreAdjustment(CreditFeatures calldata f)
        external pure returns (int256 adj)
    {
        // 1. Completed interest-paying loans: +3 each, capped at 5 loans.
        uint256 reps = f.fullRepayments > 5 ? 5 : f.fullRepayments;
        adj += int256(reps * 3);

        // 2. Interest actually paid: skin in the game, up to +20.
        uint256 paid = f.interestPaid;
        if (paid >= 10_000 * OBS_UNIT)      adj += 20;
        else if (paid >= 1_000 * OBS_UNIT)  adj += 16;
        else if (paid >= 100 * OBS_UNIT)    adj += 12;
        else if (paid >= 10 * OBS_UNIT)     adj += 8;
        else if (paid >= OBS_UNIT)          adj += 4;

        // 3. Hybrid PQC enrolment signals security hygiene.
        if (f.pqcEnrolled) adj += 5;

        // 4. Relationship tenure counts only after a repayment was demonstrated.
        if (f.fullRepayments > 0 && f.tenure > 0) {
            uint256 months = f.tenure / (30 * DAY);
            if (months > 10) months = 10;
            adj += int256(months);
        }

        // 5. Defaults are a hard negative signal.
        if (f.defaults > 0) {
            uint256 d = f.defaults > 2 ? 2 : f.defaults;
            adj -= int256(d * 25);
        }

        // 6. Hard bound. A caller can never receive more than +/-MAX_DELTA.
        if (adj > int256(MAX_DELTA))  adj = int256(MAX_DELTA);
        if (adj < -int256(MAX_DELTA)) adj = -int256(MAX_DELTA);
    }
}
