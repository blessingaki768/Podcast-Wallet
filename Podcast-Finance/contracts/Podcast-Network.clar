;; Decentralized Podcast Monetization Platform Smart Contract
;; 
;; A blockchain-based platform that enables podcast creators to earn revenue through
;; tiered subscription models and programmatic advertising campaigns. The platform
;; handles subscription management, ad impression tracking, automated revenue
;; distribution, and comprehensive earnings analytics.

;; Error codes for transaction validation and access control
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-PODCAST-NOT-FOUND (err u101))
(define-constant ERR-SUBSCRIPTION-NOT-FOUND (err u102))
(define-constant ERR-INVALID-AMOUNT (err u103))
(define-constant ERR-ALREADY-SUBSCRIBED (err u104))
(define-constant ERR-INSUFFICIENT-BALANCE (err u105))
(define-constant ERR-INVALID-DURATION (err u106))
(define-constant ERR-SUBSCRIPTION-EXPIRED (err u107))
(define-constant ERR-AD-CAMPAIGN-NOT-FOUND (err u108))
(define-constant ERR-INVALID-PERCENTAGE (err u109))
(define-constant ERR-CAMPAIGN-ENDED (err u110))
(define-constant ERR-INVALID-TIER (err u111))
(define-constant ERR-INVALID-INPUT (err u112))
(define-constant ERR-EMPTY-STRING (err u113))

;; Platform configuration
(define-constant contract-owner tx-sender)
(define-constant platform-fee-percentage u5)

;; String length validation limits
(define-constant podcast-title-max-length u100)
(define-constant podcast-description-max-length u500)
(define-constant tier-name-max-length u50)
(define-constant tier-benefits-max-length u200)

;; Pricing boundaries in microSTX
(define-constant minimum-subscription-price u1000)
(define-constant maximum-subscription-price u1000000000)
(define-constant maximum-campaign-budget u1000000000000)

;; Time-based constraints in blocks
(define-constant minimum-subscription-duration u144)
(define-constant maximum-subscription-duration u525600)

;; Advertising limits
(define-constant maximum-impressions-per-recording u1000000)

;; Stores podcast metadata and aggregated statistics
(define-map podcast-registry
  { podcast-identifier: uint }
  {
    content-creator: principal,
    podcast-title: (string-ascii 100),
    podcast-description: (string-ascii 500),
    default-subscription-price: uint,
    total-subscribers: uint,
    cumulative-revenue: uint,
    creation-block-height: uint,
    is-currently-active: bool
  }
)

;; Defines subscription tier configurations for each podcast
(define-map tier-configurations
  { podcast-identifier: uint, tier-identifier: uint }
  {
    tier-display-name: (string-ascii 50),
    tier-subscription-price: uint,
    access-duration-in-blocks: uint,
    tier-benefits-description: (string-ascii 200)
  }
)

;; Tracks active user subscriptions with expiration data
(define-map user-subscriptions
  { subscriber-address: principal, podcast-identifier: uint }
  {
    subscribed-tier-id: uint,
    subscription-start-block: uint,
    subscription-expiry-block: uint,
    cumulative-payment-amount: uint,
    automatic-renewal-enabled: bool
  }
)

;; Manages advertising campaign details and budgets
(define-map advertising-campaigns
  { campaign-identifier: uint }
  {
    advertiser-address: principal,
    campaign-title: (string-ascii 100),
    targeted-podcast-id: (optional uint),
    allocated-total-budget: uint,
    consumed-budget-amount: uint,
    price-per-thousand-impressions: uint,
    campaign-start-block: uint,
    campaign-end-block: uint,
    is-campaign-active: bool
  }
)

;; Records advertising performance metrics per campaign per podcast
(define-map campaign-performance-metrics
  { campaign-identifier: uint, podcast-identifier: uint, metrics-block-height: uint }
  {
    recorded-impressions: uint,
    generated-revenue: uint
  }
)

;; Tracks creator revenue from all sources
(define-map creator-revenue-ledger
  { creator-address: principal }
  {
    subscription-based-revenue: uint,
    advertisement-based-revenue: uint,
    available-withdrawal-balance: uint,
    last-withdrawal-block-height: uint
  }
)

;; Auto-incrementing counters for unique identifiers
(define-data-var next-available-podcast-id uint u1)
(define-data-var next-available-campaign-id uint u1)

;; Returns the current blockchain height
(define-read-only (get-current-block-height)
  block-height
)

