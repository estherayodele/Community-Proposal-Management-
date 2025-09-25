# Community Proposal Management Smart Contract

A Clarity smart contract for creating and managing community-driven proposals with democratic voting functionality on the Stacks blockchain.

## Overview

This smart contract enables decentralized governance by allowing community members to:
- Create proposals with titles, descriptions, and voting periods
- Cast votes on active proposals
- Automatically finalize proposals when voting ends
- View proposal details and voting results

## Features

- **Democratic Voting**: Simple yes/no voting system
- **Time-based Voting**: Configurable voting periods using block heights
- **Duplicate Vote Prevention**: Each address can only vote once per proposal
- **Automatic Status Management**: Proposals transition through PENDING → APPROVED/REJECTED states
- **Admin Controls**: Contract owner can cancel proposals if needed

## Data Structures

### Proposals
Each proposal contains:
- `title`: Brief proposal name (max 100 characters)
- `description`: Detailed explanation (max 500 characters)
- `creator`: Address of proposal creator
- `voting-start-block` & `voting-end-block`: Voting period boundaries
- `yes-votes` & `no-votes`: Vote tallies
- `status`: Current state (PENDING/APPROVED/REJECTED/CANCELLED)
- `is-finalized`: Whether voting has concluded

## Public Functions

### `create-community-proposal`
```clarity
(create-community-proposal title description voting-start-block voting-end-block)
```
Creates a new proposal with specified parameters. Returns the assigned proposal ID.

**Parameters:**
- `title`: Proposal title (string, max 100 chars)
- `description`: Proposal description (string, max 500 chars)
- `voting-start-block`: Block height when voting begins
- `voting-end-block`: Block height when voting ends

### `submit-vote`
```clarity
(submit-vote proposal-id vote-yes)
```
Casts a vote on an active proposal.

**Parameters:**
- `proposal-id`: ID of the proposal to vote on
- `vote-yes`: Boolean (true for yes, false for no)

### `close-proposal`
```clarity
(close-proposal proposal-id)
```
Finalizes a proposal after voting ends. Automatically determines approval based on vote counts (more yes than no votes = approved).

### `cancel-proposal`
```clarity
(cancel-proposal proposal-id)
```
**Admin only**: Cancels a proposal. Only the contract owner can execute this function.

## Read-Only Functions

### `get-proposal-info`
```clarity
(get-proposal-info proposal-id)
```
Returns all details for a specific proposal.

### `get-total-proposals`
```clarity
(get-total-proposals)
```
Returns the total number of proposals created.

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u1 | ERR-ACCESS-DENIED | Unauthorized action |
| u2 | ERR-PROPOSAL-NOT-FOUND | Invalid proposal ID |
| u3 | ERR-VOTING-NOT-OPEN | Voting period inactive |
| u4 | ERR-VOTE-ALREADY-CAST | User already voted |
| u5 | ERR-VOTING-PERIOD-CLOSED | Voting has ended |
| u6 | ERR-PROPOSAL-ALREADY-CLOSED | Proposal finalized |
| u7 | ERR-INVALID-VOTING-TIMEFRAME | Invalid voting period |
| u8 | ERR-INVALID-TITLE | Title validation failed |
| u9 | ERR-INVALID-DESCRIPTION | Description validation failed |
| u10 | ERR-INVALID-PROPOSAL-ID | Proposal ID out of range |

## Usage Example

```clarity
;; Create a proposal (voting from block 1000 to 2000)
(create-community-proposal 
    u"Upgrade Protocol" 
    u"Proposal to upgrade the community protocol to version 2.0" 
    u1000 
    u2000
)

;; Vote yes on proposal ID 0
(submit-vote u0 true)

;; Finalize proposal after voting ends
(close-proposal u0)

;; Check proposal status
(get-proposal-info u0)
```

## Governance Model

- **Simple Majority**: Proposals pass when yes votes exceed no votes
- **Open Participation**: Any address can create proposals and vote
- **Transparent Process**: All voting data is publicly accessible on-chain
- **Time-bound Voting**: Clear start and end periods prevent indefinite voting

## Security Features

- Input validation for all parameters
- Duplicate vote prevention
- Time-based access controls
- Admin-only emergency functions
- Immutable vote records

## Deployment Notes

- The contract owner is set to the deploying address (`tx-sender`)
- Proposal IDs start from 0 and increment sequentially
- All data is stored on-chain for full transparency
- No token requirements - voting is open to all addresses

