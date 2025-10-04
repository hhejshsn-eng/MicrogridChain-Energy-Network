;; MicrogridChain Energy Network - Energy Generation Sharing Contract
;; Track renewable energy generation and facilitate peer-to-peer energy sharing within community

;; Import participant registry functions (conceptual - not actual import)
;; (use-trait participant-registry .microgrid-participant-registry)

;; Error constants
(define-constant ERR-UNAUTHORIZED u2000)
(define-constant ERR-NOT-REGISTERED u2001)
(define-constant ERR-INVALID-AMOUNT u2002)
(define-constant ERR-INSUFFICIENT-ENERGY u2003)
(define-constant ERR-TRANSACTION-NOT-FOUND u2004)
(define-constant ERR-INVALID-PRICE u2005)
(define-constant ERR-MARKET-CLOSED u2006)
(define-constant ERR-SELF-TRADE u2007)
(define-constant ERR-EXPIRED-LISTING u2008)
(define-constant ERR-INSUFFICIENT-PAYMENT u2009)
(define-constant ERR-INVALID-TIMESTAMP u2010)

;; Contract owner and settings
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ENERGY-UNIT-MULTIPLIER u1000) ;; 1000 = 1 kWh
(define-constant MAX-ENERGY-AMOUNT u1000000) ;; Maximum energy amount per transaction
(define-constant MIN-PRICE-PER-UNIT u1) ;; Minimum price per energy unit
(define-constant MAX-PRICE-PER-UNIT u1000) ;; Maximum price per energy unit

;; Energy source types
(define-constant SOURCE-SOLAR u1)
(define-constant SOURCE-WIND u2)
(define-constant SOURCE-HYDRO u3)
(define-constant SOURCE-BATTERY u4)
(define-constant SOURCE-GRID u5)

;; Transaction status
(define-constant TX-STATUS-PENDING u0)
(define-constant TX-STATUS-COMPLETED u1)
(define-constant TX-STATUS-CANCELLED u2)
(define-constant TX-STATUS-EXPIRED u3)

;; Market status
(define-constant MARKET-OPEN u1)
(define-constant MARKET-CLOSED u0)

;; Data structures
(define-map energy-generation
  { participant: principal, timestamp: uint }
  {
    amount: uint,
    source-type: uint,
    efficiency: uint,
    cost-basis: uint,
    carbon-offset: uint,
    weather-conditions: (string-ascii 64)
  }
)

(define-map energy-consumption
  { participant: principal, timestamp: uint }
  {
    amount: uint,
    consumption-type: uint,
    peak-load: uint,
    average-load: uint,
    demand-flexibility: uint
  }
)

(define-map energy-balances
  principal
  {
    total-generated: uint,
    total-consumed: uint,
    available-energy: uint,
    energy-credits: uint,
    last-updated: uint
  }
)

(define-map energy-listings
  uint ;; listing-id
  {
    seller: principal,
    amount: uint,
    price-per-unit: uint,
    energy-type: uint,
    created-at: uint,
    expires-at: uint,
    status: uint,
    quality-rating: uint
  }
)

(define-map energy-transactions
  uint ;; transaction-id
  {
    buyer: principal,
    seller: principal,
    amount: uint,
    total-price: uint,
    energy-type: uint,
    timestamp: uint,
    status: uint,
    settlement-block: uint
  }
)

(define-map daily-generation-stats
  { participant: principal, date: uint }
  {
    total-generated: uint,
    peak-generation: uint,
    generation-hours: uint,
    average-efficiency: uint,
    weather-score: uint
  }
)

(define-map market-prices
  { energy-type: uint, date: uint }
  {
    average-price: uint,
    peak-price: uint,
    low-price: uint,
    volume-traded: uint,
    price-volatility: uint
  }
)

;; Global state variables
(define-data-var next-listing-id uint u1)
(define-data-var next-transaction-id uint u1)
(define-data-var market-status uint MARKET-OPEN)
(define-data-var total-energy-traded uint u0)
(define-data-var market-fee-rate uint u25) ;; 2.5% fee (250 basis points)
(define-data-var emergency-mode bool false)

;; Helper functions
(define-read-only (get-energy-balance (participant principal))
  (default-to 
    { total-generated: u0, total-consumed: u0, available-energy: u0, energy-credits: u0, last-updated: u0 }
    (map-get? energy-balances participant)
  )
)

(define-read-only (get-energy-generation (participant principal) (timestamp uint))
  (map-get? energy-generation { participant: participant, timestamp: timestamp })
)

