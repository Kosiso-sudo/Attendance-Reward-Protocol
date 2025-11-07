;; Decentralized Event Attendance Verification and Reward Distribution System Contract
;;
;; A blockchain-based protocol enabling transparent event attendance tracking with
;; automated cryptocurrency reward distribution. Event organizers create time-bound
;; events with configurable reward structures. Participants check in and out to record
;; their attendance duration. Authorized verifiers validate legitimate participation.
;; Smart contract logic automatically distributes tiered rewards (base + optional bonus)
;; to verified attendees who meet minimum engagement thresholds.

;; Error constants for access control and authorization
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-INVALID-PRINCIPAL-ADDRESS (err u1002))
(define-constant ERR-VERIFIER-ALREADY-AUTHORIZED (err u1003))
(define-constant ERR-VERIFIER-NOT-AUTHORIZED (err u1004))

;; Error constants for reward distribution and claims
(define-constant ERR-REWARD-ALREADY-CLAIMED (err u101))
(define-constant ERR-NO-REWARD-AVAILABLE (err u104))
(define-constant ERR-INSUFFICIENT-TREASURY-BALANCE (err u106))

;; Error constants for event lifecycle management
(define-constant ERR-EVENT-NOT-FINISHED (err u102))
(define-constant ERR-EVENT-EXPIRED (err u103))
(define-constant ERR-EVENT-NOT-FOUND (err u105))
(define-constant ERR-DUPLICATE-EVENT-REGISTRATION (err u108))
(define-constant ERR-EVENT-CURRENTLY-INACTIVE (err u120))
(define-constant ERR-EVENT-ALREADY-DEACTIVATED (err u1006))

;; Error constants for event configuration validation
(define-constant ERR-INVALID-DURATION-RANGE (err u107))
(define-constant ERR-INVALID-START-TIME (err u110))
(define-constant ERR-INVALID-REWARD-CONFIGURATION (err u111))
(define-constant ERR-INVALID-MINIMUM-PARTICIPATION (err u112))
(define-constant ERR-INVALID-EVENT-TITLE (err u2000))
(define-constant ERR-INVALID-EVENT-DESCRIPTION (err u2001))
(define-constant ERR-INVALID-TEXT-FORMAT (err u2002))

;; Error constants for attendance verification
(define-constant ERR-MISSING-CHECK-IN-RECORD (err u121))
(define-constant ERR-ATTENDANCE-ALREADY-VERIFIED (err u122))
(define-constant ERR-INVALID-PARTICIPANT-ADDRESS (err u123))

;; Error constants for treasury operations
(define-constant ERR-INVALID-DEPOSIT-AMOUNT (err u1005))
(define-constant ERR-TRANSFER-OPERATION-FAILED (err u1007))

;; Event duration boundaries in blockchain blocks (approximately 10 minutes per block)
(define-constant maximum-event-duration-in-blocks u52560) ;; Approximately 365 days
(define-constant minimum-event-duration-in-blocks u144)   ;; Approximately 1 day

;; Maximum reward amount per participant in microSTX to prevent excessive payouts
(define-constant maximum-reward-amount-per-participant u1000000000000)

;; Text validation constraints for event metadata
(define-constant minimum-title-character-length u3)
(define-constant maximum-title-character-length u50)
(define-constant minimum-description-character-length u10)
(define-constant maximum-description-character-length u200)

