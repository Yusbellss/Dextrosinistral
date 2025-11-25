# Dextrosinistral

> A trustless decentralized job board on the Stacks blockchain enabling verified credential-based employment matching, milestone-based escrow payments, and reputation management.

## Overview

Dextrosinistral revolutionizes the employment marketplace by combining blockchain transparency with verifiable credentials. It eliminates traditional intermediaries while providing strong guarantees for both employers and workers through smart contract automation.

### Key Features

- **Verified Credentials System**: On-chain credential issuance with multiple verification levels (Basic, Advanced, Expert)
- **Milestone-Based Escrow**: Secure payment release tied to project milestones with automatic platform fee calculation
- **Reputation Scoring**: Dynamic reputation system that rewards good actors and penalizes misconduct
- **Dispute Resolution**: Oracle-based arbitration with evidence submission and fair fund distribution
- **Review System**: 5-star rating system for completed jobs to build trust in the ecosystem
- **Profile Management**: Comprehensive user profiles tracking earnings, spending, and job history

## Architecture

### Smart Contract Components

#### Core Data Structures

- **User Profiles**: Reputation scores, completed jobs, earnings/spending totals, verification status
- **Credentials**: Verifiable qualifications with expiration dates and verification levels
- **Jobs**: Full job lifecycle management from posting to completion
- **Milestones**: Granular project tracking with individual payment releases
- **Applications**: Job application tracking with credential presentation
- **Disputes**: Structured dispute resolution with evidence handling
- **Reviews**: Post-job rating and feedback system

#### Security Features

- Role-based access control for all operations
- State machine validation for job lifecycle transitions
- Escrow funds locked in smart contract until milestone approval
- Multiple authorization checks preventing unauthorized actions
- Credential validity and expiration checking

## Use Cases

### 1. Freelance Marketplace
Connect skilled professionals with project-based work, backed by verifiable credentials and secure escrow payments.

### 2. Remote Job Matching
Enable global employment opportunities with blockchain-based trust and transparent payment terms.

### 3. Gig Economy Platform
Support short-term work arrangements with instant verification and fast payment settlements.

### 4. Professional Services
Facilitate high-value contracts with milestone-based delivery and reputation-backed quality assurance.

### 5. Cross-Border Employment
Remove geographic barriers with cryptocurrency payments and universal credential verification.

## Contract Functions

### User Management

#### `create-profile()`
Initialize a new user profile with starting reputation score.

#### `update-profile-verification(user, verified)`
Oracle-controlled function to verify user identities (admin only).

### Credential Management

#### `issue-credential(recipient, credential-type, credential-hash, verification-level, expires-at)`
Issue a verifiable credential to a user. Only callable by the verifier oracle.

**Parameters:**
- `recipient`: Principal receiving the credential
- `credential-type`: ASCII string describing the credential (max 50 chars)
- `credential-hash`: 32-byte hash of credential details for verification
- `verification-level`: 0-3 (Unverified, Basic, Advanced, Expert)
- `expires-at`: Block height when credential expires

#### `revoke-credential(credential-id)`
Revoke a previously issued credential. Only credential issuer can revoke.

### Job Lifecycle

#### `create-job(title, description, required-credentials, budget, milestones, deadline)`
Post a new job opening with budget locked in escrow.

**Parameters:**
- `title`: Job title (max 100 UTF-8 chars)
- `description`: Detailed job description (max 500 UTF-8 chars)
- `required-credentials`: List of up to 5 credential IDs required for applicants
- `budget`: Total job budget in microSTX
- `milestones`: Number of milestones for the project
- `deadline`: Block height deadline for completion

#### `create-milestone(job-id, milestone-index, description, amount)`
Define a milestone for a job. Must be called before accepting applications.

#### `apply-for-job(job-id, cover-letter, proposed-timeline, credentials-presented)`
Submit an application for an open job position.

#### `accept-application(job-id, worker)`
Accept a worker's application and transition job to "in progress" status.

### Milestone & Payment

#### `submit-milestone(job-id, milestone-index)`
Worker marks a milestone as completed, awaiting employer approval.

#### `approve-milestone(job-id, milestone-index)`
Employer approves completed milestone, releasing payment to worker minus platform fee (2.5%).

#### `complete-job(job-id)`
Finalize job completion, return any remaining escrow to employer, and update reputation scores.