(define-read-only (get-energy-listing (listing-id uint))
  (map-get? energy-listings listing-id)
)

(define-read-only (get-energy-transaction (transaction-id uint))
  (map-get? energy-transactions transaction-id)
)

(define-read-only (get-daily-generation-stats (participant principal) (date uint))
  (map-get? daily-generation-stats { participant: participant, date: date })
)

(define-read-only (get-market-price (energy-type uint) (date uint))
  (map-get? market-prices { energy-type: energy-type, date: date })
)

(define-read-only (get-market-status)
  (var-get market-status)
)

(define-read-only (get-total-energy-traded)
  (var-get total-energy-traded)
)

(define-read-only (calculate-transaction-fee (amount uint))
  (/ (* amount (var-get market-fee-rate)) u10000)
)

(define-read-only (is-market-open)
  (is-eq (var-get market-status) MARKET-OPEN)
)

;; Validation functions
(define-private (is-valid-energy-source (source-type uint))
  (or (is-eq source-type SOURCE-SOLAR)
      (or (is-eq source-type SOURCE-WIND)
          (or (is-eq source-type SOURCE-HYDRO)
              (or (is-eq source-type SOURCE-BATTERY)
                  (is-eq source-type SOURCE-GRID)
              )
          )
      )
  )
)

(define-private (is-valid-amount (amount uint))
  (and (> amount u0) (<= amount MAX-ENERGY-AMOUNT))
)

(define-private (is-valid-price (price uint))
  (and (>= price MIN-PRICE-PER-UNIT) (<= price MAX-PRICE-PER-UNIT))
)

(define-private (is-listing-active (listing-data (optional {seller: principal, amount: uint, price-per-unit: uint, energy-type: uint, created-at: uint, expires-at: uint, status: uint, quality-rating: uint})))
  (match listing-data
    listing (and (is-eq (get status listing) TX-STATUS-PENDING)
                 (< stacks-block-height (get expires-at listing)))
    false
  )
)

;; Core energy generation functions
(define-public (record-energy-generation
  (amount uint)
  (source-type uint)
  (efficiency uint)
  (cost-basis uint)
  (weather-conditions (string-ascii 64))
)
  (let (
    (participant tx-sender)
    (timestamp stacks-block-height)
    (carbon-offset (calculate-carbon-offset amount source-type))
  )
    (asserts! (is-valid-amount amount) (err ERR-INVALID-AMOUNT))
    (asserts! (is-valid-energy-source source-type) (err ERR-INVALID-AMOUNT))
    (asserts! (<= efficiency u1000) (err ERR-INVALID-AMOUNT)) ;; Max 100% efficiency
    
    ;; Record the energy generation
    (map-set energy-generation { participant: participant, timestamp: timestamp }
      {
        amount: amount,
        source-type: source-type,
        efficiency: efficiency,
        cost-basis: cost-basis,
        carbon-offset: carbon-offset,
        weather-conditions: weather-conditions
      }
    )
    
    ;; Update participant's energy balance
    (update-energy-balance participant amount true true)
    
    ;; Update daily generation stats
    (update-daily-generation-stats participant amount efficiency)
    
    (ok true)
  )
)

(define-public (record-energy-consumption
  (amount uint)
  (consumption-type uint)
  (peak-load uint)
  (demand-flexibility uint)
)
  (let (
    (participant tx-sender)
    (timestamp stacks-block-height)
    (average-load (/ amount u24)) ;; Assuming 24-hour period
  )
    (asserts! (is-valid-amount amount) (err ERR-INVALID-AMOUNT))
    (asserts! (>= peak-load average-load) (err ERR-INVALID-AMOUNT))
    
    ;; Record the energy consumption
    (map-set energy-consumption { participant: participant, timestamp: timestamp }
      {
        amount: amount,
        consumption-type: consumption-type,
        peak-load: peak-load,
        average-load: average-load,
        demand-flexibility: demand-flexibility
      }
    )
    
    ;; Update participant's energy balance
    (update-energy-balance participant amount false true)
    
    (ok true)
  )
)

