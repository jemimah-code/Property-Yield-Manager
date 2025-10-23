;; Real Estate Rental Income Distribution Contract
;; Manages and distributes monthly rental payments in stablecoins to fractional property token holders
;; Supports multiple properties with automated and manual yield claiming mechanisms

;; Contract constants
(define-constant contract-owner tx-sender)
(define-constant default-distribution-threshold u1000000)
(define-constant estimated-gas-per-holder u50000)
(define-constant min-month u1)
(define-constant max-month u12)
(define-constant min-year u2020)
(define-constant max-year u2100)
(define-constant max-gas-limit u10000000)
(define-constant max-property-id u1000000)
(define-constant max-token-balance u1000000000000)
(define-constant zero-address 'SP000000000000000000002Q6VF78)

;; Error constants
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-INVALID-AMOUNT (err u101))
(define-constant ERR-NO-YIELD-AVAILABLE (err u102))
(define-constant ERR-YIELD-ALREADY-CLAIMED (err u103))
(define-constant ERR-PROPERTY-NOT-FOUND (err u104))
(define-constant ERR-INSUFFICIENT-GAS-BUDGET (err u105))
(define-constant ERR-PROPERTY-ALREADY-EXISTS (err u106))
(define-constant ERR-INVALID-MONTH (err u107))
(define-constant ERR-INVALID-YEAR (err u108))
(define-constant ERR-INVALID-ADDRESS (err u109))
(define-constant ERR-INVALID-GAS-LIMIT (err u110))
(define-constant ERR-INVALID-PROPERTY-ID (err u111))
(define-constant ERR-INVALID-TOKEN-BALANCE (err u112))

;; Administrative state variables
(define-data-var contract-administrator principal contract-owner)
(define-data-var registered-property-count uint u0)
(define-data-var auto-distribution-gas-limit uint default-distribution-threshold)
(define-data-var stablecoin-token-contract principal 'SP3FBR2AGK5H9QBDH3EEN6DF8EK8JY7RX8QJ5SVTE.sip-010-trait-ft-standard)

;; Property registry mapping
(define-map property-registry
  { property-identifier: uint }
  {
    issued-token-supply: uint,
    current-monthly-rental: uint,
    last-distribution-height: uint,
    is-active: bool
  }
)

;; Rental yield tracking by period
(define-map rental-yield-records
  { property-identifier: uint, distribution-month: uint, distribution-year: uint }
  {
    total-rental-amount: uint,
    rental-per-token-share: uint,
    has-been-distributed: bool,
    recorded-at-height: uint
  }
)

;; Token ownership records
(define-map holder-token-balances
  { property-identifier: uint, token-holder: principal }
  { token-amount: uint }
)

;; Claimed yield tracking
(define-map claimed-rental-yields
  { property-identifier: uint, token-holder: principal, distribution-month: uint, distribution-year: uint }
  {
    claimed-amount: uint,
    is-claimed: bool,
    claimed-at-height: uint
  }
)

;; Pending yield accumulation
(define-map pending-rental-yields
  { property-identifier: uint, token-holder: principal }
  { accumulated-unclaimed: uint }
)

;; Private helper functions

(define-private (calculate-holder-yield-share (holder-address principal) (property-id uint) (yield-per-share uint))
  (let (
    (holder-balance (default-to u0 (get token-amount (map-get? holder-token-balances { property-identifier: property-id, token-holder: holder-address }))))
    (current-pending (default-to u0 (get accumulated-unclaimed (map-get? pending-rental-yields { property-identifier: property-id, token-holder: holder-address }))))
    (new-yield-amount (* yield-per-share holder-balance))
    (updated-pending-total (+ current-pending new-yield-amount))
  )
    (if (> holder-balance u0)
      (map-set pending-rental-yields
        { property-identifier: property-id, token-holder: holder-address }
        { accumulated-unclaimed: updated-pending-total }
      )
      true
    )
    (ok true)
  )
)

(define-private (process-holder-distribution (holder-address principal) (property-id-result (response uint uint)))
  (match property-id-result
    property-id (let (
      (pending-info (map-get? pending-rental-yields { property-identifier: property-id, token-holder: holder-address }))
      (pending-amount (default-to u0 (get accumulated-unclaimed pending-info)))
    )
      (if (> pending-amount u0)
        (begin
          (map-set pending-rental-yields
            { property-identifier: property-id, token-holder: holder-address }
            { accumulated-unclaimed: u0 }
          )
          (ok property-id)
        )
        (ok property-id)
      )
    )
    error-code (err error-code)
  )
)

(define-private (validate-month (month uint))
  (and (>= month min-month) (<= month max-month))
)

(define-private (validate-year (year uint))
  (and (>= year min-year) (<= year max-year))
)

(define-private (validate-address (address principal))
  (not (is-eq address zero-address))
)

(define-private (validate-property-id-range (property-id uint))
  (and (> property-id u0) (<= property-id max-property-id))
)

(define-private (validate-property-exists (property-id uint))
  (is-some (map-get? property-registry { property-identifier: property-id }))
)

(define-private (validate-token-balance (balance uint) (property-id uint))
  (match (map-get? property-registry { property-identifier: property-id })
    property-data (<= balance (get issued-token-supply property-data))
    false
  )
)

;; Public administrative functions

(define-public (register-new-property (property-id uint) (total-token-supply uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-administrator)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (validate-property-id-range property-id) ERR-INVALID-PROPERTY-ID)
    (asserts! (> total-token-supply u0) ERR-INVALID-AMOUNT)
    (asserts! (is-none (map-get? property-registry { property-identifier: property-id })) ERR-PROPERTY-ALREADY-EXISTS)
    
    (map-set property-registry
      { property-identifier: property-id }
      {
        issued-token-supply: total-token-supply,
        current-monthly-rental: u0,
        last-distribution-height: u0,
        is-active: true
      }
    )
    
    (var-set registered-property-count (+ (var-get registered-property-count) u1))
    (ok true)
  )
)

