;; Dextrosinistral - Decentralized Job Board with Verified Credentials
;; A trustless employment marketplace enabling credential verification, 
;; milestone-based escrow payments, and reputation management on Stacks blockchain

;; ============================================================================
;; CONSTANTS & ERROR CODES
;; ============================================================================

;; Contract ownership
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-unauthorized (err u101))
(define-constant err-not-found (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-state (err u104))
(define-constant err-insufficient-funds (err u105))
(define-constant err-invalid-amount (err u106))
(define-constant err-expired (err u107))
(define-constant err-invalid-milestone (err u108))
(define-constant err-dispute-active (err u109))
(define-constant err-invalid-rating (err u110))

;; Platform fee (in basis points: 250 = 2.5%)
(define-constant platform-fee-bps u250)
(define-constant bps-denominator u10000)

;; Job status constants
(define-constant status-open u1)
(define-constant status-in-progress u2)
(define-constant status-completed u3)
(define-constant status-disputed u4)
(define-constant status-cancelled u5)

;; Credential verification levels
(define-constant verification-unverified u0)
(define-constant verification-basic u1)
(define-constant verification-advanced u2)
(define-constant verification-expert u3)

;; Dispute status
(define-constant dispute-none u0)
(define-constant dispute-pending u1)
(define-constant dispute-resolved-employer u2)
(define-constant dispute-resolved-worker u3)

;; ============================================================================
;; DATA VARIABLES
;; ============================================================================

(define-data-var job-nonce uint u0)
(define-data-var credential-nonce uint u0)
(define-data-var application-nonce uint u0)
(define-data-var dispute-nonce uint u0)
(define-data-var platform-treasury principal contract-owner)
(define-data-var verifier-oracle principal contract-owner)

;; ============================================================================
;; DATA MAPS
;; ============================================================================

;; User profiles with reputation scores
(define-map user-profiles
    principal
    {
        reputation-score: uint,
        completed-jobs: uint,
        total-earned: uint,
        total-spent: uint,
        joined-at: uint,
        is-verified: bool
    }
)

;; Verified credentials stored on-chain
(define-map credentials
    uint
    {
        owner: principal,
        credential-type: (string-ascii 50),
        credential-hash: (buff 32),
        issuer: principal,
        verification-level: uint,
        issued-at: uint,
        expires-at: uint,
        is-valid: bool
    }
)

;; Job postings
(define-map jobs
    uint
    {
        employer: principal,
        title: (string-utf8 100),
        description: (string-utf8 500),
        required-credentials: (list 5 uint),
        budget: uint,
        milestones: uint,
        status: uint,
        worker: (optional principal),
        created-at: uint,
        deadline: uint,
        escrow-balance: uint
    }
)

;; Milestone tracking for jobs
(define-map job-milestones
    {job-id: uint, milestone-index: uint}
    {
        description: (string-utf8 200),
        amount: uint,
        completed: bool,
        approved: bool,
        completed-at: uint
    }
)

;; Job applications
(define-map applications
    uint
    {
        job-id: uint,
        applicant: principal,
        cover-letter: (string-utf8 500),
        proposed-timeline: uint,
        credentials-presented: (list 5 uint),
        applied-at: uint,
        status: (string-ascii 20)
    }
)

;; Disputes
(define-map disputes
    uint
    {
        job-id: uint,
        initiator: principal,
        reason: (string-utf8 500),
        evidence-hash: (buff 32),
        status: uint,
        created-at: uint,
        resolved-at: uint,
        resolution: (optional (string-utf8 500))
    }
)

;; Reviews and ratings
(define-map reviews
    {job-id: uint, reviewer: principal}
    {
        rating: uint,
        comment: (string-utf8 300),
        created-at: uint
    }
)

;; Credential to owner mapping
(define-map credential-owners
    uint
    principal
)

;; User's credential list
(define-map user-credentials
    {owner: principal, index: uint}
    uint
)

(define-map user-credential-count
    principal
    uint
)

;; ============================================================================
;; PRIVATE HELPER FUNCTIONS
;; ============================================================================

(define-private (calculate-platform-fee (amount uint))
    (/ (* amount platform-fee-bps) bps-denominator)
)

(define-private (is-job-employer (job-id uint) (user principal))
    (match (map-get? jobs job-id)
        job (is-eq (get employer job) user)
        false
    )
)

(define-private (is-job-worker (job-id uint) (user principal))
    (match (map-get? jobs job-id)
        job (match (get worker job)
            worker-principal (is-eq worker-principal user)
            false
        )
        false
    )
)

(define-private (update-reputation (user principal) (points int))
    (let
        (
            (profile (default-to 
                {
                    reputation-score: u0,
                    completed-jobs: u0,
                    total-earned: u0,
                    total-spent: u0,
                    joined-at: stacks-block-height,
                    is-verified: false
                }
                (map-get? user-profiles user)
            ))
            (current-score (get reputation-score profile))
            (new-score (if (< points 0)
                (if (> current-score (to-uint (- 0 points)))
                    (- current-score (to-uint (- 0 points)))
                    u0
                )
                (+ current-score (to-uint points))
            ))
        )
        (map-set user-profiles user (merge profile {reputation-score: new-score}))
        (ok new-score)
    )
)

;; ============================================================================
;; READ-ONLY FUNCTIONS
;; ============================================================================

(define-read-only (get-job (job-id uint))
    (ok (map-get? jobs job-id))
)

(define-read-only (get-user-profile (user principal))
    (ok (map-get? user-profiles user))
)

(define-read-only (get-credential (credential-id uint))
    (ok (map-get? credentials credential-id))
)

(define-read-only (get-application (app-id uint))
    (ok (map-get? applications app-id))
)

(define-read-only (get-milestone (job-id uint) (milestone-index uint))
    (ok (map-get? job-milestones {job-id: job-id, milestone-index: milestone-index}))
)

(define-read-only (get-dispute (dispute-id uint))
    (ok (map-get? disputes dispute-id))
)

(define-read-only (get-review (job-id uint) (reviewer principal))
    (ok (map-get? reviews {job-id: job-id, reviewer: reviewer}))
)

(define-read-only (get-platform-treasury)
    (ok (var-get platform-treasury))
)

(define-read-only (calculate-fee (amount uint))
    (ok (calculate-platform-fee amount))
)

(define-read-only (verify-credential-ownership (credential-id uint) (claimed-owner principal))
    (match (map-get? credentials credential-id)
        credential (ok (is-eq (get owner credential) claimed-owner))
        (ok false)
    )
)

(define-read-only (is-credential-valid (credential-id uint))
    (match (map-get? credentials credential-id)
        credential (ok (and 
            (get is-valid credential)
            (< stacks-block-height (get expires-at credential))
        ))
        (ok false)
    )
)

;; ============================================================================
;; PUBLIC FUNCTIONS - USER MANAGEMENT
;; ============================================================================

(define-public (create-profile)
    (let
        (
            (existing-profile (map-get? user-profiles tx-sender))
        )
        (asserts! (is-none existing-profile) err-already-exists)
        (ok (map-set user-profiles tx-sender {
            reputation-score: u100,
            completed-jobs: u0,
            total-earned: u0,
            total-spent: u0,
            joined-at: stacks-block-height,
            is-verified: false
        }))
    )
)

(define-public (update-profile-verification (user principal) (verified bool))
    (let
        (
            (profile (unwrap! (map-get? user-profiles user) err-not-found))
        )
        (asserts! (is-eq tx-sender (var-get verifier-oracle)) err-unauthorized)
        (ok (map-set user-profiles user (merge profile {is-verified: verified})))
    )
)

;; ============================================================================
;; PUBLIC FUNCTIONS - CREDENTIAL MANAGEMENT
;; ============================================================================

(define-public (issue-credential 
    (recipient principal)
    (credential-type (string-ascii 50))
    (credential-hash (buff 32))
    (verification-level uint)
    (expires-at uint)
)
    (let
        (
            (credential-id (+ (var-get credential-nonce) u1))
            (user-cred-count (default-to u0 (map-get? user-credential-count recipient)))
        )
        (asserts! (is-eq tx-sender (var-get verifier-oracle)) err-unauthorized)
        (asserts! (<= verification-level verification-expert) err-invalid-state)
        (asserts! (> expires-at stacks-block-height) err-expired)
        
        (map-set credentials credential-id {
            owner: recipient,
            credential-type: credential-type,
            credential-hash: credential-hash,
            issuer: tx-sender,
            verification-level: verification-level,
            issued-at: stacks-block-height,
            expires-at: expires-at,
            is-valid: true
        })
        
        (map-set credential-owners credential-id recipient)
        (map-set user-credentials {owner: recipient, index: user-cred-count} credential-id)
        (map-set user-credential-count recipient (+ user-cred-count u1))
        (var-set credential-nonce credential-id)
        
        (ok credential-id)
    )
)

(define-public (revoke-credential (credential-id uint))
    (let
        (
            (credential (unwrap! (map-get? credentials credential-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get issuer credential)) err-unauthorized)
        (ok (map-set credentials credential-id (merge credential {is-valid: false})))
    )
)

;; ============================================================================
;; PUBLIC FUNCTIONS - JOB MANAGEMENT
;; ============================================================================

(define-public (create-job
    (title (string-utf8 100))
    (description (string-utf8 500))
    (required-credentials (list 5 uint))
    (budget uint)
    (milestones uint)
    (deadline uint)
)
    (let
        (
            (job-id (+ (var-get job-nonce) u1))
            (profile (unwrap! (map-get? user-profiles tx-sender) err-not-found))
        )
        (asserts! (> budget u0) err-invalid-amount)
        (asserts! (> milestones u0) err-invalid-milestone)
        (asserts! (> deadline stacks-block-height) err-expired)
        
        ;; Transfer budget to escrow
        (try! (stx-transfer? budget tx-sender (as-contract tx-sender)))
        
        (map-set jobs job-id {
            employer: tx-sender,
            title: title,
            description: description,
            required-credentials: required-credentials,
            budget: budget,
            milestones: milestones,
            status: status-open,
            worker: none,
            created-at: stacks-block-height,
            deadline: deadline,
            escrow-balance: budget
        })
        
        (var-set job-nonce job-id)
        
        ;; Update employer profile
        (map-set user-profiles tx-sender 
            (merge profile {total-spent: (+ (get total-spent profile) budget)})
        )
        
        (ok job-id)
    )
)

(define-public (create-milestone
    (job-id uint)
    (milestone-index uint)
    (description (string-utf8 200))
    (amount uint)
)
    (let
        (
            (job (unwrap! (map-get? jobs job-id) err-not-found))
        )
        (asserts! (is-job-employer job-id tx-sender) err-unauthorized)
        (asserts! (is-eq (get status job) status-open) err-invalid-state)
        (asserts! (< milestone-index (get milestones job)) err-invalid-milestone)
        
        (ok (map-set job-milestones {job-id: job-id, milestone-index: milestone-index} {
            description: description,
            amount: amount,
            completed: false,
            approved: false,
            completed-at: u0
        }))
    )
)

(define-public (apply-for-job
    (job-id uint)
    (cover-letter (string-utf8 500))
    (proposed-timeline uint)
    (credentials-presented (list 5 uint))
)
    (let
        (
            (job (unwrap! (map-get? jobs job-id) err-not-found))
            (app-id (+ (var-get application-nonce) u1))
        )
        (asserts! (is-eq (get status job) status-open) err-invalid-state)
        (unwrap! (map-get? user-profiles tx-sender) err-not-found)
        
        (map-set applications app-id {
            job-id: job-id,
            applicant: tx-sender,
            cover-letter: cover-letter,
            proposed-timeline: proposed-timeline,
            credentials-presented: credentials-presented,
            applied-at: stacks-block-height,
            status: "pending"
        })
        
        (var-set application-nonce app-id)
        (ok app-id)
    )
)

(define-public (accept-application (job-id uint) (worker principal))
    (let
        (
            (job (unwrap! (map-get? jobs job-id) err-not-found))
        )
        (asserts! (is-job-employer job-id tx-sender) err-unauthorized)
        (asserts! (is-eq (get status job) status-open) err-invalid-state)
        (unwrap! (map-get? user-profiles worker) err-not-found)
        
        (ok (map-set jobs job-id (merge job {
            status: status-in-progress,
            worker: (some worker)
        })))
    )
)

;; ============================================================================
;; PUBLIC FUNCTIONS - MILESTONE & PAYMENT
;; ============================================================================

(define-public (submit-milestone (job-id uint) (milestone-index uint))
    (let
        (
            (job (unwrap! (map-get? jobs job-id) err-not-found))
            (milestone (unwrap! (map-get? job-milestones {job-id: job-id, milestone-index: milestone-index}) err-not-found))
        )
        (asserts! (is-job-worker job-id tx-sender) err-unauthorized)
        (asserts! (is-eq (get status job) status-in-progress) err-invalid-state)
        (asserts! (not (get completed milestone)) err-invalid-state)
        
        (ok (map-set job-milestones {job-id: job-id, milestone-index: milestone-index}
            (merge milestone {
                completed: true,
                completed-at: stacks-block-height
            })
        ))
    )
)

(define-public (approve-milestone (job-id uint) (milestone-index uint))
    (let
        (
            (job (unwrap! (map-get? jobs job-id) err-not-found))
            (milestone (unwrap! (map-get? job-milestones {job-id: job-id, milestone-index: milestone-index}) err-not-found))
            (worker (unwrap! (get worker job) err-not-found))
            (worker-profile (unwrap! (map-get? user-profiles worker) err-not-found))
            (platform-fee (calculate-platform-fee (get amount milestone)))
            (worker-payment (- (get amount milestone) platform-fee))
        )
        (asserts! (is-job-employer job-id tx-sender) err-unauthorized)
        (asserts! (is-eq (get status job) status-in-progress) err-invalid-state)
        (asserts! (get completed milestone) err-invalid-state)
        (asserts! (not (get approved milestone)) err-invalid-state)
        (asserts! (>= (get escrow-balance job) (get amount milestone)) err-insufficient-funds)
        
        ;; Release payment to worker
        (try! (as-contract (stx-transfer? worker-payment tx-sender worker)))
        
        ;; Transfer platform fee
        (try! (as-contract (stx-transfer? platform-fee tx-sender (var-get platform-treasury))))
        
        ;; Update milestone
        (map-set job-milestones {job-id: job-id, milestone-index: milestone-index}
            (merge milestone {approved: true})
        )
        
        ;; Update job escrow balance
        (map-set jobs job-id (merge job {
            escrow-balance: (- (get escrow-balance job) (get amount milestone))
        }))
        
        ;; Update worker profile
        (map-set user-profiles worker
            (merge worker-profile {
                total-earned: (+ (get total-earned worker-profile) worker-payment)
            })
        )
        
        (ok true)
    )
)

(define-public (complete-job (job-id uint))
    (let
        (
            (job (unwrap! (map-get? jobs job-id) err-not-found))
            (worker (unwrap! (get worker job) err-not-found))
            (employer-profile (unwrap! (map-get? user-profiles tx-sender) err-not-found))
            (worker-profile (unwrap! (map-get? user-profiles worker) err-not-found))
        )
        (asserts! (is-job-employer job-id tx-sender) err-unauthorized)
        (asserts! (is-eq (get status job) status-in-progress) err-invalid-state)
        
        ;; Return any remaining escrow to employer
        (if (> (get escrow-balance job) u0)
            (try! (as-contract (stx-transfer? (get escrow-balance job) tx-sender (get employer job))))
            true
        )
        
        ;; Update job status
        (map-set jobs job-id (merge job {
            status: status-completed,
            escrow-balance: u0
        }))
        
        ;; Update profiles
        (map-set user-profiles worker
            (merge worker-profile {completed-jobs: (+ (get completed-jobs worker-profile) u1)})
        )
        
        ;; Increase reputation
        (unwrap-panic (update-reputation worker 10))
        (unwrap-panic (update-reputation tx-sender 5))
        
        (ok true)
    )
)

;; ============================================================================
;; PUBLIC FUNCTIONS - DISPUTE RESOLUTION
;; ============================================================================

(define-public (create-dispute
    (job-id uint)
    (reason (string-utf8 500))
    (evidence-hash (buff 32))
)
    (let
        (
            (job (unwrap! (map-get? jobs job-id) err-not-found))
            (dispute-id (+ (var-get dispute-nonce) u1))
            (is-participant (or 
                (is-job-employer job-id tx-sender)
                (is-job-worker job-id tx-sender)
            ))
        )
        (asserts! is-participant err-unauthorized)
        (asserts! (is-eq (get status job) status-in-progress) err-invalid-state)
        
        (map-set disputes dispute-id {
            job-id: job-id,
            initiator: tx-sender,
            reason: reason,
            evidence-hash: evidence-hash,
            status: dispute-pending,
            created-at: stacks-block-height,
            resolved-at: u0,
            resolution: none
        })
        
        (map-set jobs job-id (merge job {status: status-disputed}))
        (var-set dispute-nonce dispute-id)
        
        (ok dispute-id)
    )
)

(define-public (resolve-dispute
    (dispute-id uint)
    (winner-is-employer bool)
    (resolution (string-utf8 500))
)
    (let
        (
            (dispute (unwrap! (map-get? disputes dispute-id) err-not-found))
            (job (unwrap! (map-get? jobs (get job-id dispute)) err-not-found))
            (worker (unwrap! (get worker job) err-not-found))
        )
        (asserts! (is-eq tx-sender (var-get verifier-oracle)) err-unauthorized)
        (asserts! (is-eq (get status dispute) dispute-pending) err-invalid-state)
        
        ;; Resolve escrow based on decision
        (if winner-is-employer
            (begin
                ;; Return escrow to employer
                (try! (as-contract (stx-transfer? (get escrow-balance job) tx-sender (get employer job))))
                (unwrap-panic (update-reputation worker -20))
            )
            (begin
                ;; Pay worker
                (let
                    (
                        (platform-fee (calculate-platform-fee (get escrow-balance job)))
                        (worker-payment (- (get escrow-balance job) platform-fee))
                    )
                    (try! (as-contract (stx-transfer? worker-payment tx-sender worker)))
                    (try! (as-contract (stx-transfer? platform-fee tx-sender (var-get platform-treasury))))
                )
                (unwrap-panic (update-reputation worker 15))
            )
        )
        
        ;; Update dispute
        (map-set disputes dispute-id (merge dispute {
            status: (if winner-is-employer dispute-resolved-employer dispute-resolved-worker),
            resolved-at: stacks-block-height,
            resolution: (some resolution)
        }))
        
        ;; Update job
        (map-set jobs (get job-id dispute) (merge job {
            status: status-completed,
            escrow-balance: u0
        }))
        
        (ok true)
    )
)

;; ============================================================================
;; PUBLIC FUNCTIONS - REVIEWS & REPUTATION
;; ============================================================================

(define-public (submit-review
    (job-id uint)
    (rating uint)
    (comment (string-utf8 300))
)
    (let
        (
            (job (unwrap! (map-get? jobs job-id) err-not-found))
            (is-participant (or 
                (is-job-employer job-id tx-sender)
                (is-job-worker job-id tx-sender)
            ))
        )
        (asserts! is-participant err-unauthorized)
        (asserts! (is-eq (get status job) status-completed) err-invalid-state)
        (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-rating)
        
        (map-set reviews {job-id: job-id, reviewer: tx-sender} {
            rating: rating,
            comment: comment,
            created-at: stacks-block-height
        })
        
        ;; Update reputation based on rating
        (let
            (
                (reviewee (if (is-job-employer job-id tx-sender)
                    (unwrap! (get worker job) err-not-found)
                    (get employer job)
                ))
                (reputation-change (if (>= rating u4) 5 (if (>= rating u3) 0 -5)))
            )
            (unwrap-panic (update-reputation reviewee reputation-change))
        )
        
        (ok true)
    )
)

;; ============================================================================
;; ADMIN FUNCTIONS
;; ============================================================================

(define-public (set-platform-treasury (new-treasury principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (var-set platform-treasury new-treasury))
    )
)

(define-public (set-verifier-oracle (new-oracle principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (var-set verifier-oracle new-oracle))
    )
)

(define-public (cancel-job (job-id uint))
    (let
        (
            (job (unwrap! (map-get? jobs job-id) err-not-found))
        )
        (asserts! (is-job-employer job-id tx-sender) err-unauthorized)
        (asserts! (is-eq (get status job) status-open) err-invalid-state)
        
        ;; Refund escrow to employer
        (try! (as-contract (stx-transfer? (get escrow-balance job) tx-sender (get employer job))))
        
        (ok (map-set jobs job-id (merge job {
            status: status-cancelled,
            escrow-balance: u0
        })))
    )
)

;; ============================================================================
;; INITIALIZATION
;; ============================================================================

;; Initialize contract owner profile
(map-set user-profiles contract-owner {
    reputation-score: u1000,
    completed-jobs: u0,
    total-earned: u0,
    total-spent: u0,
    joined-at: stacks-block-height,
    is-verified: true
})