;; Energy marketplace functions
(define-public (create-energy-listing
  (amount uint)
  (price-per-unit uint)
  (energy-type uint)
  (duration-blocks uint)
  (quality-rating uint)
)
  (let (
    (seller tx-sender)
    (listing-id (var-get next-listing-id))
    (current-block stacks-block-height)
    (expires-at (+ current-block duration-blocks))
    (seller-balance (get-energy-balance seller))
  )
    (asserts! (is-market-open) (err ERR-MARKET-CLOSED))
    (asserts! (is-valid-amount amount) (err ERR-INVALID-AMOUNT))
    (asserts! (is-valid-price price-per-unit) (err ERR-INVALID-PRICE))
    (asserts! (is-valid-energy-source energy-type) (err ERR-INVALID-AMOUNT))
    (asserts! (>= (get available-energy seller-balance) amount) (err ERR-INSUFFICIENT-ENERGY))
    (asserts! (<= quality-rating u1000) (err ERR-INVALID-AMOUNT))
    
    ;; Create the listing
    (map-set energy-listings listing-id
      {
        seller: seller,
        amount: amount,
        price-per-unit: price-per-unit,
        energy-type: energy-type,
        created-at: current-block,
        expires-at: expires-at,
        status: TX-STATUS-PENDING,
        quality-rating: quality-rating
      }
    )
    
    ;; Reserve the energy amount
    (update-available-energy seller amount false)
    
    ;; Increment listing counter
    (var-set next-listing-id (+ listing-id u1))
    
    (ok listing-id)
  )
)

(define-public (purchase-energy
  (listing-id uint)
  (amount uint)
)
  (let (
    (buyer tx-sender)
    (listing-data (unwrap! (map-get? energy-listings listing-id) (err ERR-TRANSACTION-NOT-FOUND)))
    (seller (get seller listing-data))
    (total-price (* amount (get price-per-unit listing-data)))
    (transaction-fee (calculate-transaction-fee total-price))
    (transaction-id (var-get next-transaction-id))
  )
    (asserts! (is-market-open) (err ERR-MARKET-CLOSED))
    (asserts! (not (is-eq buyer seller)) (err ERR-SELF-TRADE))
    (asserts! (is-listing-active (some listing-data)) (err ERR-EXPIRED-LISTING))
    (asserts! (<= amount (get amount listing-data)) (err ERR-INVALID-AMOUNT))
    
    ;; Create the transaction record
    (map-set energy-transactions transaction-id
      {
        buyer: buyer,
        seller: seller,
        amount: amount,
        total-price: total-price,
        energy-type: (get energy-type listing-data),
        timestamp: stacks-block-height,
        status: TX-STATUS-COMPLETED,
        settlement-block: stacks-block-height
      }
    )
    
    ;; Transfer energy to buyer
    (update-available-energy buyer amount true)
    
    ;; Update listing (reduce amount or mark as completed)
    (let (
      (remaining-amount (- (get amount listing-data) amount))
    )
      (if (is-eq remaining-amount u0)
        (map-set energy-listings listing-id
          (merge listing-data { status: TX-STATUS-COMPLETED, amount: u0 })
        )
        (map-set energy-listings listing-id
          (merge listing-data { amount: remaining-amount })
        )
      )
    )
    
    ;; Update global trading statistics
    (var-set total-energy-traded (+ (var-get total-energy-traded) amount))
    (var-set next-transaction-id (+ transaction-id u1))
    
    ;; Update market pricing
    (update-market-pricing (get energy-type listing-data) (get price-per-unit listing-data) amount)
    
    (ok transaction-id)
  )
)

(define-public (cancel-energy-listing (listing-id uint))
  (let (
    (listing-data (unwrap! (map-get? energy-listings listing-id) (err ERR-TRANSACTION-NOT-FOUND)))
    (seller (get seller listing-data))
  )
    (asserts! (is-eq tx-sender seller) (err ERR-UNAUTHORIZED))
    (asserts! (is-eq (get status listing-data) TX-STATUS-PENDING) (err ERR-INVALID-AMOUNT))
    
    ;; Cancel the listing
    (map-set energy-listings listing-id
      (merge listing-data { status: TX-STATUS-CANCELLED })
    )
    
    ;; Return reserved energy to seller
    (update-available-energy seller (get amount listing-data) true)
    
    (ok true)
  )
)

;; Energy credit and reward functions
(define-public (issue-energy-credits
  (participant principal)
  (amount uint)
  (reason (string-ascii 128))
)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) (err ERR-UNAUTHORIZED))
    (asserts! (is-valid-amount amount) (err ERR-INVALID-AMOUNT))
    
    ;; Update participant's energy credits
    (let (
      (current-balance (get-energy-balance participant))
      (new-credits (+ (get energy-credits current-balance) amount))
    )
      (map-set energy-balances participant
        (merge current-balance { energy-credits: new-credits, last-updated: stacks-block-height })
      )
    )
    
    (ok true)
  )
)