;; Verifies if a user has a valid, non-expired subscription to a podcast
(define-read-only (verify-active-subscription (user-address principal) (podcast-identifier uint))
  (match (map-get? user-subscriptions { subscriber-address: user-address, podcast-identifier: podcast-identifier })
    subscription-data (>= (get subscription-expiry-block subscription-data) block-height)
    false
  )
)

;; Computes the platform's share of a transaction amount
(define-private (compute-platform-fee (transaction-amount uint))
  (/ (* transaction-amount platform-fee-percentage) u100)
)

;; Validates that a string is non-empty and within the specified length limit
(define-private (validate-string-input (input-text (string-ascii 500)) (maximum-allowed-length uint))
  (and 
    (> (len input-text) u0)
    (<= (len input-text) maximum-allowed-length)
  )
)

;; Ensures price is within acceptable minimum and maximum bounds
(define-private (validate-price-range (price-amount uint))
  (and 
    (>= price-amount minimum-subscription-price)
    (<= price-amount maximum-subscription-price)
  )
)

;; Confirms duration falls within allowed block range
(define-private (validate-duration-range (duration-in-blocks uint))
  (and 
    (>= duration-in-blocks minimum-subscription-duration)
    (<= duration-in-blocks maximum-subscription-duration)
  )
)

;; Checks if a podcast exists and is currently active
(define-private (check-podcast-active-status (podcast-identifier uint))
  (match (map-get? podcast-registry { podcast-identifier: podcast-identifier })
    podcast-data (get is-currently-active podcast-data)
    false
  )
)

;; Validates that optional podcast targeting is valid
(define-private (validate-campaign-targeting (optional-podcast-target (optional uint)))
  (match optional-podcast-target
    targeted-podcast-id (and 
                          (> targeted-podcast-id u0)
                          (check-podcast-active-status targeted-podcast-id))
    true
  )
)

;; Registers a new podcast with initial metadata and default tier
(define-public (register-new-podcast 
  (podcast-title (string-ascii 100)) 
  (podcast-description (string-ascii 500)) 
  (initial-base-price uint))
  (let 
    (
      (new-podcast-id (var-get next-available-podcast-id))
    )
    (asserts! (validate-string-input podcast-title podcast-title-max-length) ERR-INVALID-INPUT)
    (asserts! (validate-string-input podcast-description podcast-description-max-length) ERR-INVALID-INPUT)
    (asserts! (validate-price-range initial-base-price) ERR-INVALID-AMOUNT)
    
    (map-set podcast-registry
      { podcast-identifier: new-podcast-id }
      {
        content-creator: tx-sender,
        podcast-title: podcast-title,
        podcast-description: podcast-description,
        default-subscription-price: initial-base-price,
        total-subscribers: u0,
        cumulative-revenue: u0,
        creation-block-height: block-height,
        is-currently-active: true
      }
    )
    
    (map-set tier-configurations
      { podcast-identifier: new-podcast-id, tier-identifier: u1 }
      {
        tier-display-name: "Basic",
        tier-subscription-price: initial-base-price,
        access-duration-in-blocks: u1440,
        tier-benefits-description: "Access to all episodes"
      }
    )
    
    (var-set next-available-podcast-id (+ new-podcast-id u1))
    (ok new-podcast-id)
  )
)

;; Creates a new subscription tier for an existing podcast
(define-public (create-new-subscription-tier 
  (podcast-identifier uint) 
  (tier-identifier uint) 
  (tier-name (string-ascii 50)) 
  (tier-price uint) 
  (tier-duration-blocks uint) 
  (tier-benefits (string-ascii 200)))
  (let
    (
      (podcast-data (unwrap! (map-get? podcast-registry { podcast-identifier: podcast-identifier }) ERR-PODCAST-NOT-FOUND))
    )
    (asserts! (is-eq (get content-creator podcast-data) tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> podcast-identifier u0) ERR-INVALID-INPUT)
    (asserts! (> tier-identifier u0) ERR-INVALID-INPUT)
    (asserts! (validate-string-input tier-name tier-name-max-length) ERR-INVALID-INPUT)
    (asserts! (validate-price-range tier-price) ERR-INVALID-AMOUNT)
    (asserts! (validate-duration-range tier-duration-blocks) ERR-INVALID-DURATION)
    (asserts! (validate-string-input tier-benefits tier-benefits-max-length) ERR-INVALID-INPUT)
    
    (map-set tier-configurations
      { podcast-identifier: podcast-identifier, tier-identifier: tier-identifier }
      {
        tier-display-name: tier-name,
        tier-subscription-price: tier-price,
        access-duration-in-blocks: tier-duration-blocks,
        tier-benefits-description: tier-benefits
      }
    )
    (ok true)
  )
)