(define-public (record-monthly-rental-income (property-id uint) (month uint) (year uint) (total-rental-income uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-administrator)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (validate-property-id-range property-id) ERR-INVALID-PROPERTY-ID)
    (asserts! (validate-month month) ERR-INVALID-MONTH)
    (asserts! (validate-year year) ERR-INVALID-YEAR)
    (asserts! (> total-rental-income u0) ERR-INVALID-AMOUNT)
    
    (let (
      (property-data (unwrap! (map-get? property-registry { property-identifier: property-id }) ERR-PROPERTY-NOT-FOUND))
      (token-supply (get issued-token-supply property-data))
      (income-per-token (if (> token-supply u0) (/ total-rental-income token-supply) u0))
    )
      (asserts! (get is-active property-data) ERR-PROPERTY-NOT-FOUND)
      
      (map-set rental-yield-records
        { property-identifier: property-id, distribution-month: month, distribution-year: year }
        {
          total-rental-amount: total-rental-income,
          rental-per-token-share: income-per-token,
          has-been-distributed: false,
          recorded-at-height: stacks-block-height
        }
      )
      
      (map-set property-registry
        { property-identifier: property-id }
        (merge property-data { current-monthly-rental: total-rental-income, last-distribution-height: stacks-block-height })
      )
      
      (ok true)
    )
  )
)

(define-public (update-holder-token-balance (property-id uint) (holder-address principal) (new-balance uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-administrator)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (validate-property-id-range property-id) ERR-INVALID-PROPERTY-ID)
    (asserts! (validate-property-exists property-id) ERR-PROPERTY-NOT-FOUND)
    (asserts! (validate-address holder-address) ERR-INVALID-ADDRESS)
    (asserts! (validate-token-balance new-balance property-id) ERR-INVALID-TOKEN-BALANCE)
    
    (map-set holder-token-balances
      { property-identifier: property-id, token-holder: holder-address }
      { token-amount: new-balance }
    )
    
    (ok true)
  )
)

(define-public (execute-batch-distribution (property-id uint) (recipient-list (list 100 principal)))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-administrator)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (validate-property-id-range property-id) ERR-INVALID-PROPERTY-ID)
    
    (let (
      (property-data (unwrap! (map-get? property-registry { property-identifier: property-id }) ERR-PROPERTY-NOT-FOUND))
      (estimated-gas-cost (* (len recipient-list) estimated-gas-per-holder))
    )
      (asserts! (< estimated-gas-cost (var-get auto-distribution-gas-limit)) ERR-INSUFFICIENT-GAS-BUDGET)
      
      (try! (fold process-holder-distribution recipient-list (ok property-id)))
      
      (ok true)
    )
  )
)

(define-public (adjust-gas-limit (new-limit uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-administrator)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> new-limit u0) ERR-INVALID-AMOUNT)
    (asserts! (<= new-limit max-gas-limit) ERR-INVALID-GAS-LIMIT)
    
    (var-set auto-distribution-gas-limit new-limit)
    (ok true)
  )
)

(define-public (transfer-contract-administration (new-administrator principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-administrator)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (validate-address new-administrator) ERR-INVALID-ADDRESS)
    
    (var-set contract-administrator new-administrator)
    (ok true)
  )
)

;; Public user functions

