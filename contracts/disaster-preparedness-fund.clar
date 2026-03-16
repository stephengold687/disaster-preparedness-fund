;; Disaster Preparedness Fund Smart Contract
;; Manages community emergency readiness projects with tokenized funding and on-chain tracking

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-deadline-passed (err u104))
(define-constant err-already-funded (err u105))
(define-constant err-not-active (err u106))
(define-constant err-insufficient-balance (err u107))
(define-constant err-already-verified (err u108))
(define-constant err-invalid-status (err u109))
(define-constant err-milestone-not-complete (err u110))
(define-constant err-invalid-percentage (err u111))
(define-constant err-already-voted (err u112))
(define-constant err-minimum-not-met (err u113))
(define-constant err-already-withdrawn (err u114))

(define-constant min-project-duration u144) ;; ~1 day in blocks
(define-constant max-project-duration u52560) ;; ~1 year in blocks
(define-constant min-funding-goal u1000000) ;; 1 STX in microstacks
(define-constant max-contribution u100000000000) ;; 100k STX
(define-constant voting-threshold u60) ;; 60% approval needed

;; Data Variables
(define-data-var project-nonce uint u0)
(define-data-var milestone-nonce uint u0)
(define-data-var contract-paused bool false)

;; Project status codes
(define-constant status-pending u0)
(define-constant status-active u1)
(define-constant status-funded u2)
(define-constant status-completed u3)
(define-constant status-cancelled u4)

;; Data Maps
(define-map projects
  uint
  {
    owner: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    funding-goal: uint,
    total-raised: uint,
    deadline: uint,
    status: uint,
    created-at: uint,
    milestone-count: uint,
    validator: (optional principal),
    withdrawn-amount: uint,
    contributor-count: uint
  }
)

(define-map contributions
  {project-id: uint, contributor: principal}
  {
    amount: uint,
    tokens: uint,
    timestamp: uint,
    refunded: bool
  }
)

(define-map milestones
  uint
  {
    project-id: uint,
    title: (string-ascii 100),
    description: (string-ascii 300),
    fund-percentage: uint,
    verified: bool,
    verified-by: (optional principal),
    verified-at: (optional uint),
    created-at: uint
  }
)

(define-map project-milestones
  {project-id: uint, milestone-index: uint}
  uint
)

(define-map withdrawal-requests
  {project-id: uint, request-id: uint}
  {
    amount: uint,
    reason: (string-ascii 200),
    requester: principal,
    approved: bool,
    vote-count: uint,
    total-votes: uint,
    processed: bool,
    created-at: uint
  }
)

(define-map withdrawal-votes
  {project-id: uint, request-id: uint, voter: principal}
  bool
)

(define-map project-flags
  {project-id: uint, flagger: principal}
  {
    reason: (string-ascii 200),
    timestamp: uint,
    resolved: bool
  }
)

(define-map validators
  principal
  bool
)

;; Private Functions
(define-private (calculate-tokens (amount uint) (total-supply uint))
  (if (is-eq total-supply u0)
    amount
    (/ (* amount u1000000) total-supply)
  )
)

(define-private (is-project-active (project-id uint))
  (match (map-get? projects project-id)
    project (and 
      (is-eq (get status project) status-active)
      (< stacks-block-height (get deadline project))
    )
    false
  )
)

(define-private (get-project-balance (project-id uint))
  (match (map-get? projects project-id)
    project (- (get total-raised project) (get withdrawn-amount project))
    u0
  )
)

;; Read-only Functions
(define-read-only (get-project-details (project-id uint))
  (map-get? projects project-id)
)

(define-read-only (get-contribution (project-id uint) (contributor principal))
  (map-get? contributions {project-id: project-id, contributor: contributor})
)

(define-read-only (get-milestone (milestone-id uint))
  (map-get? milestones milestone-id)
)

(define-read-only (get-project-milestone (project-id uint) (milestone-index uint))
  (map-get? project-milestones {project-id: project-id, milestone-index: milestone-index})
)

(define-read-only (get-withdrawal-request (project-id uint) (request-id uint))
  (map-get? withdrawal-requests {project-id: project-id, request-id: request-id})
)

(define-read-only (calculate-voting-power (project-id uint) (voter principal))
  (match (map-get? contributions {project-id: project-id, contributor: voter})
    contribution (get tokens contribution)
    u0
  )
)

(define-read-only (is-validator (address principal))
  (default-to false (map-get? validators address))
)

(define-read-only (get-contract-paused)
  (var-get contract-paused)
)

(define-read-only (get-current-project-nonce)
  (var-get project-nonce)
)

;; Public Functions