;; Processes a new subscription purchase for a user
(define-public (purchase-podcast-subscription (podcast-identifier uint) (tier-identifier uint))
  (let
    (
      (podcast-data (unwrap! (map-get? podcast-registry { podcast-identifier: podcast-identifier }) ERR-PODCAST-NOT-FOUND))
      (tier-data (unwrap! (map-get? tier-configurations { podcast-identifier: podcast-identifier, tier-identifier: tier-identifier }) ERR-INVALID-TIER))
      (total-subscription-price (get tier-subscription-price tier-data))
      (subscription-duration (get access-duration-in-blocks tier-data))
      (calculated-platform-fee (compute-platform-fee total-subscription-price))
      (creator-net-payment (- total-subscription-price calculated-platform-fee))
      (existing-subscription (map-get? user-subscriptions { subscriber-address: tx-sender, podcast-identifier: podcast-identifier }))
    )
    (asserts! (> podcast-identifier u0) ERR-INVALID-INPUT)
    (asserts! (> tier-identifier u0) ERR-INVALID-INPUT)
    (asserts! (get is-currently-active podcast-data) ERR-PODCAST-NOT-FOUND)
    (asserts! (is-none existing-subscription) ERR-ALREADY-SUBSCRIBED)
    (asserts! (> total-subscription-price u0) ERR-INVALID-AMOUNT)
    
    (try! (stx-transfer? total-subscription-price tx-sender (get content-creator podcast-data)))
    
    (map-set user-subscriptions
      { subscriber-address: tx-sender, podcast-identifier: podcast-identifier }
      {
        subscribed-tier-id: tier-identifier,
        subscription-start-block: block-height,
        subscription-expiry-block: (+ block-height subscription-duration),
        cumulative-payment-amount: total-subscription-price,
        automatic-renewal-enabled: false
      }
    )
    
    (map-set podcast-registry
      { podcast-identifier: podcast-identifier }
      (merge podcast-data {
        total-subscribers: (+ (get total-subscribers podcast-data) u1),
        cumulative-revenue: (+ (get cumulative-revenue podcast-data) total-subscription-price)
      })
    )
    
    (match (map-get? creator-revenue-ledger { creator-address: (get content-creator podcast-data) })
      existing-earnings (map-set creator-revenue-ledger
        { creator-address: (get content-creator podcast-data) }
        (merge existing-earnings {
          subscription-based-revenue: (+ (get subscription-based-revenue existing-earnings) creator-net-payment),
          available-withdrawal-balance: (+ (get available-withdrawal-balance existing-earnings) creator-net-payment)
        })
      )
      (map-set creator-revenue-ledger
        { creator-address: (get content-creator podcast-data) }
        {
          subscription-based-revenue: creator-net-payment,
          advertisement-based-revenue: u0,
          available-withdrawal-balance: creator-net-payment,
          last-withdrawal-block-height: u0
        }
      )
    )
    
    (ok true)
  )
)

;; Extends an existing subscription for an additional period
(define-public (extend-podcast-subscription (podcast-identifier uint))
  (let
    (
      (subscription-data (unwrap! (map-get? user-subscriptions { subscriber-address: tx-sender, podcast-identifier: podcast-identifier }) ERR-SUBSCRIPTION-NOT-FOUND))
      (tier-data (unwrap! (map-get? tier-configurations { podcast-identifier: podcast-identifier, tier-identifier: (get subscribed-tier-id subscription-data) }) ERR-INVALID-TIER))
      (podcast-data (unwrap! (map-get? podcast-registry { podcast-identifier: podcast-identifier }) ERR-PODCAST-NOT-FOUND))
      (renewal-payment-amount (get tier-subscription-price tier-data))
      (additional-duration-blocks (get access-duration-in-blocks tier-data))
      (calculated-platform-fee (compute-platform-fee renewal-payment-amount))
      (creator-net-payment (- renewal-payment-amount calculated-platform-fee))
    )
    (asserts! (> podcast-identifier u0) ERR-INVALID-INPUT)
    
    (try! (stx-transfer? renewal-payment-amount tx-sender (get content-creator podcast-data)))
    
    (map-set user-subscriptions
      { subscriber-address: tx-sender, podcast-identifier: podcast-identifier }
      (merge subscription-data {
        subscription-expiry-block: (+ (get subscription-expiry-block subscription-data) additional-duration-blocks),
        cumulative-payment-amount: (+ (get cumulative-payment-amount subscription-data) renewal-payment-amount)
      })
    )
    
    (match (map-get? creator-revenue-ledger { creator-address: (get content-creator podcast-data) })
      existing-earnings (map-set creator-revenue-ledger
        { creator-address: (get content-creator podcast-data) }
        (merge existing-earnings {
          subscription-based-revenue: (+ (get subscription-based-revenue existing-earnings) creator-net-payment),
          available-withdrawal-balance: (+ (get available-withdrawal-balance existing-earnings) creator-net-payment)
        })
      )
      false
    )
    
    (ok true)
  )
)

