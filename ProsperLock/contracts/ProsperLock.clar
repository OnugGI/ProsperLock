;; ProsperLock - Milestone-Driven Savings Framework
;; A smart contract for disciplined wealth building through structured lock mechanisms

;; Constants
(define-constant system-controller tx-sender)
(define-constant err-controller-only (err u100))
(define-constant err-lock-not-found (err u101))
(define-constant err-lock-already-active (err u102))
(define-constant err-insufficient-reserves (err u103))
(define-constant err-invalid-value (err u104))
(define-constant err-lock-suspended (err u105))
(define-constant err-unauthorized-operation (err u106))

;; Data Variables
(define-data-var total-locks-established uint u0)
(define-data-var early-release-fee uint u100) ;; 1% = 100 basis points

;; Data Maps
(define-map prosperity-locks
  { participant: principal }
  {
    lock-identifier: (string-ascii 50),
    target-milestone: uint,
    reserve-balance: uint,
    installment-amount: uint,
    installment-period-blocks: uint, ;; blocks between scheduled installments
    last-installment-block: uint,
    lock-established-block: uint,
    lock-operational: bool,
    compound-mode-active: bool
  }
)

(define-map participant-profile
  { participant: principal }
  { 
    total-installments: uint,
    total-releases: uint,
    incentive-credits: uint
  }
)

(define-map operation-log
  { participant: principal, operation-index: uint }
  {
    operation-value: uint,
    block-recorded: uint,
    operation-label: (string-ascii 20) ;; "installment", "checkpoint", "incentive"
  }
)

(define-map participant-operation-index
  { participant: principal }
  { index: uint }
)

;; Read-only functions
(define-read-only (get-lock-state (participant principal))
  (map-get? prosperity-locks { participant: participant })
)

(define-read-only (get-participant-profile (participant principal))
  (default-to 
    { total-installments: u0, total-releases: u0, incentive-credits: u0 }
    (map-get? participant-profile { participant: participant })
  )
)

(define-read-only (get-operation-record (participant principal) (operation-index uint))
  (map-get? operation-log { participant: participant, operation-index: operation-index })
)

(define-read-only (get-release-fee)
  (var-get early-release-fee)
)

(define-read-only (compute-lock-advancement (participant principal))
  (let (
    (lock-data (unwrap! (get-lock-state participant) (err err-lock-not-found)))
  )
    (ok {
      advancement-rate: (/ (* (get reserve-balance lock-data) u10000) (get target-milestone lock-data)),
      deficit-amount: (- (get target-milestone lock-data) (get reserve-balance lock-data))
    })
  )
)

(define-read-only (get-operation-index (participant principal))
  (default-to 
    { index: u0 }
    (map-get? participant-operation-index { participant: participant })
  )
)

(define-read-only (get-block-number)
  stacks-block-height
)

;; Public functions
(define-public (establish-lock 
  (lock-identifier (string-ascii 50))
  (target-milestone uint)
  (installment-amount uint)
  (installment-period-blocks uint)
  (compound-mode-active bool)
)
  (let (
    (existing-lock (get-lock-state tx-sender))
    (establishment-block stacks-block-height)
  )
    (asserts! (is-none existing-lock) err-lock-already-active)
    (asserts! (> target-milestone u0) err-invalid-value)
    
    (map-set prosperity-locks
      { participant: tx-sender }
      {
        lock-identifier: lock-identifier,
        target-milestone: target-milestone,
        reserve-balance: u0,
        installment-amount: installment-amount,
        installment-period-blocks: installment-period-blocks,
        last-installment-block: establishment-block,
        lock-established-block: establishment-block,
        lock-operational: true,
        compound-mode-active: compound-mode-active
      }
    )
    
    (var-set total-locks-established (+ (var-get total-locks-established) u1))
    (ok true)
  )
)