;; Private helper functions
(define-private (update-energy-balance (participant principal) (amount uint) (is-generation bool) (update-timestamp bool))
  (let (
    (current-balance (get-energy-balance participant))
    (new-balance
      (if is-generation
        (merge current-balance 
          { 
            total-generated: (+ (get total-generated current-balance) amount),
            available-energy: (+ (get available-energy current-balance) amount),
            last-updated: (if update-timestamp stacks-block-height (get last-updated current-balance))
          }
        )
        (merge current-balance
          {
            total-consumed: (+ (get total-consumed current-balance) amount),
            available-energy: (if (>= (get available-energy current-balance) amount)
                                (- (get available-energy current-balance) amount)
                                u0),
            last-updated: (if update-timestamp stacks-block-height (get last-updated current-balance))
          }
        )
      )
    )
  )
    (map-set energy-balances participant new-balance)
    true
  )
)

(define-private (update-available-energy (participant principal) (amount uint) (add bool))
  (let (
    (current-balance (get-energy-balance participant))
    (current-available (get available-energy current-balance))
    (new-available
      (if add
        (+ current-available amount)
        (if (>= current-available amount) (- current-available amount) u0)
      )
    )
  )
    (map-set energy-balances participant
      (merge current-balance { available-energy: new-available, last-updated: stacks-block-height })
    )
    true
  )
)

(define-private (calculate-carbon-offset (amount uint) (source-type uint))
  (if (is-eq source-type SOURCE-SOLAR)
    (* amount u85) ;; 85g CO2 offset per kWh
    (if (is-eq source-type SOURCE-WIND)
      (* amount u92) ;; 92g CO2 offset per kWh
      (if (is-eq source-type SOURCE-HYDRO)
        (* amount u78) ;; 78g CO2 offset per kWh
        (* amount u0) ;; No offset for battery or grid
      )
    )
  )
)

(define-private (update-daily-generation-stats (participant principal) (amount uint) (efficiency uint))
  (let (
    (today (/ stacks-block-height u144)) ;; Approximate daily blocks
    (current-stats (get-daily-generation-stats participant today))
  )
    (match current-stats
      stats (map-set daily-generation-stats { participant: participant, date: today }
        {
          total-generated: (+ (get total-generated stats) amount),
          peak-generation: (if (> amount (get peak-generation stats)) amount (get peak-generation stats)),
          generation-hours: (+ (get generation-hours stats) u1),
          average-efficiency: (/ (+ (get average-efficiency stats) efficiency) u2),
          weather-score: (get weather-score stats) ;; Keep existing weather score
        }
      )
      ;; Create new daily stats
      (map-set daily-generation-stats { participant: participant, date: today }
        {
          total-generated: amount,
          peak-generation: amount,
          generation-hours: u1,
          average-efficiency: efficiency,
          weather-score: u500 ;; Default weather score
        }
      )
    )
    true
  )
)

(define-private (update-market-pricing (energy-type uint) (price uint) (volume uint))
  (let (
    (today (/ stacks-block-height u144))
    (current-prices (get-market-price energy-type today))
  )
    (match current-prices
      prices (map-set market-prices { energy-type: energy-type, date: today }
        {
          average-price: (/ (+ (* (get average-price prices) (get volume-traded prices)) (* price volume))
                           (+ (get volume-traded prices) volume)),
          peak-price: (if (> price (get peak-price prices)) price (get peak-price prices)),
          low-price: (if (< price (get low-price prices)) price (get low-price prices)),
          volume-traded: (+ (get volume-traded prices) volume),
          price-volatility: (get price-volatility prices) ;; Keep existing volatility
        }
      )
      ;; Create new market pricing
      (map-set market-prices { energy-type: energy-type, date: today }
        {
          average-price: price,
          peak-price: price,
          low-price: price,
          volume-traded: volume,
          price-volatility: u0
        }
      )
    )
    true
  )
)

;; Admin functions
(define-public (set-market-status (new-status uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) (err ERR-UNAUTHORIZED))
    (var-set market-status new-status)
    (ok true)
  )
)

(define-public (set-market-fee-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) (err ERR-UNAUTHORIZED))
    (asserts! (<= new-rate u1000) (err ERR-INVALID-AMOUNT)) ;; Max 10% fee
    (var-set market-fee-rate new-rate)
    (ok true)
  )
)

(define-public (toggle-emergency-mode)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) (err ERR-UNAUTHORIZED))
    (var-set emergency-mode (not (var-get emergency-mode)))
    (ok (var-get emergency-mode))
  )
)

;; title: energy-generation-sharing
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


