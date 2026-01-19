# RiskGauge

An oracle-fed protocol that tokenizes financial risk assessment accuracy, allowing users to derive synthetic risk exposure on the Stacks blockchain.

## Overview

RiskGauge is a decentralized finance (DeFi) protocol built in Clarity that enables authorized oracles to submit risk assessments for various assets, which are then tokenized and tradeable. Users can take synthetic positions (LONG or SHORT) on risk scores, creating a market for risk prediction accuracy.

The protocol introduces two fungible tokens:
- **Risk Assessment Token (RAT)**: Represents tokenized risk assessment accuracy, minted to oracles based on their confidence levels
- **Synthetic Risk Token (SRT)**: Represents derived synthetic risk exposure, minted when users open positions

## Features

### Oracle-Based Risk Assessment System
- Authorized oracles submit risk assessments with scores (0-1000) and confidence levels
- Oracle performance tracking with accuracy scores updated via verification
- Assessment validity period of approximately 7 days (1008 blocks)
- New oracles start with a neutral accuracy score of 500

### Synthetic Risk Positions
- Users can open LONG or SHORT positions on asset risk scores
- Collateral-based system with 150% collateral ratio
- Profit/Loss calculated based on risk score movements
- Position tracking with up to 50 positions per user

### Token Economics
- RAT tokens minted to oracles based on assessment confidence
- RAT tokens used as collateral for synthetic positions
- SRT tokens represent active synthetic exposure
- Protocol fee rate of 2.5% (configurable)

### Security Features
- Owner-only administrative functions
- Oracle authorization system
- Assessment expiration validation
- Collateral ratio enforcement

## Technical Specifications

