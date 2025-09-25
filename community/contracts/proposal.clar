;; Community Proposal Management Smart Contract

(define-map community-proposals 
    { proposal-id: uint }
    {
        title: (string-utf8 100),
        description: (string-utf8 500),
        creator: principal,
        created-at-block: uint,
        voting-start-block: uint,
        voting-end-block: uint,
        yes-votes: uint,
        no-votes: uint,
        status: (string-utf8 20),
        is-finalized: bool
    }
)

;; Track user voting to prevent duplicate votes
(define-map user-votes
    { proposal-id: uint, voter: principal }
    { has-voted: bool }
)

;; Tracks the next available proposal ID
(define-data-var next-proposal-id uint u0)

;; Error constants
(define-constant ERR-ACCESS-DENIED (err u1))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u2))
(define-constant ERR-VOTING-NOT-OPEN (err u3))
(define-constant ERR-VOTE-ALREADY-CAST (err u4))
(define-constant ERR-VOTING-PERIOD-CLOSED (err u5))
(define-constant ERR-PROPOSAL-ALREADY-CLOSED (err u6))
(define-constant ERR-INVALID-VOTING-TIMEFRAME (err u7))
(define-constant ERR-INVALID-TITLE (err u8))
(define-constant ERR-INVALID-DESCRIPTION (err u9))
(define-constant ERR-INVALID-PROPOSAL-ID (err u10))

;; Only contract owner can perform admin actions
(define-constant CONTRACT-OWNER tx-sender)

;; Helper function to validate string input
(define-private (is-valid-string (input (string-utf8 500)))
    (and 
        (not (is-eq input u""))
        (< (len input) u500)
    )
)

;; Helper function to validate proposal ID
(define-private (is-valid-proposal-id (id uint))
    (< id (var-get next-proposal-id))
)

;; Create a new community proposal
(define-public (create-community-proposal 
    (title (string-utf8 100))
    (description (string-utf8 500))
    (voting-start-block uint)
    (voting-end-block uint)
)
    (begin
        ;; Validate inputs
        (asserts! (is-valid-string title) ERR-INVALID-TITLE)
        (asserts! (is-valid-string description) ERR-INVALID-DESCRIPTION)
        
        ;; Validate voting period
        (asserts! (> voting-end-block voting-start-block) ERR-INVALID-VOTING-TIMEFRAME)
        
        ;; Get next proposal ID
        (let ((proposal-id (var-get next-proposal-id)))
            
            ;; Store proposal details
            (map-set community-proposals 
                { proposal-id: proposal-id }
                {
                    title: title,
                    description: description,
                    creator: tx-sender,
                    created-at-block: block-height,
                    voting-start-block: voting-start-block,
                    voting-end-block: voting-end-block,
                    yes-votes: u0,
                    no-votes: u0,
                    status: u"PENDING",
                    is-finalized: false
                }
            )
            
            ;; Increment proposal ID
            (var-set next-proposal-id (+ proposal-id u1))
            
            ;; Return proposal ID
            (ok proposal-id)
        )
    )
)

;; Cast vote on a community proposal
(define-public (submit-vote 
    (proposal-id uint)
    (vote-yes bool)
)
    (begin
        ;; Validate proposal ID
        (asserts! (is-valid-proposal-id proposal-id) ERR-INVALID-PROPOSAL-ID)
        
        (let 
            (
                (proposal (unwrap! 
                    (map-get? community-proposals { proposal-id: proposal-id }) 
                    ERR-PROPOSAL-NOT-FOUND
                ))
                (current-block block-height)
            )
            ;; Check voting is active
            (asserts! 
                (and 
                    (<= current-block (get voting-end-block proposal))
                    (>= current-block (get voting-start-block proposal))
                ) 
                ERR-VOTING-NOT-OPEN
            )
            
            ;; Prevent duplicate voting
            (asserts! 
                (is-none (map-get? user-votes 
                    { proposal-id: proposal-id, voter: tx-sender }
                )) 
                ERR-VOTE-ALREADY-CAST
            )
            
            ;; Record user vote
            (map-set user-votes 
                { proposal-id: proposal-id, voter: tx-sender }
                { has-voted: true }
            )
            
            ;; Update vote counts
            (if vote-yes
                (map-set community-proposals 
                    { proposal-id: proposal-id }
                    (merge proposal { 
                        yes-votes: (+ (get yes-votes proposal) u1) 
                    })
                )
                (map-set community-proposals 
                    { proposal-id: proposal-id }
                    (merge proposal { 
                        no-votes: (+ (get no-votes proposal) u1) 
                    })
                )
            )
            
            (ok true)
        )
    )
)

;; Finalize a community proposal if voting has ended and it passes
(define-public (close-proposal (proposal-id uint))
    (begin
        ;; Validate proposal ID
        (asserts! (is-valid-proposal-id proposal-id) ERR-INVALID-PROPOSAL-ID)
        
        (let 
            (
                (proposal (unwrap! 
                    (map-get? community-proposals { proposal-id: proposal-id }) 
                    ERR-PROPOSAL-NOT-FOUND
                ))
                (current-block block-height)
            )
            ;; Check proposal hasn't been finalized
            (asserts! (not (get is-finalized proposal)) ERR-PROPOSAL-ALREADY-CLOSED)
            
            ;; Check voting has ended
            (asserts! (> current-block (get voting-end-block proposal)) ERR-VOTING-NOT-OPEN)
            
            ;; Check if proposal passes (more yes votes than no votes)
            (let ((is-approved (> (get yes-votes proposal) (get no-votes proposal))))
                (if is-approved
                    (begin
                        ;; Mark proposal as approved
                        (map-set community-proposals 
                            { proposal-id: proposal-id }
                            (merge proposal { 
                                status: u"APPROVED",
                                is-finalized: true 
                            })
                        )
                        (ok true)
                    )
                    (begin
                        ;; Mark proposal as rejected
                        (map-set community-proposals 
                            { proposal-id: proposal-id }
                            (merge proposal { 
                                status: u"REJECTED",
                                is-finalized: true 
                            })
                        )
                        (ok false)
                    )
                )
            )
        )
    )
)

;; Read a community proposal's details
(define-read-only (get-proposal-info (proposal-id uint))
    (if (is-valid-proposal-id proposal-id)
        (map-get? community-proposals { proposal-id: proposal-id })
        none
    )
)

;; Administrative function to cancel a proposal (only by contract owner)
(define-public (cancel-proposal (proposal-id uint))
    (begin
        ;; Validate proposal ID
        (asserts! (is-valid-proposal-id proposal-id) ERR-INVALID-PROPOSAL-ID)
        
        (let 
            (
                (proposal (unwrap! 
                    (map-get? community-proposals { proposal-id: proposal-id }) 
                    ERR-PROPOSAL-NOT-FOUND
                ))
            )
            ;; Only contract owner can cancel
            (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-ACCESS-DENIED)
            
            ;; Update proposal status
            (map-set community-proposals 
                { proposal-id: proposal-id }
                (merge proposal { 
                    status: u"CANCELLED",
                    is-finalized: true 
                })
            )
            
            (ok true)
        )
    )
)

;; Get total number of community proposals
(define-read-only (get-total-proposals)
    (var-get next-proposal-id)
)
