# ProsperLock - Milestone-Driven Savings Framework

A Clarity smart contract for the Stacks blockchain that enables disciplined wealth building through structured lock mechanisms with milestone-based targets.

## Overview

ProsperLock provides a robust framework for systematic savings by allowing users to establish prosperity locks with defined milestones, track their advancement through installment-based contributions, and build financial reserves incrementally. The protocol encourages consistent saving discipline while maintaining controlled access to accumulated reserves.

## Features

### Core Functionality

- **Prosperity Locks**: Create personalized lock mechanisms with specific milestone targets
- **Flexible Installments**: Submit contributions of any amount according to your schedule
- **Real-time Advancement Tracking**: Monitor advancement rate and deficit amounts
- **Reserve Release System**: Access accumulated reserves with a small early release fee (default 1%)
- **Complete Operation History**: Full ledger of all installments, releases, and incentives

### Advanced Features

- **Dynamic Milestone Revision**: Adjust savings milestones as financial goals evolve
- **Lock Operation Control**: Suspend and resume installments by toggling lock status
- **Incentive Distribution**: System controller can distribute incentive credits to reward consistency
- **Comprehensive Profiling**: Track total installments, releases, and incentive credits earned
- **Compound Mode**: Enable automatic compounding of incentives (configuration only)

## Contract Architecture

### Data Maps

1. **prosperity-locks**: Stores lock configuration and current state for each participant
2. **participant-profile**: Tracks cumulative installment, release, and incentive data
3. **operation-log**: Complete record of all lock operations
4. **participant-operation-index**: Counter for operation IDs per participant

### Key Functions

#### Public Functions

- `establish-lock`: Initialize a new prosperity lock with custom parameters
- `submit-installment`: Deposit funds into your lock reserves
- `release-reserves`: Withdraw reserves (subject to early release fee)
- `revise-milestone`: Update your savings milestone
- `toggle-lock-operation`: Activate or suspend your lock
- `distribute-incentive`: (Controller only) Award incentive credits to participants

#### Read-Only Functions

- `get-lock-state`: Retrieve complete lock information
- `get-participant-profile`: View cumulative statistics
- `compute-lock-advancement`: Get advancement rate and deficit amount
- `get-operation-record`: Look up specific operation details
- `get-release-fee`: Check current early release fee rate

## Usage Examples

### Establishing a Lock

```clarity
(contract-call? .prosperlock establish-lock 
  "Home Down Payment" 
  u10000000000  ;; Milestone: 10000 STX
  u200000000    ;; Suggested installment: 200 STX
  u2880         ;; Installment period: ~20 days
  true          ;; Compound mode active
)
```

### Submitting an Installment

```clarity
(contract-call? .prosperlock submit-installment u300000000) ;; Install 300 STX
```

### Checking Lock Advancement

```clarity
(contract-call? .prosperlock compute-lock-advancement tx-sender)
;; Returns: { advancement-rate: u4500, deficit-amount: u5500000000 }
;; (45% complete, 5500 STX deficit)
```

### Releasing Reserves

```clarity
(contract-call? .prosperlock release-reserves u1000000000) ;; Release 1000 STX
;; Returns net amount after 1% fee: u990000000 (990 STX)
```

## Fee Structure

- **Early Release Fee**: 1% (100 basis points) by default
- **Maximum Fee**: Capped at 10% (1000 basis points)
- **Fee Adjustment**: Only system controller can modify

The early release fee incentivizes long-term commitment to savings goals while still permitting reserve access during financial emergencies.

## Security Features

- **Controller-only Functions**: Administrative operations restricted to system deployer
- **Input Validation**: All parameters validated for correctness and safety
- **Reserve Verification**: Prevents over-release beyond accumulated reserves
- **Operation Control**: Participants can suspend their locks independently at any time

## Error Codes

- `u100`: Controller-only function called by unauthorized party
- `u101`: Lock not found for specified participant
- `u102`: Lock already active for participant
- `u103`: Insufficient reserves for release request
- `u104`: Invalid value parameter provided
- `u105`: Lock is currently suspended/inactive
- `u106`: Unauthorized operation attempted

## Deployment

Deploy using Clarinet or directly on Stacks blockchain:

```bash
clarinet deploy --manifest-path ./Clarinet.toml
```

## Testing

Run the comprehensive test suite:

```bash
clarinet test
```

## Use Cases

- **Home Purchase**: Accumulate down payment reserves systematically
- **Emergency Fund**: Build financial safety net with disciplined contributions
- **Education Savings**: Prepare for tuition and educational expenses
- **Retirement Planning**: Structured long-term wealth accumulation
- **Business Capital**: Save for entrepreneurial ventures and investments
- **Major Purchases**: Plan and save for vehicles, equipment, or luxury items
