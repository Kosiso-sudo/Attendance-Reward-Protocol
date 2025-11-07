# Decentralized Event Attendance Verification and Reward Distribution System

## Overview

This smart contract implements a blockchain-based protocol for transparent event attendance tracking with automated cryptocurrency reward distribution. The system enables event organizers to create time-bound events with configurable reward structures, allows participants to check in and out to record attendance, and facilitates authorized verification of legitimate participation with automatic tiered reward distribution.

## Core Features

### Event Management
- Create events with customizable parameters including duration, rewards, and participation requirements
- Set time-bound event windows with blockchain-enforced start and end times
- Deactivate events to prevent further participation when needed
- Configure minimum attendance thresholds for bonus rewards

### Attendance Tracking
- Participant check-in and check-out system
- Automatic calculation of attendance duration in blockchain blocks
- Prevention of duplicate registrations
- Immutable attendance records stored on-chain

### Verification System
- Authorized verifier role for validating legitimate attendance
- Prevention of self-verification to ensure integrity
- Complete audit trail of verification actions
- Verification required before reward distribution

### Reward Distribution
- Two-tier reward system: base reward plus optional bonus
- Automatic calculation based on attendance duration
- Single claim per participant per event
- Treasury management for funding rewards

## Contract Constants

### Error Codes

#### Access Control
- `ERR-UNAUTHORIZED-ACCESS (u100)`: Caller lacks required permissions
- `ERR-INVALID-PRINCIPAL-ADDRESS (u1002)`: Invalid wallet address provided
- `ERR-VERIFIER-ALREADY-AUTHORIZED (u1003)`: Verifier already has authorization
- `ERR-VERIFIER-NOT-AUTHORIZED (u1004)`: Verifier lacks authorization

#### Reward Management
- `ERR-REWARD-ALREADY-CLAIMED (u101)`: Participant already claimed reward
- `ERR-NO-REWARD-AVAILABLE (u104)`: No reward exists for claim
- `ERR-INSUFFICIENT-TREASURY-BALANCE (u106)`: Treasury lacks sufficient funds

#### Event Lifecycle
- `ERR-EVENT-NOT-FINISHED (u102)`: Event has not concluded yet
- `ERR-EVENT-EXPIRED (u103)`: Event has already ended
- `ERR-EVENT-NOT-FOUND (u105)`: Event identifier does not exist
- `ERR-DUPLICATE-EVENT-REGISTRATION (u108)`: Participant already checked in
- `ERR-EVENT-CURRENTLY-INACTIVE (u120)`: Event is not active
- `ERR-EVENT-ALREADY-DEACTIVATED (u1006)`: Event already deactivated

#### Configuration Validation
- `ERR-INVALID-DURATION-RANGE (u107)`: Duration outside acceptable range
- `ERR-INVALID-START-TIME (u110)`: Start time must be in the future
- `ERR-INVALID-REWARD-CONFIGURATION (u111)`: Reward amounts invalid
- `ERR-INVALID-MINIMUM-PARTICIPATION (u112)`: Minimum participation invalid
- `ERR-INVALID-EVENT-TITLE (u2000)`: Event title format invalid
- `ERR-INVALID-EVENT-DESCRIPTION (u2001)`: Event description format invalid
- `ERR-INVALID-TEXT-FORMAT (u2002)`: Text contains invalid formatting

#### Attendance Verification
- `ERR-MISSING-CHECK-IN-RECORD (u121)`: No check-in record found
- `ERR-ATTENDANCE-ALREADY-VERIFIED (u122)`: Attendance already verified
- `ERR-INVALID-PARTICIPANT-ADDRESS (u123)`: Invalid participant address

#### Treasury Operations
- `ERR-INVALID-DEPOSIT-AMOUNT (u1005)`: Invalid deposit amount
- `ERR-TRANSFER-OPERATION-FAILED (u1007)`: Token transfer failed

### Configuration Limits