(define-public (synchronize-pending-yields (property-id uint))
  (begin
    (asserts! (validate-property-id-range property-id) ERR-INVALID-PROPERTY-ID)
    
    (let (
      (property-data (unwrap! (map-get? property-registry { property-identifier: property-id }) ERR-PROPERTY-NOT-FOUND))
      (holder-balance (default-to u0 (get token-amount (map-get? holder-token-balances { property-identifier: property-id, token-holder: tx-sender }))))
    )
      (asserts! (> holder-balance u0) ERR-INVALID-AMOUNT)
      (ok true)
    )
  )
)

(define-public (claim-rental-yield-for-period (property-id uint) (month uint) (year uint))
  (begin
    (asserts! (validate-property-id-range property-id) ERR-INVALID-PROPERTY-ID)
    (asserts! (validate-month month) ERR-INVALID-MONTH)
    (asserts! (validate-year year) ERR-INVALID-YEAR)
    
    (let (
      (yield-record (unwrap! (map-get? rental-yield-records { property-identifier: property-id, distribution-month: month, distribution-year: year }) ERR-NO-YIELD-AVAILABLE))
      (holder-balance (default-to u0 (get token-amount (map-get? holder-token-balances { property-identifier: property-id, token-holder: tx-sender }))))
      (claimable-amount (* (get rental-per-token-share yield-record) holder-balance))
      (claim-record-key { property-identifier: property-id, token-holder: tx-sender, distribution-month: month, distribution-year: year })
    )
      (asserts! (> holder-balance u0) ERR-INVALID-AMOUNT)
      (asserts! (> claimable-amount u0) ERR-NO-YIELD-AVAILABLE)
      (asserts! (is-none (map-get? claimed-rental-yields claim-record-key)) ERR-YIELD-ALREADY-CLAIMED)
      
      (map-set claimed-rental-yields
        claim-record-key
        {
          claimed-amount: claimable-amount,
          is-claimed: true,
          claimed-at-height: stacks-block-height
        }
      )
      
      (let (
        (current-pending (default-to u0 (get accumulated-unclaimed (map-get? pending-rental-yields { property-identifier: property-id, token-holder: tx-sender }))))
        (remaining-pending (if (>= current-pending claimable-amount) (- current-pending claimable-amount) u0))
      )
        (map-set pending-rental-yields
          { property-identifier: property-id, token-holder: tx-sender }
          { accumulated-unclaimed: remaining-pending }
        )
      )
      
      (ok claimable-amount)
    )
  )
)

(define-public (claim-all-accumulated-yield (property-id uint))
  (begin
    (asserts! (validate-property-id-range property-id) ERR-INVALID-PROPERTY-ID)
    
    (let (
      (property-data (unwrap! (map-get? property-registry { property-identifier: property-id }) ERR-PROPERTY-NOT-FOUND))
      (pending-info (map-get? pending-rental-yields { property-identifier: property-id, token-holder: tx-sender }))
      (total-pending (default-to u0 (get accumulated-unclaimed pending-info)))
    )
      (asserts! (> total-pending u0) ERR-NO-YIELD-AVAILABLE)
      
      (map-set pending-rental-yields
        { property-identifier: property-id, token-holder: tx-sender }
        { accumulated-unclaimed: u0 }
      )
      
      (ok total-pending)
    )
  )
)

;; Read-only query functions

(define-read-only (get-pending-yield-amount (property-id uint) (holder-address principal))
  (let (
    (pending-info (map-get? pending-rental-yields { property-identifier: property-id, token-holder: holder-address }))
  )
    (default-to u0 (get accumulated-unclaimed pending-info))
  )
)

(define-read-only (get-rental-record-for-period (property-id uint) (month uint) (year uint))
  (map-get? rental-yield-records { property-identifier: property-id, distribution-month: month, distribution-year: year })
)

(define-read-only (get-property-details (property-id uint))
  (map-get? property-registry { property-identifier: property-id })
)

(define-read-only (get-holder-token-amount (property-id uint) (holder-address principal))
  (default-to u0 (get token-amount (map-get? holder-token-balances { property-identifier: property-id, token-holder: holder-address })))
)

(define-read-only (check-yield-claim-status (property-id uint) (holder-address principal) (month uint) (year uint))
  (is-some (map-get? claimed-rental-yields { property-identifier: property-id, token-holder: holder-address, distribution-month: month, distribution-year: year }))
)

(define-read-only (get-current-administrator)
  (var-get contract-administrator)
)

(define-read-only (get-total-registered-properties)
  (var-get registered-property-count)
)

(define-read-only (get-current-gas-limit)
  (var-get auto-distribution-gas-limit)
)

(define-read-only (get-stablecoin-contract-address)
  (var-get stablecoin-token-contract)
)