;; Launches a new advertising campaign with budget allocation
(define-public (launch-advertising-campaign 
  (campaign-title (string-ascii 100)) 
  (optional-podcast-target (optional uint)) 
  (total-budget uint) 
  (cost-per-mille uint) 
  (campaign-duration-blocks uint))
  (let
    (
      (new-campaign-id (var-get next-available-campaign-id))
    )
    (asserts! (validate-string-input campaign-title podcast-title-max-length) ERR-INVALID-INPUT)
    (asserts! (and (>= total-budget minimum-subscription-price) (<= total-budget maximum-campaign-budget)) ERR-INVALID-AMOUNT)
    (asserts! (> cost-per-mille u0) ERR-INVALID-AMOUNT)
    (asserts! (validate-duration-range campaign-duration-blocks) ERR-INVALID-DURATION)
    (asserts! (validate-campaign-targeting optional-podcast-target) ERR-PODCAST-NOT-FOUND)
    
    (map-set advertising-campaigns
      { campaign-identifier: new-campaign-id }
      {
        advertiser-address: tx-sender,
        campaign-title: campaign-title,
        targeted-podcast-id: optional-podcast-target,
        allocated-total-budget: total-budget,
        consumed-budget-amount: u0,
        price-per-thousand-impressions: cost-per-mille,
        campaign-start-block: block-height,
        campaign-end-block: (+ block-height campaign-duration-blocks),
        is-campaign-active: true
      }
    )
    
    (try! (stx-transfer? total-budget tx-sender (as-contract tx-sender)))
    
    (var-set next-available-campaign-id (+ new-campaign-id u1))
    (ok new-campaign-id)
  )
)

