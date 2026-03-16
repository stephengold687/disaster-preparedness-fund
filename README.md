
## Overview

This smart contract enables communities to collaboratively fund and monitor disaster preparedness initiatives. Each project represents a specific emergency readiness effort (emergency shelter upgrades, medical supply stockpiles, evacuation route improvements, etc.) that can be funded by community members and tracked through its lifecycle.

## Core Features

### Project Management
- Create disaster preparedness projects with funding goals and deadlines
- Track project status (pending, active, funded, completed, cancelled)
- Monitor milestone completion and progress updates
- Enable community oversight through transparent on-chain records

### Tokenized Funding
- Contributors receive proportional tokens representing their stake
- Tokens track contribution amounts and project ownership
- Automatic token distribution based on funding amounts
- Token-based voting rights for project decisions

### Fund Allocation
- Multi-stage fund releases tied to milestone completion
- Project owner requests for fund withdrawals with justification
- Community approval mechanism for large expenditures
- Emergency fund access with oversight controls

### Verification System
- Project milestone verification by authorized validators
- Progress reporting requirements at defined intervals
- Evidence submission for completed work
- Dispute resolution for contested milestones

## Contract Functions

### Project Creation
- `create-project`: Initialize new preparedness projects
- `update-project-status`: Modify project state
- `add-milestone`: Define project checkpoints
- `submit-progress-report`: Document advancement

### Funding Operations
- `contribute-to-project`: Add funds to active projects
- `withdraw-funds`: Release funds for approved expenditures
- `refund-contributor`: Return funds from cancelled projects
- `claim-tokens`: Mint contributor tokens

### Governance
- `vote-on-release`: Approve fund withdrawal requests
- `verify-milestone`: Validate completed checkpoints
- `flag-project`: Report concerns or issues
- `resolve-dispute`: Handle contested decisions

### Queries
- `get-project-details`: Retrieve project information
- `get-contribution-amount`: Check contributor stake
- `get-milestone-status`: View checkpoint progress
- `calculate-voting-power`: Determine token-based influence

## Data Structures

### Project Record
- Unique identifier and descriptive metadata
- Funding goal, raised amount, and deadline
- Owner address and validator assignments
- Status flags and milestone tracking
- Creation timestamp and update history

### Contribution Record
- Contributor address and project reference
- Funding amount and token allocation
- Contribution timestamp
- Refund eligibility status

### Milestone Record
- Description and completion criteria
- Assigned fund allocation percentage
- Verification status and validator
- Evidence links and completion date

## Security Features

- Owner-only administrative functions
- Deadline enforcement for project lifecycle
- Balance verification before withdrawals
- Contribution limits and anti-spam measures
- Emergency pause functionality

## Usage Workflow

1. **Project Initialization**: Community leader creates project with details and funding target
2. **Community Funding**: Members contribute STX and receive proportional tokens
3. **Milestone Tracking**: Project advances through defined checkpoints
4. **Fund Release**: Owner requests withdrawals upon milestone completion
5. **Verification**: Validators confirm work completion before fund release
6. **Project Completion**: Final funds released after all milestones verified

## Configuration

The contract includes configurable parameters:
- Minimum and maximum project duration
- Contribution limits per address
- Voting thresholds for approvals
- Validator requirements
- Emergency access controls

## Testing

Run contract validation:
```bash
clarinet check
```

## Project Structure

```
disaster-preparedness-fund/
├── contracts/
│   └── disaster-preparedness-fund.clar
├── tests/
├── settings/
├── docs/
├── Clarinet.toml
├── package.json
└── README.md
```

## License

MIT