### Dispute Resolution

#### `create-dispute(job-id, reason, evidence-hash)`
Initiate a dispute for an in-progress job. Either party can create a dispute.

**Parameters:**
- `job-id`: Job under dispute
- `reason`: Explanation of the dispute (max 500 UTF-8 chars)
- `evidence-hash`: 32-byte hash of supporting evidence

#### `resolve-dispute(dispute-id, winner-is-employer, resolution)`
Oracle resolves dispute and distributes escrow funds accordingly (admin only).

### Reviews & Reputation

#### `submit-review(job-id, rating, comment)`
Leave a review for completed job. Available to both employer and worker.

**Parameters:**
- `rating`: 1-5 stars
- `comment`: Review text (max 300 UTF-8 chars)

Rating impacts on reputation:
- 4-5 stars: +5 reputation
- 3 stars: No change
- 1-2 stars: -5 reputation

### Admin Functions

#### `set-platform-treasury(new-treasury)`
Update the platform treasury address for fee collection (owner only).

#### `set-verifier-oracle(new-oracle)`
Update the oracle address for credential issuance and dispute resolution (owner only).

#### `cancel-job(job-id)`
Cancel an open job and refund escrow to employer.

## Read-Only Functions

### Query Functions

- `get-job(job-id)` - Retrieve job details
- `get-user-profile(user)` - Get user profile information
- `get-credential(credential-id)` - View credential details
- `get-application(app-id)` - Check application status
- `get-milestone(job-id, milestone-index)` - View milestone information
- `get-dispute(dispute-id)` - Get dispute details
- `get-review(job-id, reviewer)` - Read review data
- `get-platform-treasury()` - Current treasury address
- `calculate-fee(amount)` - Calculate platform fee for an amount
- `verify-credential-ownership(credential-id, claimed-owner)` - Verify credential ownership
- `is-credential-valid(credential-id)` - Check if credential is valid and not expired

## Economic Model

### Platform Fee
- **Fee Rate**: 2.5% (250 basis points)
- **Applied To**: Each milestone payment upon approval
- **Collection**: Automatic transfer to platform treasury
- **Transparency**: Fee calculation available via read-only function

### Reputation Economics
- Starting reputation: 100 points
- Job completion bonus: +10 points (worker), +5 points (employer)
- Positive review (4-5 stars): +5 points
- Neutral review (3 stars): 0 points
- Negative review (1-2 stars): -5 points
- Dispute loss: -20 points
- Dispute win: +15 points

### Escrow Security
All job budgets are locked in the smart contract upon job creation. Funds can only be released through:
1. Milestone approval (to worker)
2. Dispute resolution (to winner)
3. Job completion (remaining funds to employer)
4. Job cancellation while still open (full refund to employer)

## Job Status States

1. **Open** (status: 1) - Accepting applications
2. **In Progress** (status: 2) - Worker assigned, work ongoing
3. **Completed** (status: 3) - All milestones approved and finalized
4. **Disputed** (status: 4) - Under dispute resolution
5. **Cancelled** (status: 5) - Cancelled by employer before work began

## Workflow Examples

### Typical Job Flow

1. **Employer creates job** → Budget locked in escrow → Job status: Open
2. **Employer defines milestones** → Breakdown of deliverables and payments
3. **Workers apply** → Submit credentials and cover letters
4. **Employer accepts application** → Job status: In Progress
5. **Worker completes milestone** → Marks milestone as complete
6. **Employer approves milestone** → Payment released (amount - 2.5% fee)
7. **Repeat steps 5-6** for remaining milestones
8. **Employer completes job** → Remaining escrow returned, reputations updated
9. **Both parties review** → Reputation adjustments based on ratings

### Dispute Flow

1. **Party initiates dispute** → Job status: Disputed, work paused
2. **Evidence submitted** → Via evidence hash parameter
3. **Oracle reviews case** → External arbitration process
4. **Oracle resolves dispute** → Funds distributed to winner, reputation adjusted
5. **Job marked complete** → Final state recorded on-chain

## Integration Guide

### Deploying the Contract

```clarity
;; Deploy Dextrosinistral.clar to Stacks blockchain
;; Contract owner will be the deploying principal
;; Owner profile automatically initialized with 1000 reputation
```