;; Project Management
(define-public (create-project 
  (title (string-ascii 100))
  (description (string-ascii 500))
  (funding-goal uint)
  (duration uint)
)
  (let
    (
      (project-id (var-get project-nonce))
      (deadline (+ stacks-block-height duration))
    )
    (asserts! (not (var-get contract-paused)) err-invalid-status)
    (asserts! (>= funding-goal min-funding-goal) err-invalid-amount)
    (asserts! (and (>= duration min-project-duration) (<= duration max-project-duration)) err-invalid-amount)
    
    (map-set projects project-id
      {
        owner: tx-sender,
        title: title,
        description: description,
        funding-goal: funding-goal,
        total-raised: u0,
        deadline: deadline,
        status: status-active,
        created-at: stacks-block-height,
        milestone-count: u0,
        validator: none,
        withdrawn-amount: u0,
        contributor-count: u0
      }
    )
    
    (var-set project-nonce (+ project-id u1))
    (ok project-id)
  )
)

(define-public (update-project-status (project-id uint) (new-status uint))
  (let
    (
      (project (unwrap! (map-get? projects project-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner project)) err-unauthorized)
    (asserts! (<= new-status status-cancelled) err-invalid-status)
    
    (map-set projects project-id
      (merge project {status: new-status})
    )
    (ok true)
  )
)

(define-public (add-milestone
  (project-id uint)
  (title (string-ascii 100))
  (description (string-ascii 300))
  (fund-percentage uint)
)
  (let
    (
      (project (unwrap! (map-get? projects project-id) err-not-found))
      (milestone-id (var-get milestone-nonce))
      (current-count (get milestone-count project))
    )
    (asserts! (is-eq tx-sender (get owner project)) err-unauthorized)
    (asserts! (and (> fund-percentage u0) (<= fund-percentage u100)) err-invalid-percentage)
    
    (map-set milestones milestone-id
      {
        project-id: project-id,
        title: title,
        description: description,
        fund-percentage: fund-percentage,
        verified: false,
        verified-by: none,
        verified-at: none,
        created-at: stacks-block-height
      }
    )
    
    (map-set project-milestones
      {project-id: project-id, milestone-index: current-count}
      milestone-id
    )
    
    (map-set projects project-id
      (merge project {milestone-count: (+ current-count u1)})
    )
    
    (var-set milestone-nonce (+ milestone-id u1))
    (ok milestone-id)
  )
)

(define-public (assign-validator (project-id uint) (validator-address principal))
  (let
    (
      (project (unwrap! (map-get? projects project-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner project)) err-unauthorized)
    (asserts! (is-validator validator-address) err-unauthorized)
    
    (map-set projects project-id
      (merge project {validator: (some validator-address)})
    )
    (ok true)
  )
)

;; Funding Operations
(define-public (contribute-to-project (project-id uint) (amount uint))
  (let
    (
      (project (unwrap! (map-get? projects project-id) err-not-found))
      (existing-contribution (map-get? contributions {project-id: project-id, contributor: tx-sender}))
      (current-amount (match existing-contribution contrib (get amount contrib) u0))
      (new-total (+ current-amount amount))
      (tokens (calculate-tokens amount (get total-raised project)))
      (new-raised (+ (get total-raised project) amount))
    )
    (asserts! (is-project-active project-id) err-not-active)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (<= new-total max-contribution) err-invalid-amount)
    (asserts! (not (var-get contract-paused)) err-invalid-status)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (match existing-contribution
      contrib
        (map-set contributions
          {project-id: project-id, contributor: tx-sender}
          (merge contrib {
            amount: new-total,
            tokens: (+ (get tokens contrib) tokens)
          })
        )
      (begin
        (map-set contributions
          {project-id: project-id, contributor: tx-sender}
          {
            amount: amount,
            tokens: tokens,
            timestamp: stacks-block-height,
            refunded: false
          }
        )
        (map-set projects project-id
          (merge project {
            total-raised: new-raised,
            contributor-count: (+ (get contributor-count project) u1),
            status: (if (>= new-raised (get funding-goal project)) status-funded (get status project))
          })
        )
      )
    )
    
    (map-set projects project-id
      (merge project {
        total-raised: new-raised,
        status: (if (>= new-raised (get funding-goal project)) status-funded (get status project))
      })
    )
    
    (ok true)
  )
)

(define-public (request-withdrawal
  (project-id uint)
  (amount uint)
  (reason (string-ascii 200))
  (request-id uint)
)
  (let
    (
      (project (unwrap! (map-get? projects project-id) err-not-found))
      (available-balance (get-project-balance project-id))
    )
    (asserts! (is-eq tx-sender (get owner project)) err-unauthorized)
    (asserts! (>= (get status project) status-funded) err-not-active)
    (asserts! (<= amount available-balance) err-insufficient-balance)
    
    (map-set withdrawal-requests
      {project-id: project-id, request-id: request-id}
      {
        amount: amount,
        reason: reason,
        requester: tx-sender,
        approved: false,
        vote-count: u0,
        total-votes: u0,
        processed: false,
        created-at: stacks-block-height
      }
    )
    (ok true)
  )
)

(define-public (vote-on-withdrawal (project-id uint) (request-id uint) (approve bool))
  (let
    (
      (project (unwrap! (map-get? projects project-id) err-not-found))
      (request (unwrap! (map-get? withdrawal-requests {project-id: project-id, request-id: request-id}) err-not-found))
      (voting-power (calculate-voting-power project-id tx-sender))
      (existing-vote (map-get? withdrawal-votes {project-id: project-id, request-id: request-id, voter: tx-sender}))
    )
    (asserts! (> voting-power u0) err-unauthorized)
    (asserts! (is-none existing-vote) err-already-voted)
    (asserts! (not (get processed request)) err-already-withdrawn)
    
    (map-set withdrawal-votes
      {project-id: project-id, request-id: request-id, voter: tx-sender}
      approve
    )
    
    (map-set withdrawal-requests
      {project-id: project-id, request-id: request-id}
      (merge request {
        vote-count: (if approve (+ (get vote-count request) voting-power) (get vote-count request)),
        total-votes: (+ (get total-votes request) voting-power)
      })
    )
    
    (ok true)
  )
)

(define-public (process-withdrawal (project-id uint) (request-id uint))
  (let
    (
      (project (unwrap! (map-get? projects project-id) err-not-found))
      (request (unwrap! (map-get? withdrawal-requests {project-id: project-id, request-id: request-id}) err-not-found))
      (approval-percentage (if (> (get total-votes request) u0)
        (/ (* (get vote-count request) u100) (get total-votes request))
        u0
      ))
    )
    (asserts! (is-eq tx-sender (get owner project)) err-unauthorized)
    (asserts! (not (get processed request)) err-already-withdrawn)
    (asserts! (>= approval-percentage voting-threshold) err-unauthorized)
    (asserts! (<= (get amount request) (get-project-balance project-id)) err-insufficient-balance)
    
    (try! (as-contract (stx-transfer? (get amount request) tx-sender (get owner project))))
    
    (map-set withdrawal-requests
      {project-id: project-id, request-id: request-id}
      (merge request {processed: true, approved: true})
    )
    
    (map-set projects project-id
      (merge project {
        withdrawn-amount: (+ (get withdrawn-amount project) (get amount request))
      })
    )
    
    (ok true)
  )
)

(define-public (refund-contributor (project-id uint))
  (let
    (
      (project (unwrap! (map-get? projects project-id) err-not-found))
      (contribution (unwrap! (map-get? contributions {project-id: project-id, contributor: tx-sender}) err-not-found))
    )
    (asserts! (is-eq (get status project) status-cancelled) err-invalid-status)
    (asserts! (not (get refunded contribution)) err-already-withdrawn)
    (asserts! (> (get amount contribution) u0) err-invalid-amount)
    
    (try! (as-contract (stx-transfer? (get amount contribution) tx-sender tx-sender)))
    
    (map-set contributions
      {project-id: project-id, contributor: tx-sender}
      (merge contribution {refunded: true})
    )
    
    (ok true)
  )
)

;; Verification Functions
(define-public (verify-milestone (milestone-id uint))
  (let
    (
      (milestone (unwrap! (map-get? milestones milestone-id) err-not-found))
      (project (unwrap! (map-get? projects (get project-id milestone)) err-not-found))
    )
    (asserts! 
      (or 
        (is-eq tx-sender (get owner project))
        (match (get validator project)
          validator-address (is-eq tx-sender validator-address)
          false
        )
      )
      err-unauthorized
    )
    (asserts! (not (get verified milestone)) err-already-verified)
    
    (map-set milestones milestone-id
      (merge milestone {
        verified: true,
        verified-by: (some tx-sender),
        verified-at: (some stacks-block-height)
      })
    )
    
    (ok true)
  )
)

(define-public (flag-project (project-id uint) (reason (string-ascii 200)))
  (let
    (
      (project (unwrap! (map-get? projects project-id) err-not-found))
    )
    (map-set project-flags
      {project-id: project-id, flagger: tx-sender}
      {
        reason: reason,
        timestamp: stacks-block-height,
        resolved: false
      }
    )
    (ok true)
  )
)

(define-public (resolve-flag (project-id uint) (flagger principal))
  (let
    (
      (project (unwrap! (map-get? projects project-id) err-not-found))
      (flag (unwrap! (map-get? project-flags {project-id: project-id, flagger: flagger}) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set project-flags
      {project-id: project-id, flagger: flagger}
      (merge flag {resolved: true})
    )
    (ok true)
  )
)

;; Administrative Functions
(define-public (add-validator (validator-address principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set validators validator-address true)
    (ok true)
  )
)

(define-public (remove-validator (validator-address principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set validators validator-address false)
    (ok true)
  )
)

(define-public (toggle-contract-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused (not (var-get contract-paused)))
    (ok true)
  )
)

(define-public (emergency-withdraw (project-id uint))
  (let
    (
      (project (unwrap! (map-get? projects project-id) err-not-found))
      (balance (get-project-balance project-id))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> balance u0) err-insufficient-balance)
    
    (try! (as-contract (stx-transfer? balance tx-sender contract-owner)))
    
    (map-set projects project-id
      (merge project {
        withdrawn-amount: (+ (get withdrawn-amount project) balance),
        status: status-cancelled
      })
    )
    
    (ok true)
  )
)

;; title: disaster-preparedness-fund
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