#### Event Duration
- Minimum duration: 144 blocks (approximately 1 day)
- Maximum duration: 52,560 blocks (approximately 365 days)
- Note: Each block represents approximately 10 minutes

#### Rewards
- Maximum reward per participant: 1,000,000,000,000 microSTX

#### Text Validation
- Event title: 3-50 characters
- Event description: 10-200 characters
- No leading or trailing whitespace allowed

## Public Functions

### Administrative Functions

#### `create-new-event`
Creates a new event with comprehensive configuration.

**Parameters:**
- `event-title` (string-ascii 50): Event name
- `event-description` (string-ascii 200): Event description
- `scheduled-start-block` (uint): Block height when event begins
- `event-duration-in-blocks` (uint): Event duration in blocks
- `base-reward-amount` (uint): Base reward in microSTX
- `bonus-reward-amount` (uint): Additional bonus reward in microSTX
- `minimum-participation-duration` (uint): Minimum blocks for bonus eligibility

**Returns:** Event identifier (uint)

**Access:** Contract administrator only

**Validations:**
- Title and description must meet length and format requirements
- Start block must be in the future
- Duration must be within acceptable range
- Rewards must not exceed maximum limits
- Minimum participation must be logical

#### `deactivate-existing-event`
Deactivates an event to prevent further interactions.

**Parameters:**
- `event-identifier` (uint): Event to deactivate

**Returns:** Success boolean

**Access:** Contract administrator only

#### `authorize-attendance-verifier`
Grants verification privileges to a principal.

**Parameters:**
- `verifier-principal` (principal): Address to authorize

**Returns:** Success boolean

**Access:** Contract administrator only

#### `revoke-verifier-authorization`
Removes verification privileges from a principal.

**Parameters:**
- `verifier-principal` (principal): Address to revoke

**Returns:** Success boolean

**Access:** Contract administrator only

#### `extract-treasury-funds`
Withdraws STX from the reward treasury.

**Parameters:**
- `withdrawal-amount` (uint): Amount in microSTX to withdraw

**Returns:** Success boolean

**Access:** Contract administrator only

### Participant Functions

#### `record-participant-check-in`
Records participant arrival at an event.

**Parameters:**
- `event-identifier` (uint): Event to check in to

**Returns:** Success boolean

**Access:** Any participant

**Requirements:**
- Event must be active
- Current block must be within event window
- Participant must not have already checked in

#### `record-participant-check-out`
Records participant departure from an event.

**Parameters:**
- `event-identifier` (uint): Event to check out from

**Returns:** Total attendance duration in blocks

**Access:** Any participant who has checked in

**Requirements:**
- Event must be active
- Participant must have checked in previously
- Check-out must occur after check-in

#### `distribute-attendance-reward`
Claims reward for verified attendance.

**Parameters:**
- `event-identifier` (uint): Event to claim reward from

**Returns:** Total reward amount distributed

**Access:** Verified participants only

**Requirements:**
- Event must have concluded
- Attendance must be verified
- Reward must not have been previously claimed
- Treasury must have sufficient balance

**Reward Calculation:**
- Base reward: Always granted to verified attendees
- Bonus reward: Granted if attendance duration meets minimum threshold
- Total reward = Base + Bonus (if eligible)

### Verifier Functions

#### `validate-participant-attendance`
Validates and confirms participant attendance authenticity.

**Parameters:**
- `event-identifier` (uint): Event identifier
- `participant-principal` (principal): Participant to verify

**Returns:** Success boolean

**Access:** Authorized verifiers only

**Requirements:**
- Verifier must be authorized
- Event must be active
- Participant must have checked in
- Attendance must not be already verified
- Verifier cannot verify their own attendance

### Treasury Functions

#### `contribute-to-reward-treasury`
Deposits STX into the reward treasury.

**Parameters:**
- `contribution-amount` (uint): Amount in microSTX to deposit

**Returns:** Success boolean

**Access:** Any principal

**Requirements:**
- Contribution amount must be positive
- Sender must have sufficient balance

## Read-Only Functions

### `get-contract-administrator`
Returns the current administrator principal.