;; Logs ad impressions and distributes revenue to podcast creator
(define-public (log-advertisement-impressions 
  (campaign-identifier uint) 
  (podcast-identifier uint) 
  (number-of-impressions uint))
  (let
    (
      (campaign-data (unwrap! (map-get? advertising-campaigns { campaign-identifier: campaign-identifier }) ERR-AD-CAMPAIGN-NOT-FOUND))
      (podcast-data (unwrap! (map-get? podcast-registry { podcast-identifier: podcast-identifier }) ERR-PODCAST-NOT-FOUND))
      (validated-impression-count number-of-impressions)
      (revenue-per-single-impression (/ (get price-per-thousand-impressions campaign-data) u1000))
      (total-impression-revenue (* validated-impression-count revenue-per-single-impression))
      (calculated-platform-fee (compute-platform-fee total-impression-revenue))
      (creator-net-payment (- total-impression-revenue calculated-platform-fee))
      (updated-budget-spent (+ (get consumed-budget-amount campaign-data) total-impression-revenue))
      (current-block-height block-height)
    )
    (asserts! (> campaign-identifier u0) ERR-INVALID-INPUT)
    (asserts! (> podcast-identifier u0) ERR-INVALID-INPUT)
    (asserts! (and (> validated-impression-count u0) (<= validated-impression-count maximum-impressions-per-recording)) ERR-INVALID-AMOUNT)
    (asserts! (is-eq tx-sender (get content-creator podcast-data)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (get is-campaign-active campaign-data) ERR-CAMPAIGN-ENDED)
    (asserts! (>= (get campaign-end-block campaign-data) current-block-height) ERR-CAMPAIGN-ENDED)
    (asserts! (<= updated-budget-spent (get allocated-total-budget campaign-data)) ERR-INSUFFICIENT-BALANCE)
    
    (match (get targeted-podcast-id campaign-data)
      specific-target-id (asserts! (is-eq specific-target-id podcast-identifier) ERR-UNAUTHORIZED-ACCESS)
      true
    )
    
    (map-set advertising-campaigns
      { campaign-identifier: campaign-identifier }
      (merge campaign-data { consumed-budget-amount: updated-budget-spent })
    )
    
    (match (map-get? campaign-performance-metrics { campaign-identifier: campaign-identifier, podcast-identifier: podcast-identifier, metrics-block-height: current-block-height })
      existing-metrics (map-set campaign-performance-metrics
        { campaign-identifier: campaign-identifier, podcast-identifier: podcast-identifier, metrics-block-height: current-block-height }
        {
          recorded-impressions: (+ (get recorded-impressions existing-metrics) validated-impression-count),
          generated-revenue: (+ (get generated-revenue existing-metrics) total-impression-revenue)
        }
      )
      (map-set campaign-performance-metrics
        { campaign-identifier: campaign-identifier, podcast-identifier: podcast-identifier, metrics-block-height: current-block-height }
        {
          recorded-impressions: validated-impression-count,
          generated-revenue: total-impression-revenue
        }
      )
    )
    
    (try! (as-contract (stx-transfer? creator-net-payment tx-sender (get content-creator podcast-data))))
    
    (match (map-get? creator-revenue-ledger { creator-address: (get content-creator podcast-data) })
      existing-earnings (map-set creator-revenue-ledger
        { creator-address: (get content-creator podcast-data) }
        (merge existing-earnings {
          advertisement-based-revenue: (+ (get advertisement-based-revenue existing-earnings) creator-net-payment),
          available-withdrawal-balance: (+ (get available-withdrawal-balance existing-earnings) creator-net-payment)
        })
      )
      (map-set creator-revenue-ledger
        { creator-address: (get content-creator podcast-data) }
        {
          subscription-based-revenue: u0,
          advertisement-based-revenue: creator-net-payment,
          available-withdrawal-balance: creator-net-payment,
          last-withdrawal-block-height: u0
        }
      )
    )
    
    (ok total-impression-revenue)
  )
)

;; Allows creators to withdraw their accumulated earnings
(define-public (process-earnings-withdrawal)
  (let
    (
      (earnings-data (unwrap! (map-get? creator-revenue-ledger { creator-address: tx-sender }) ERR-UNAUTHORIZED-ACCESS))
      (withdrawal-amount (get available-withdrawal-balance earnings-data))
    )
    (asserts! (> withdrawal-amount u0) ERR-INVALID-AMOUNT)
    
    (try! (as-contract (stx-transfer? withdrawal-amount tx-sender tx-sender)))
    
    (map-set creator-revenue-ledger
      { creator-address: tx-sender }
      (merge earnings-data {
        available-withdrawal-balance: u0,
        last-withdrawal-block-height: block-height
      })
    )
    
    (ok withdrawal-amount)
  )
)

;; Retrieves complete podcast information by identifier
(define-read-only (fetch-podcast-details (podcast-identifier uint))
  (map-get? podcast-registry { podcast-identifier: podcast-identifier })
)

;; Retrieves subscription details for a specific user and podcast
(define-read-only (fetch-user-subscription (user-address principal) (podcast-identifier uint))
  (map-get? user-subscriptions { subscriber-address: user-address, podcast-identifier: podcast-identifier })
)

;; Retrieves tier configuration details
(define-read-only (fetch-tier-configuration (podcast-identifier uint) (tier-identifier uint))
  (map-get? tier-configurations { podcast-identifier: podcast-identifier, tier-identifier: tier-identifier })
)

;; Retrieves advertising campaign information
(define-read-only (fetch-campaign-details (campaign-identifier uint))
  (map-get? advertising-campaigns { campaign-identifier: campaign-identifier })
)

;; Retrieves creator earnings summary
(define-read-only (fetch-creator-earnings (creator-address principal))
  (map-get? creator-revenue-ledger { creator-address: creator-address })
)

;; Retrieves ad performance metrics for specific campaign and podcast
(define-read-only (fetch-campaign-performance 
  (campaign-identifier uint) 
  (podcast-identifier uint) 
  (metrics-block-height uint))
  (map-get? campaign-performance-metrics { campaign-identifier: campaign-identifier, podcast-identifier: podcast-identifier, metrics-block-height: metrics-block-height })
)

;; Returns detailed subscription status including access rights and expiration
(define-read-only (get-subscription-access-status (user-address principal) (podcast-identifier uint))
  (match (map-get? user-subscriptions { subscriber-address: user-address, podcast-identifier: podcast-identifier })
    subscription-data
      {
        has-access: (>= (get subscription-expiry-block subscription-data) block-height),
        tier-id: (get subscribed-tier-id subscription-data),
        expires-at: (get subscription-expiry-block subscription-data)
      }
    {
      has-access: false,
      tier-id: u0,
      expires-at: u0
    }
  )
)