(define-public (submit-installment (installment-value uint))
  (let (
    (lock-data (unwrap! (get-lock-state tx-sender) err-lock-not-found))
    (profile (get-participant-profile tx-sender))
    (op-index (get index (get-operation-index tx-sender)))
    (current-block stacks-block-height)
  )
    (asserts! (> installment-value u0) err-invalid-value)
    (asserts! (get lock-operational lock-data) err-lock-suspended)
    
    ;; Transfer STX to contract
    (try! (stx-transfer? installment-value tx-sender (as-contract tx-sender)))
    
    ;; Update lock reserves
    (map-set prosperity-locks
      { participant: tx-sender }
      (merge lock-data {
        reserve-balance: (+ (get reserve-balance lock-data) installment-value),
        last-installment-block: current-block
      })
    )
    
    ;; Update participant profile
    (map-set participant-profile
      { participant: tx-sender }
      (merge profile {
        total-installments: (+ (get total-installments profile) installment-value)
      })
    )
    
    ;; Record operation
    (map-set operation-log
      { participant: tx-sender, operation-index: op-index }
      {
        operation-value: installment-value,
        block-recorded: current-block,
        operation-label: "installment"
      }
    )
    
    ;; Increment operation counter
    (map-set participant-operation-index
      { participant: tx-sender }
      { index: (+ op-index u1) }
    )
    
    (ok true)
  )
)

(define-public (release-reserves (release-value uint))
  (let (
    (lock-data (unwrap! (get-lock-state tx-sender) err-lock-not-found))
    (profile (get-participant-profile tx-sender))
    (fee-deduction (/ (* release-value (var-get early-release-fee)) u10000))
    (net-release (- release-value fee-deduction))
  )
    (asserts! (> release-value u0) err-invalid-value)
    (asserts! (>= (get reserve-balance lock-data) release-value) err-insufficient-reserves)
    
    ;; Transfer STX from contract to participant (minus fee)
    (try! (as-contract (stx-transfer? net-release tx-sender tx-sender)))
    
    ;; Update lock reserves
    (map-set prosperity-locks
      { participant: tx-sender }
      (merge lock-data {
        reserve-balance: (- (get reserve-balance lock-data) release-value)
      })
    )
    
    ;; Update participant profile
    (map-set participant-profile
      { participant: tx-sender }
      (merge profile {
        total-releases: (+ (get total-releases profile) release-value)
      })
    )
    
    (ok net-release)
  )
)

(define-public (revise-milestone (updated-milestone uint))
  (let (
    (lock-data (unwrap! (get-lock-state tx-sender) err-lock-not-found))
  )
    (asserts! (> updated-milestone u0) err-invalid-value)
    
    (map-set prosperity-locks
      { participant: tx-sender }
      (merge lock-data { target-milestone: updated-milestone })
    )
    (ok true)
  )
)

(define-public (toggle-lock-operation)
  (let (
    (lock-data (unwrap! (get-lock-state tx-sender) err-lock-not-found))
  )
    (map-set prosperity-locks
      { participant: tx-sender }
      (merge lock-data { lock-operational: (not (get lock-operational lock-data)) })
    )
    (ok (not (get lock-operational lock-data)))
  )
)

(define-public (distribute-incentive (receiver principal) (incentive-value uint))
  (let (
    (lock-data (unwrap! (get-lock-state receiver) err-lock-not-found))
    (profile (get-participant-profile receiver))
    (op-index (get index (get-operation-index receiver)))
    (current-block stacks-block-height)
  )
    (asserts! (is-eq tx-sender system-controller) err-controller-only)
    (asserts! (> incentive-value u0) err-invalid-value)
    
    ;; Update lock reserves
    (map-set prosperity-locks
      { participant: receiver }
      (merge lock-data {
        reserve-balance: (+ (get reserve-balance lock-data) incentive-value)
      })
    )
    
    ;; Update participant profile with incentive credits
    (map-set participant-profile
      { participant: receiver }
      (merge profile {
        incentive-credits: (+ (get incentive-credits profile) incentive-value)
      })
    )
    
    ;; Record as incentive operation
    (map-set operation-log
      { participant: receiver, operation-index: op-index }
      {
        operation-value: incentive-value,
        block-recorded: current-block,
        operation-label: "incentive"
      }
    )
    
    (map-set participant-operation-index
      { participant: receiver }
      { index: (+ op-index u1) }
    )
    
    (ok true)
  )
)

;; Admin functions
(define-public (adjust-release-fee (updated-fee uint))
  (begin
    (asserts! (is-eq tx-sender system-controller) err-controller-only)
    (asserts! (<= updated-fee u1000) err-invalid-value) ;; Max 10%
    (var-set early-release-fee updated-fee)
    (ok true)
  )
)