;; Carbon Footprint Offsetting Subscription Contract
;; A decentralized subscription service for carbon offset credits

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-insufficient-balance (err u103))
(define-constant err-subscription-expired (err u104))
(define-constant err-invalid-amount (err u105))
(define-constant err-unauthorized (err u106))
(define-constant err-invalid-tier (err u107))
(define-constant err-already-active (err u108))

;; Subscription tiers (monthly cost in micro-STX)
(define-constant tier-basic u1000000) ;; 1 STX
(define-constant tier-standard u2500000) ;; 2.5 STX
(define-constant tier-premium u5000000) ;; 5 STX

;; Data Variables
(define-data-var total-offset-tons uint u0)
(define-data-var total-subscribers uint u0)
(define-data-var treasury-balance uint u0)
(define-data-var offset-price-per-ton uint u100000) ;; 0.1 STX per ton

;; Data Maps
(define-map subscriptions
  principal
  {
    tier: (string-ascii 20),
    cost: uint,
    start-block: uint,
    expiry-block: uint,
    total-offset: uint,
    auto-renew: bool,
    active: bool
  }
)

(define-map offset-transactions
  {subscriber: principal, tx-id: uint}
  {
    amount-tons: uint,
    timestamp: uint,
    cost: uint
  }
)

(define-map user-transaction-count principal uint)

(define-map offset-providers
  principal
  {
    name: (string-ascii 50),
    total-supplied: uint,
    verified: bool,
    active: bool
  }
)

;; Read-only functions
(define-read-only (get-subscription (user principal))
  (map-get? subscriptions user)
)

(define-read-only (get-total-offset)
  (var-get total-offset-tons)
)

(define-read-only (get-total-subscribers)
  (var-get total-subscribers)
)

(define-read-only (get-treasury-balance)
  (var-get treasury-balance)
)

(define-read-only (get-offset-price)
  (var-get offset-price-per-ton)
)

(define-read-only (is-subscription-active (user principal))
  (match (map-get? subscriptions user)
    sub (and (get active sub) (> (get expiry-block sub) block-height))
    false
  )
)

(define-read-only (get-user-offset-history (user principal) (tx-id uint))
  (map-get? offset-transactions {subscriber: user, tx-id: tx-id})
)

(define-read-only (get-user-tx-count (user principal))
  (default-to u0 (map-get? user-transaction-count user))
)

(define-read-only (get-provider (provider principal))
  (map-get? offset-providers provider)
)

(define-read-only (calculate-subscription-cost (tier-name (string-ascii 20)))
  (if (is-eq tier-name "basic")
    (ok tier-basic)
    (if (is-eq tier-name "standard")
      (ok tier-standard)
      (if (is-eq tier-name "premium")
        (ok tier-premium)
        err-invalid-tier
      )
    )
  )
)

;; Private functions
(define-private (increment-tx-count (user principal))
  (let ((current-count (get-user-tx-count user)))
    (map-set user-transaction-count user (+ current-count u1))
    (+ current-count u1)
  )
)

;; Public functions
(define-public (subscribe (tier-name (string-ascii 20)))
  (let (
    (user tx-sender)
    (cost (unwrap! (calculate-subscription-cost tier-name) err-invalid-tier))
    (existing-sub (map-get? subscriptions user))
  )
    (asserts! (is-none existing-sub) err-already-exists)
    (try! (stx-transfer? cost user (as-contract tx-sender)))
    (map-set subscriptions user {
      tier: tier-name,
      cost: cost,
      start-block: block-height,
      expiry-block: (+ block-height u4320), ;; ~30 days
      total-offset: u0,
      auto-renew: false,
      active: true
    })
    (var-set treasury-balance (+ (var-get treasury-balance) cost))
    (var-set total-subscribers (+ (var-get total-subscribers) u1))
    (ok true)
  )
)

(define-public (renew-subscription)
  (let (
    (user tx-sender)
    (sub (unwrap! (map-get? subscriptions user) err-not-found))
    (cost (get cost sub))
  )
    (try! (stx-transfer? cost user (as-contract tx-sender)))
    (map-set subscriptions user (merge sub {
      expiry-block: (+ block-height u4320),
      active: true
    }))
    (var-set treasury-balance (+ (var-get treasury-balance) cost))
    (ok true)
  )
)

(define-public (cancel-subscription)
  (let (
    (user tx-sender)
    (sub (unwrap! (map-get? subscriptions user) err-not-found))
  )
    (map-set subscriptions user (merge sub {active: false, auto-renew: false}))
    (var-set total-subscribers (- (var-get total-subscribers) u1))
    (ok true)
  )
)

(define-public (toggle-auto-renew)
  (let (
    (user tx-sender)
    (sub (unwrap! (map-get? subscriptions user) err-not-found))
  )
    (map-set subscriptions user (merge sub {auto-renew: (not (get auto-renew sub))}))
    (ok true)
  )
)

(define-public (purchase-offset (tons uint))
  (let (
    (user tx-sender)
    (sub (unwrap! (map-get? subscriptions user) err-not-found))
    (price (var-get offset-price-per-ton))
    (total-cost (* tons price))
    (tx-id (increment-tx-count user))
  )
    (asserts! (> tons u0) err-invalid-amount)
    (asserts! (is-subscription-active user) err-subscription-expired)
    (try! (stx-transfer? total-cost user (as-contract tx-sender)))
    (map-set offset-transactions {subscriber: user, tx-id: tx-id} {
      amount-tons: tons,
      timestamp: block-height,
      cost: total-cost
    })
    (map-set subscriptions user (merge sub {
      total-offset: (+ (get total-offset sub) tons)
    }))
    (var-set total-offset-tons (+ (var-get total-offset-tons) tons))
    (var-set treasury-balance (+ (var-get treasury-balance) total-cost))
    (ok tx-id)
  )
)

(define-public (upgrade-subscription (new-tier (string-ascii 20)))
  (let (
    (user tx-sender)
    (sub (unwrap! (map-get? subscriptions user) err-not-found))
    (new-cost (unwrap! (calculate-subscription-cost new-tier) err-invalid-tier))
    (old-cost (get cost sub))
    (cost-diff (if (> new-cost old-cost) (- new-cost old-cost) u0))
  )
    (asserts! (> new-cost old-cost) err-invalid-amount)
    (if (> cost-diff u0)
      (try! (stx-transfer? cost-diff user (as-contract tx-sender)))
      true
    )
    (map-set subscriptions user (merge sub {tier: new-tier, cost: new-cost}))
    (var-set treasury-balance (+ (var-get treasury-balance) cost-diff))
    (ok true)
  )
)

;; Admin functions
(define-public (register-provider (provider principal) (name (string-ascii 50)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set offset-providers provider {
      name: name,
      total-supplied: u0,
      verified: true,
      active: true
    })
    (ok true)
  )
)

(define-public (update-offset-price (new-price uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-price u0) err-invalid-amount)
    (var-set offset-price-per-ton new-price)
    (ok true)
  )
)

(define-public (withdraw-treasury (amount uint) (recipient principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= amount (var-get treasury-balance)) err-insufficient-balance)
    (try! (as-contract (stx-transfer? amount tx-sender recipient)))
    (var-set treasury-balance (- (var-get treasury-balance) amount))
    (ok true)
  )
)

(define-public (deactivate-provider (provider principal))
  (let ((prov (unwrap! (map-get? offset-providers provider) err-not-found)))
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set offset-providers provider (merge prov {active: false}))
    (ok true)
  )
)

;; Initialize contract
(begin
  (var-set total-offset-tons u0)
  (var-set total-subscribers u0)
  (var-set treasury-balance u0)
)