;; Standard blockchain burn address for validation purposes
(define-constant burn-wallet-address 'SP000000000000000000002Q6VF78)

;; Principal with administrative privileges for contract management
(define-data-var contract-administrator principal tx-sender)

;; Sequential counter for generating unique event identifiers
(define-data-var next-available-event-identifier uint u0)

;; Total STX balance available in contract treasury for reward distribution
(define-data-var reward-treasury-balance uint u0)

;; Comprehensive event information storage mapping event ID to configuration details
(define-map event-registry
    uint 
    {
        event-title: (string-ascii 50),
        event-description: (string-ascii 200),
        event-start-block-height: uint,
        event-end-block-height: uint,
        participant-base-reward-amount: uint,
        participant-bonus-reward-amount: uint,
        minimum-required-attendance-blocks: uint,
        event-organizer-principal: principal,
        is-event-active: bool
    })

;; Individual participant attendance tracking for each event
(define-map participant-attendance-log
    { event-identifier: uint, participant-principal: principal }
    {
        initial-check-in-block: uint,
        final-check-out-block: uint,
        total-attendance-duration-blocks: uint,
        has-been-verified: bool
    })

;; Verification audit trail with verifier details and timestamp
(define-map attendance-verification-audit-log
    { event-identifier: uint, participant-principal: principal }
    {
        verifying-principal: principal,
        verification-block-height: uint
    })

;; Reward claim history to prevent duplicate withdrawals
(define-map participant-reward-claim-history
    { event-identifier: uint, participant-principal: principal }
    {
        total-amount-distributed: uint,
        distribution-block-height: uint,
        applied-reward-tier: uint ;; Tier 1: base reward only, Tier 2: base plus bonus
    })

;; Authorization registry for attendance verification privileges
(define-map attendance-verifier-authorization-registry principal bool)

;; Retrieves the current administrative principal of the contract
(define-read-only (get-contract-administrator)
    (var-get contract-administrator))

;; Fetches complete event configuration and metadata by unique identifier
(define-read-only (get-event-configuration (event-identifier uint))
    (map-get? event-registry event-identifier))

;; Retrieves attendance information for a specific participant at an event
(define-read-only (get-participant-attendance-information (event-identifier uint) (participant-principal principal))
    (map-get? participant-attendance-log {event-identifier: event-identifier, participant-principal: participant-principal}))

;; Fetches reward claim history for a participant at a specific event
(define-read-only (get-participant-reward-claim-record (event-identifier uint) (participant-principal principal))
    (map-get? participant-reward-claim-history {event-identifier: event-identifier, participant-principal: participant-principal}))

;; Checks whether a principal has attendance verification authorization
(define-read-only (check-verifier-authorization-status (verifier-principal principal))
    (default-to false (map-get? attendance-verifier-authorization-registry verifier-principal)))

;; Validates whether an event identifier exists in the registry
(define-read-only (validate-event-existence (event-identifier uint))
    (is-some (map-get? event-registry event-identifier)))

;; Determines if participant attendance is eligible for verification
(define-read-only (check-attendance-verification-eligibility (event-identifier uint) (participant-principal principal))
    (let ((attendance-record (get-participant-attendance-information event-identifier participant-principal))
          (event-configuration (get-event-configuration event-identifier)))
        (and 
            (is-some attendance-record)
            (is-some event-configuration)
            (get is-event-active (unwrap! event-configuration false))
            (> (get initial-check-in-block (unwrap! attendance-record false)) u0)
            (not (get has-been-verified (unwrap! attendance-record false)))
        )))

;; Retrieves detailed verification audit information for an attendance record
(define-read-only (get-attendance-verification-audit-details (event-identifier uint) (participant-principal principal))
    (map-get? attendance-verification-audit-log {event-identifier: event-identifier, participant-principal: participant-principal}))

;; Returns comprehensive verification status including audit metadata
(define-read-only (get-comprehensive-verification-status (event-identifier uint) (participant-principal principal))
    (let ((attendance-record (get-participant-attendance-information event-identifier participant-principal))
          (audit-information (get-attendance-verification-audit-details event-identifier participant-principal)))
        {
            verification-status: (match attendance-record
                        record (get has-been-verified record)
                        false),
            audit-metadata: audit-information
        }))

;; Validates that text content doesn't begin or end with whitespace characters
(define-private (validate-text-format (text-content (string-ascii 200)))
    (let ((content-length (len text-content)))
        (and
            (> content-length u0)
            (not (is-eq (unwrap-panic (element-at text-content u0)) " "))
            (not (is-eq (unwrap-panic (element-at text-content (- content-length u1))) " ")))))

;; Creates a new event with comprehensive reward configuration and validation
;; Restricted to contract administrator only
;; Returns newly created event identifier upon success
(define-public (create-new-event 
    (event-title (string-ascii 50)) 
    (event-description (string-ascii 200))
    (scheduled-start-block uint)
    (event-duration-in-blocks uint)
    (base-reward-amount uint)
    (bonus-reward-amount uint)
    (minimum-participation-duration uint))
    (let ((generated-event-identifier (+ (var-get next-available-event-identifier) u1))
          (calculated-end-block (+ scheduled-start-block event-duration-in-blocks))
          (current-block-height block-height)
          (title-character-count (len event-title))
          (description-character-count (len event-description)))
        (begin
            ;; Verify caller is contract administrator
            (asserts! (is-eq tx-sender (var-get contract-administrator)) ERR-UNAUTHORIZED-ACCESS)

            ;; Validate event title meets length and format requirements
            (asserts! (and (>= title-character-count minimum-title-character-length)
                          (<= title-character-count maximum-title-character-length)
                          (validate-text-format event-title))
                     ERR-INVALID-EVENT-TITLE)

            ;; Validate event description meets length and format requirements
            (asserts! (and (>= description-character-count minimum-description-character-length)
                          (<= description-character-count maximum-description-character-length)
                          (validate-text-format event-description))
                     ERR-INVALID-EVENT-DESCRIPTION)

            ;; Ensure event duration falls within acceptable boundaries
            (asserts! (and (>= event-duration-in-blocks minimum-event-duration-in-blocks) 
                          (<= event-duration-in-blocks maximum-event-duration-in-blocks)) 
                     ERR-INVALID-DURATION-RANGE)

            ;; Verify event is scheduled to begin in future blocks
            (asserts! (> scheduled-start-block current-block-height) 
                     ERR-INVALID-START-TIME)

            ;; Validate reward amounts are within acceptable limits
            (asserts! (and (<= base-reward-amount maximum-reward-amount-per-participant)
                          (<= bonus-reward-amount maximum-reward-amount-per-participant)
                          (> base-reward-amount u0))
                     ERR-INVALID-REWARD-CONFIGURATION)

            ;; Ensure minimum participation duration is logical
            (asserts! (and (> minimum-participation-duration u0)
                          (<= minimum-participation-duration event-duration-in-blocks))
                     ERR-INVALID-MINIMUM-PARTICIPATION)

            ;; Persist event configuration to blockchain storage
            (map-set event-registry generated-event-identifier
                {
                    event-title: event-title,
                    event-description: event-description,
                    event-start-block-height: scheduled-start-block,
                    event-end-block-height: calculated-end-block,
                    participant-base-reward-amount: base-reward-amount,
                    participant-bonus-reward-amount: bonus-reward-amount,
                    minimum-required-attendance-blocks: minimum-participation-duration,
                    event-organizer-principal: tx-sender,
                    is-event-active: true
                })

            ;; Increment identifier counter for subsequent events
            (var-set next-available-event-identifier generated-event-identifier)
            (ok generated-event-identifier))))

;; Deactivates an event to prevent further check-ins and verifications
;; Restricted to contract administrator only
(define-public (deactivate-existing-event (event-identifier uint))
    (let ((event-configuration (unwrap! (get-event-configuration event-identifier) ERR-EVENT-NOT-FOUND)))
        (begin
            ;; Verify caller is contract administrator
            (asserts! (is-eq tx-sender (var-get contract-administrator)) ERR-UNAUTHORIZED-ACCESS)
            
            ;; Confirm event is currently in active state
            (asserts! (get is-event-active event-configuration) ERR-EVENT-ALREADY-DEACTIVATED)
            
            ;; Update event status to inactive in registry
            (map-set event-registry event-identifier
                (merge event-configuration {is-event-active: false}))
            (ok true))))

;; Records participant arrival and initializes attendance tracking
;; Participants can only check in once per event during active event window
(define-public (record-participant-check-in (event-identifier uint))
    (let ((event-configuration (unwrap! (get-event-configuration event-identifier) ERR-EVENT-NOT-FOUND)))
        (begin
            ;; Verify event is currently active
            (asserts! (get is-event-active event-configuration) ERR-EVENT-EXPIRED)
            
            ;; Confirm event has already started
            (asserts! (>= block-height (get event-start-block-height event-configuration)) ERR-EVENT-NOT-FINISHED)
            
            ;; Ensure event has not yet concluded
            (asserts! (< block-height (get event-end-block-height event-configuration)) ERR-EVENT-EXPIRED)
            
            ;; Verify participant has not already checked in
            (asserts! (is-none (get-participant-attendance-information event-identifier tx-sender)) ERR-DUPLICATE-EVENT-REGISTRATION)
            
            ;; Initialize attendance record with check-in timestamp
            (map-set participant-attendance-log
                {event-identifier: event-identifier, participant-principal: tx-sender}
                {
                    initial-check-in-block: block-height,
                    final-check-out-block: u0,
                    total-attendance-duration-blocks: u0,
                    has-been-verified: false
                })
            (ok true))))

;; Records participant departure and finalizes attendance duration calculation
;; Returns total number of blocks participant was present
(define-public (record-participant-check-out (event-identifier uint))
    (let ((attendance-record (unwrap! (get-participant-attendance-information event-identifier tx-sender) ERR-EVENT-NOT-FOUND))
          (event-configuration (unwrap! (get-event-configuration event-identifier) ERR-EVENT-NOT-FOUND)))
        (begin
            ;; Verify event remains active
            (asserts! (get is-event-active event-configuration) ERR-EVENT-EXPIRED)
            
            ;; Ensure check-out occurs after check-in
            (asserts! (> block-height (get initial-check-in-block attendance-record)) ERR-INVALID-DURATION-RANGE)
            
            ;; Calculate total attendance duration in blocks
            (let ((calculated-duration (- block-height (get initial-check-in-block attendance-record))))
                ;; Update attendance record with finalized information
                (map-set participant-attendance-log
                    {event-identifier: event-identifier, participant-principal: tx-sender}
                    {
                        initial-check-in-block: (get initial-check-in-block attendance-record),
                        final-check-out-block: block-height,
                        total-attendance-duration-blocks: calculated-duration,
                        has-been-verified: false
                    })
                (ok calculated-duration)))))

;; Validates and confirms participant attendance authenticity
;; Restricted to authorized verifiers only
;; Verifiers cannot validate their own attendance
(define-public (validate-participant-attendance (event-identifier uint) (participant-principal principal))
    (let ((attendance-record (unwrap! (get-participant-attendance-information event-identifier participant-principal) ERR-EVENT-NOT-FOUND))
          (event-configuration (unwrap! (get-event-configuration event-identifier) ERR-EVENT-NOT-FOUND)))
        (begin
            ;; Verify caller has verifier authorization
            (asserts! (check-verifier-authorization-status tx-sender) ERR-UNAUTHORIZED-ACCESS)
            
            ;; Confirm event is currently active
            (asserts! (get is-event-active event-configuration) ERR-EVENT-CURRENTLY-INACTIVE)
            
            ;; Prevent self-verification by verifiers
            (asserts! (not (is-eq participant-principal tx-sender)) ERR-INVALID-PARTICIPANT-ADDRESS)
            
            ;; Ensure attendance has not been previously verified
            (asserts! (not (get has-been-verified attendance-record)) ERR-ATTENDANCE-ALREADY-VERIFIED)
            
            ;; Confirm participant has valid check-in record
            (asserts! (> (get initial-check-in-block attendance-record) u0) ERR-MISSING-CHECK-IN-RECORD)

            ;; Update attendance record with verification status
            (map-set participant-attendance-log
                {event-identifier: event-identifier, participant-principal: participant-principal}
                (merge attendance-record {has-been-verified: true}))

            ;; Create audit trail for verification action
            (map-set attendance-verification-audit-log
                {event-identifier: event-identifier, participant-principal: participant-principal}
                {
                    verifying-principal: tx-sender,
                    verification-block-height: block-height
                })
            (ok true))))

;; Processes reward distribution for verified event attendance
;; Automatically calculates tiered rewards based on participation duration
;; Returns total reward amount transferred to participant
(define-public (distribute-attendance-reward (event-identifier uint))
    (let ((event-configuration (unwrap! (get-event-configuration event-identifier) ERR-EVENT-NOT-FOUND))
          (attendance-record (unwrap! (get-participant-attendance-information event-identifier tx-sender) ERR-EVENT-NOT-FOUND)))
        (begin
            ;; Verify event has concluded
            (asserts! (> block-height (get event-end-block-height event-configuration)) ERR-EVENT-NOT-FINISHED)
            
            ;; Confirm attendance has been verified
            (asserts! (get has-been-verified attendance-record) ERR-UNAUTHORIZED-ACCESS)
            
            ;; Ensure reward has not been previously claimed
            (asserts! (is-none (get-participant-reward-claim-record event-identifier tx-sender)) ERR-REWARD-ALREADY-CLAIMED)

            ;; Calculate total reward based on attendance duration
            (let ((base-reward-payout (get participant-base-reward-amount event-configuration))
                  (bonus-reward-payout (if (>= (get total-attendance-duration-blocks attendance-record)
                                      (get minimum-required-attendance-blocks event-configuration))
                                  (get participant-bonus-reward-amount event-configuration)
                                  u0))
                  (combined-reward-amount (+ base-reward-payout bonus-reward-payout)))

                ;; Verify sufficient treasury funds available
                (asserts! (<= combined-reward-amount (var-get reward-treasury-balance)) ERR-INSUFFICIENT-TREASURY-BALANCE)
                
                ;; Execute reward transfer to participant
                (try! (as-contract (stx-transfer? combined-reward-amount tx-sender tx-sender)))
                
                ;; Update treasury balance after distribution
                (var-set reward-treasury-balance (- (var-get reward-treasury-balance) combined-reward-amount))

                ;; Record reward claim in history
                (map-set participant-reward-claim-history
                    {event-identifier: event-identifier, participant-principal: tx-sender}
                    {
                        total-amount-distributed: combined-reward-amount,
                        distribution-block-height: block-height,
                        applied-reward-tier: (if (> bonus-reward-payout u0) u2 u1)
                    })
                (ok combined-reward-amount)))))

;; Grants attendance verification privileges to a new principal
;; Restricted to contract administrator only
(define-public (authorize-attendance-verifier (verifier-principal principal))
    (begin
        ;; Verify caller is contract administrator
        (asserts! (is-eq tx-sender (var-get contract-administrator)) ERR-UNAUTHORIZED-ACCESS)
        
        ;; Prevent authorization of burn address
        (asserts! (not (is-eq verifier-principal burn-wallet-address)) ERR-INVALID-PRINCIPAL-ADDRESS)
        
        ;; Confirm verifier is not already authorized
        (asserts! (not (default-to false (map-get? attendance-verifier-authorization-registry verifier-principal))) ERR-VERIFIER-ALREADY-AUTHORIZED)
        
        ;; Add verifier to authorization registry
        (map-set attendance-verifier-authorization-registry verifier-principal true)
        (ok true)))

;; Revokes attendance verification privileges from a principal
;; Restricted to contract administrator only
(define-public (revoke-verifier-authorization (verifier-principal principal))
    (begin
        ;; Verify caller is contract administrator
        (asserts! (is-eq tx-sender (var-get contract-administrator)) ERR-UNAUTHORIZED-ACCESS)
        
        ;; Prevent operations on burn address
        (asserts! (not (is-eq verifier-principal burn-wallet-address)) ERR-INVALID-PRINCIPAL-ADDRESS)
        
        ;; Confirm verifier is currently authorized
        (asserts! (default-to false (map-get? attendance-verifier-authorization-registry verifier-principal)) ERR-VERIFIER-NOT-AUTHORIZED)
        
        ;; Remove verifier from authorization registry
        (map-set attendance-verifier-authorization-registry verifier-principal false)
        (ok true)))

;; Accepts STX deposits to fund reward distribution treasury
;; Open to any principal wishing to contribute
(define-public (contribute-to-reward-treasury (contribution-amount uint))
    (begin
        ;; Validate contribution is positive amount
        (asserts! (> contribution-amount u0) ERR-INVALID-DEPOSIT-AMOUNT)
        
        ;; Verify sender has sufficient balance
        (asserts! (<= contribution-amount (stx-get-balance tx-sender)) ERR-INVALID-DEPOSIT-AMOUNT)
        
        ;; Execute STX transfer to contract
        (let ((transfer-execution (try! (stx-transfer? contribution-amount tx-sender (as-contract tx-sender)))))
            (begin
                ;; Update treasury balance after successful transfer
                (var-set reward-treasury-balance (+ (var-get reward-treasury-balance) contribution-amount))
                (ok true)))))

;; Extracts STX from reward treasury
;; Restricted to contract administrator only
(define-public (extract-treasury-funds (withdrawal-amount uint))
    (begin
        ;; Verify caller is contract administrator
        (asserts! (is-eq tx-sender (var-get contract-administrator)) ERR-UNAUTHORIZED-ACCESS)
        
        ;; Confirm sufficient treasury balance for withdrawal
        (asserts! (<= withdrawal-amount (var-get reward-treasury-balance)) ERR-INSUFFICIENT-TREASURY-BALANCE)
        
        ;; Execute STX transfer to administrator
        (try! (as-contract (stx-transfer? withdrawal-amount tx-sender tx-sender)))
        
        ;; Update treasury balance after withdrawal
        (var-set reward-treasury-balance (- (var-get reward-treasury-balance) withdrawal-amount))
        (ok true)))