### `get-event-configuration`
Retrieves complete event configuration by identifier.

**Parameters:**
- `event-identifier` (uint)

**Returns:** Event configuration object or none

### `get-participant-attendance-information`
Fetches attendance record for a specific participant.

**Parameters:**
- `event-identifier` (uint)
- `participant-principal` (principal)

**Returns:** Attendance record object or none

### `get-participant-reward-claim-record`
Retrieves reward claim history for a participant.

**Parameters:**
- `event-identifier` (uint)
- `participant-principal` (principal)

**Returns:** Claim record object or none

### `check-verifier-authorization-status`
Checks if a principal has verification privileges.

**Parameters:**
- `verifier-principal` (principal)

**Returns:** Boolean authorization status

### `validate-event-existence`
Confirms whether an event identifier exists.

**Parameters:**
- `event-identifier` (uint)

**Returns:** Boolean existence status

### `check-attendance-verification-eligibility`
Determines if attendance is eligible for verification.

**Parameters:**
- `event-identifier` (uint)
- `participant-principal` (principal)

**Returns:** Boolean eligibility status

### `get-attendance-verification-audit-details`
Retrieves verification audit trail information.

**Parameters:**
- `event-identifier` (uint)
- `participant-principal` (principal)

**Returns:** Audit record object or none

### `get-comprehensive-verification-status`
Returns complete verification status with audit metadata.

**Parameters:**
- `event-identifier` (uint)
- `participant-principal` (principal)

**Returns:** Verification status object with audit details

## Data Structures

### Event Registry
Stores comprehensive event configuration:
- Event title and description
- Start and end block heights
- Base and bonus reward amounts
- Minimum required attendance duration
- Event organizer principal
- Active status flag

### Attendance Log
Tracks individual participant attendance:
- Initial check-in block height
- Final check-out block height
- Total attendance duration in blocks
- Verification status

### Verification Audit Log
Records verification actions:
- Verifying principal address
- Verification block height

### Reward Claim History
Maintains claim records:
- Total amount distributed
- Distribution block height
- Applied reward tier (1 = base only, 2 = base + bonus)

## Usage Workflow

### For Event Organizers

1. Fund the treasury using `contribute-to-reward-treasury`
2. Create an event using `create-new-event` with desired parameters
3. Authorize verifiers using `authorize-attendance-verifier`
4. Monitor event progress through read-only functions
5. Optionally deactivate event early with `deactivate-existing-event`

### For Participants

1. Check in to an active event using `record-participant-check-in`
2. Attend the event
3. Check out using `record-participant-check-out` to finalize attendance
4. Wait for verifier to validate attendance
5. After event concludes, claim reward using `distribute-attendance-reward`

### For Verifiers

1. Receive authorization from contract administrator
2. Monitor attendance records using read-only functions
3. Validate legitimate attendance using `validate-participant-attendance`
4. Cannot verify own attendance (integrity check)

## Security Considerations

### Access Control
- Administrative functions restricted to contract administrator
- Verification functions restricted to authorized verifiers
- Participants can only interact with their own attendance records

### Integrity Measures
- Verifiers cannot validate their own attendance
- Single check-in per participant per event
- Single reward claim per participant per event
- Verification required before reward distribution

### Validation Checks
- All text inputs validated for format and length
- Event timing validated against blockchain height
- Reward amounts capped at maximum limits
- Treasury balance verified before distributions

### Audit Trail
- Complete verification history maintained
- Reward claim records preserved
- Attendance duration immutably recorded

## Technical Notes

### Block Time Assumptions
The contract assumes approximately 10 minutes per block for duration calculations. Actual block times may vary.

### Reward Tiers
- Tier 1: Base reward only (for verified attendance below minimum threshold)
- Tier 2: Base + bonus reward (for verified attendance meeting or exceeding minimum threshold)

### Treasury Management
The contract maintains an internal treasury balance separate from the contract's actual STX holdings. Ensure sufficient funding before reward distribution periods.