| Parameter | Value |
|-----------|-------|
| Language | Clarity |
| Blockchain | Stacks |
| Risk Score Range | 0-1000 (representing 0.0% - 100.0%) |
| Assessment Validity | 1008 blocks (~7 days) |
| Collateral Ratio | 150% (1500 basis points) |
| Protocol Fee Rate | 2.5% (25 basis points) |
| Max User Positions | 50 |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-UNAUTHORIZED | Caller not authorized for this action |
| u101 | ERR-NOT-ORACLE | Caller is not an authorized oracle |
| u102 | ERR-INVALID-RISK-SCORE | Risk score outside valid range |
| u103 | ERR-ASSESSMENT-NOT-FOUND | Assessment ID does not exist |
| u104 | ERR-INSUFFICIENT-BALANCE | Insufficient token balance |
| u105 | ERR-INVALID-AMOUNT | Invalid amount specified |
| u106 | ERR-ASSESSMENT-EXPIRED | Assessment has expired |
| u107 | ERR-ALREADY-ORACLE | Address is already an oracle |
| u108 | ERR-ORACLE-NOT-FOUND | Oracle address not found |
| u109 | ERR-POSITION-NOT-FOUND | Position ID does not exist |
| u110 | ERR-INVALID-COLLATERAL | Invalid collateral amount |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v1.0.0 or higher)
- [Node.js](https://nodejs.org/) (v16 or higher)
- [npm](https://www.npmjs.com/) or [yarn](https://yarnpkg.com/)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/RiskGauge.git
cd RiskGauge
```

2. Install dependencies:
```bash
cd RiskGauge_contract
npm install
```

3. Verify installation:
```bash
clarinet check
```

## Usage Examples

### Oracle Management

Add a new oracle (contract owner only):
```clarity
(contract-call? .RiskGauge add-oracle 'ST1ORACLE...)
```

Remove an oracle (contract owner only):
```clarity
(contract-call? .RiskGauge remove-oracle 'ST1ORACLE...)
```

### Submitting Risk Assessments

Oracles submit assessments with asset ID, risk score, and confidence:
```clarity
;; Submit assessment for asset "BTC-USD" with risk score 350 (35.0%) and confidence 800
(contract-call? .RiskGauge submit-risk-assessment "BTC-USD" u350 u800)
```

### Opening Synthetic Positions

Users can open LONG or SHORT positions:
```clarity
;; Open a LONG position on "BTC-USD" with 1000 RAT tokens as collateral
(contract-call? .RiskGauge open-synthetic-position "BTC-USD" "LONG" u1000)

;; Open a SHORT position on "ETH-USD" with 500 RAT tokens as collateral
(contract-call? .RiskGauge open-synthetic-position "ETH-USD" "SHORT" u500)
```

### Closing Positions

Close a position to realize profit/loss:
```clarity
(contract-call? .RiskGauge close-synthetic-position u1)
```

### Token Transfers

Transfer RAT tokens:
```clarity
(contract-call? .RiskGauge transfer-rat u100 tx-sender 'ST1RECIPIENT... none)
```

Transfer SRT tokens:
```clarity
(contract-call? .RiskGauge transfer-srt u100 tx-sender 'ST1RECIPIENT... none)
```

### Querying Data

```clarity
;; Get risk assessment by ID
(contract-call? .RiskGauge get-risk-assessment u1)

;; Get latest risk data for an asset
(contract-call? .RiskGauge get-asset-risk-data "BTC-USD")

;; Check if address is an authorized oracle
(contract-call? .RiskGauge is-authorized-oracle 'ST1ORACLE...)

;; Get oracle statistics
(contract-call? .RiskGauge get-oracle-stats 'ST1ORACLE...)

;; Get synthetic position details
(contract-call? .RiskGauge get-synthetic-position u1)

;; Get user's position IDs
(contract-call? .RiskGauge get-user-positions 'ST1USER...)

;; Get token balances
(contract-call? .RiskGauge get-rat-balance 'ST1USER...)
(contract-call? .RiskGauge get-srt-balance 'ST1USER...)

;; Check if assessment is still valid
(contract-call? .RiskGauge is-assessment-valid u1)

;; Get protocol configuration
(contract-call? .RiskGauge get-protocol-config)
```

## Contract Functions Documentation

### Public Functions

#### Oracle Management

| Function | Parameters | Description |
|----------|------------|-------------|
| `add-oracle` | `(oracle principal)` | Adds a new authorized oracle. Owner only. |
| `remove-oracle` | `(oracle principal)` | Removes an authorized oracle. Owner only. |

#### Risk Assessment

| Function | Parameters | Description |
|----------|------------|-------------|
| `submit-risk-assessment` | `(asset-id string-ascii 32)`, `(risk-score uint)`, `(confidence uint)` | Submits a new risk assessment. Oracle only. Mints RAT tokens based on confidence. |
| `verify-assessment` | `(assessment-id uint)`, `(actual-outcome uint)` | Verifies an assessment and updates oracle accuracy. Owner only. |

#### Synthetic Positions

| Function | Parameters | Description |
|----------|------------|-------------|
| `open-synthetic-position` | `(asset-id string-ascii 32)`, `(position-type string-ascii 8)`, `(collateral-amount uint)` | Opens a LONG or SHORT synthetic position. Burns RAT collateral, mints SRT tokens. |
| `close-synthetic-position` | `(position-id uint)` | Closes an active position. Burns SRT tokens, returns collateral with PnL adjustment. |

#### Token Transfers

| Function | Parameters | Description |
|----------|------------|-------------|
| `transfer-rat` | `(amount uint)`, `(sender principal)`, `(recipient principal)`, `(memo optional buff 34)` | Transfers RAT tokens between accounts. |
| `transfer-srt` | `(amount uint)`, `(sender principal)`, `(recipient principal)`, `(memo optional buff 34)` | Transfers SRT tokens between accounts. |

### Read-Only Functions

| Function | Returns | Description |
|----------|---------|-------------|
| `get-risk-assessment` | `optional tuple` | Returns assessment data by ID |
| `get-asset-risk-data` | `optional tuple` | Returns latest risk data for an asset |
| `get-oracle-stats` | `optional tuple` | Returns oracle performance statistics |
| `is-authorized-oracle` | `bool` | Checks if address is an authorized oracle |
| `get-synthetic-position` | `optional tuple` | Returns position data by ID |
| `get-user-positions` | `list uint` | Returns list of user's position IDs |
| `get-total-assessments` | `uint` | Returns total number of assessments |
| `get-rat-balance` | `uint` | Returns RAT token balance for account |
| `get-srt-balance` | `uint` | Returns SRT token balance for account |
| `is-assessment-valid` | `bool` | Checks if assessment is not expired |
| `get-protocol-config` | `tuple` | Returns protocol configuration parameters |

## Deployment Guide

### Local Development

1. Start a local Clarinet console:
```bash
cd RiskGauge_contract
clarinet console
```

2. Deploy and test in the console environment.

### Testnet Deployment

1. Configure your deployment settings in `settings/Devnet.toml` or `settings/Testnet.toml`.

2. Generate deployment plan:
```bash
clarinet deployments generate --testnet
```

3. Apply the deployment:
```bash
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Ensure thorough testing on testnet.

2. Configure mainnet settings in `settings/Mainnet.toml`.

3. Generate and review deployment plan:
```bash
clarinet deployments generate --mainnet
```

4. Apply deployment (requires STX for transaction fees):
```bash
clarinet deployments apply --mainnet
```

## Testing

Run the test suite:
```bash
cd RiskGauge_contract
npm test
```

Or using Clarinet directly:
```bash
clarinet test
```

## Security Notes

### Access Control
- Only the contract owner (deployer) can add/remove oracles and verify assessments
- Only authorized oracles can submit risk assessments
- Users can only close their own positions
- Token transfers require sender authorization

### Risk Considerations
- **Oracle Trust**: The protocol relies on oracle accuracy; malicious or inaccurate oracles can affect user positions
- **Assessment Expiration**: Positions cannot be opened against expired assessments (older than ~7 days)
- **Collateral Risk**: Users can lose up to 100% of their collateral if risk scores move significantly against their position
- **No Liquidation Mechanism**: The current implementation does not include automatic liquidation; positions must be manually closed

### Best Practices
- Verify oracle addresses before adding them to the authorized list
- Monitor oracle accuracy scores regularly
- Users should understand the 150% collateral requirement before opening positions
- Consider the assessment expiration when timing position entries

### Audit Status
This contract has not been formally audited. Use at your own risk. A professional security audit is recommended before mainnet deployment.

## Project Structure

```
RiskGauge/
├── README.md
├── .gitignore
└── RiskGauge_contract/
    ├── Clarinet.toml
    ├── contracts/
    │   └── RiskGauge.clar
    ├── settings/
    ├── tests/
    ├── package.json
    ├── tsconfig.json
    └── vitest.config.js
```

## License

This project is open source. See LICENSE file for details.

## Contributing

Contributions are welcome. Please submit issues and pull requests to the project repository.

## Support

For questions and support, please open an issue on the project repository.