### Setting Up Platform

```clarity
;; Configure platform treasury (if different from deployer)
(contract-call? .dextrosinistral set-platform-treasury 'SP1234...)

;; Configure verifier oracle for credentials and disputes
(contract-call? .dextrosinistral set-verifier-oracle 'SP5678...)
```

### Creating a User Profile

```clarity
;; Users must create profile before interacting
(contract-call? .dextrosinistral create-profile)
```

### Posting a Job

```clarity
;; Create job with 1000 STX budget
(contract-call? .dextrosinistral create-job
    u"Senior Smart Contract Developer"
    u"Looking for experienced Clarity developer for DeFi project..."
    (list u1 u5 u12)  ;; Required credential IDs
    u1000000000       ;; 1000 STX in microSTX
    u3                ;; 3 milestones
    u52560)           ;; ~1 year deadline (blocks)

;; Define milestones
(contract-call? .dextrosinistral create-milestone
    u1                ;; job-id
    u0                ;; first milestone
    u"Architecture design and smart contract skeleton"
    u300000000)       ;; 300 STX
```

### Applying for a Job

```clarity
;; Submit application
(contract-call? .dextrosinistral apply-for-job
    u1                ;; job-id
    u"I have 5 years experience with Clarity..."
    u10080            ;; ~2 months timeline (blocks)
    (list u1 u5))     ;; Presenting credentials
```

### Managing Work

```clarity
;; Worker submits completed milestone
(contract-call? .dextrosinistral submit-milestone u1 u0)

;; Employer approves and releases payment
(contract-call? .dextrosinistral approve-milestone u1 u0)

;; Complete job when all milestones done
(contract-call? .dextrosinistral complete-job u1)
```

### Handling Disputes

```clarity
;; Initiate dispute
(contract-call? .dextrosinistral create-dispute
    u1                ;; job-id
    u"Work quality below requirements..."
    0x1234...)        ;; Evidence hash

;; Oracle resolves (admin only)
(contract-call? .dextrosinistral resolve-dispute
    u1                ;; dispute-id
    true              ;; Winner is employer
    u"After review, employer's concerns were valid...")
```

## Technical Specifications

### Data Limits

- Job title: 100 UTF-8 characters
- Job description: 500 UTF-8 characters
- Milestone description: 200 UTF-8 characters
- Review comment: 300 UTF-8 characters
- Cover letter: 500 UTF-8 characters
- Dispute reason: 500 UTF-8 characters
- Credential type: 50 ASCII characters
- Required credentials per job: Maximum 5
- Credentials presented per application: Maximum 5

### Constants

- Platform fee: 250 basis points (2.5%)
- Contract owner: Deploying principal
- Initial reputation: 100 points
- Owner initial reputation: 1000 points

## Security Considerations

### Access Control
- Employers can only modify their own jobs
- Workers can only submit milestones for assigned jobs
- Only credential issuers can revoke their credentials
- Only verifier oracle can issue credentials and resolve disputes
- Only contract owner can update treasury and oracle addresses

### Reentrancy Protection
Clarity's design prevents reentrancy attacks through its execution model. All external calls complete before state changes finalize.

### Integer Overflow Protection
Clarity's type system prevents integer overflows. All arithmetic operations are checked.

### State Validation
Every function includes comprehensive state validation to ensure operations occur only in appropriate contexts.

## Testing Strategy

### Unit Tests
- Credential issuance and revocation
- Job creation and state transitions
- Milestone submission and approval
- Payment calculations and distributions
- Reputation score updates
- Dispute creation and resolution
- Review submission and impacts

### Integration Tests
- Complete job flows from creation to completion
- Dispute resolution workflows
- Multi-party interactions (employer, worker, oracle)
- Edge cases (cancellations, refunds, expired credentials)

### Security Tests
- Unauthorized access attempts
- Invalid state transitions
- Arithmetic boundary conditions
- Escrow manipulation attempts

## Future Enhancements

### Potential Features
- Multi-signature approvals for high-value contracts
- Staking requirements for job applications
- NFT-based credentials for unique qualifications
- DAO governance for platform parameters
- Automated credential verification via oracles
- Skill-based job matching algorithms
- Recurring job contracts
- Worker collectives and agency support
- Insurance pools for dispute protection
- Time-locked payments for long-term contracts
