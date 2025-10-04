;; MicrogridChain Energy Network - Energy Community Rewards Contract
;; Token rewards for contributing renewable energy and participating in community energy sharing

;; Import SIP-010 fungible token trait
;; (impl-trait .sip010-ft-trait.sip010-ft-trait)

;; Error constants
(define-constant ERR-UNAUTHORIZED u4000)
(define-constant ERR-NOT-TOKEN-OWNER u4001)
(define-constant ERR-INSUFFICIENT-BALANCE u4002)
(define-constant ERR-TOKEN-ALREADY-EXISTS u4003)
(define-constant ERR-TOKEN-NOT-FOUND u4004)
(define-constant ERR-INVALID-AMOUNT u4005)
(define-constant ERR-REWARD-PERIOD-NOT-ENDED u4006)
(define-constant ERR-ALREADY-CLAIMED u4007)
(define-constant ERR-INVALID-MULTIPLIER u4008)
(define-constant ERR-GOVERNANCE-ACTIVE u4009)
(define-constant ERR-PROPOSAL-NOT-FOUND u4010)

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant TOKEN-NAME "MicrogridEnergy")
(define-constant TOKEN-SYMBOL "MGE")
(define-constant TOKEN-DECIMALS u6) ;; 6 decimal places
(define-constant TOKEN-MAX-SUPPLY u1000000000000) ;; 1 million tokens with 6 decimals

;; Reward multipliers (basis points, 10000 = 1x)
(define-constant SOLAR-GENERATION-MULTIPLIER u15000) ;; 1.5x for solar
(define-constant WIND-GENERATION-MULTIPLIER u14000) ;; 1.4x for wind
(define-constant HYDRO-GENERATION-MULTIPLIER u13000) ;; 1.3x for hydro
(define-constant BATTERY-STORAGE-MULTIPLIER u12000) ;; 1.2x for battery storage
(define-constant P2P-TRADING-MULTIPLIER u11000) ;; 1.1x for peer-to-peer trading
(define-constant GRID-STABILITY-MULTIPLIER u10500) ;; 1.05x for grid stability contribution

;; Reward periods and rates
(define-constant REWARD-PERIOD-BLOCKS u1008) ;; ~1 week in blocks
(define-constant BASE-REWARD-RATE u1000) ;; Base reward per kWh
(define-constant EARLY-ADOPTER-BONUS u5000) ;; 50% bonus for early adopters
(define-constant COMMUNITY-MILESTONE-BONUS u2500) ;; 25% bonus for community milestones

;; Governance constants
(define-constant PROPOSAL-DURATION u4032) ;; ~1 month in blocks
(define-constant VOTING-THRESHOLD u100000000) ;; Minimum tokens to create proposal (100 MGE)
(define-constant QUORUM-PERCENTAGE u30) ;; 30% participation required

;; Token data (SIP-010 implementation)
(define-fungible-token microgrid-energy-token TOKEN-MAX-SUPPLY)

;; Data structures
(define-map token-balances
  principal
  {
    balance: uint,
    locked-balance: uint,
    last-reward-claim: uint,
    total-earned: uint,
    participation-score: uint
  }
)

(define-map reward-calculations
  { participant: principal, period: uint }
  {
    energy-generated: uint,
    energy-shared: uint,
    stability-contribution: uint,
    trading-volume: uint,
    reward-multiplier: uint,
    base-rewards: uint,
    bonus-rewards: uint,
    total-rewards: uint,
    claimed: bool
  }
)

(define-map community-milestones
  uint ;; milestone-id
  {
    milestone-type: uint,
    target-value: uint,
    current-value: uint,
    reward-pool: uint,
    completion-block: uint,
    participants: (list 100 principal)
  }
)

(define-map governance-proposals
  uint ;; proposal-id
  {
    proposer: principal,
    title: (string-ascii 64),
    description: (string-ascii 256),
    proposal-type: uint,
    proposed-value: uint,
    votes-for: uint,
    votes-against: uint,
    creation-block: uint,
    expiry-block: uint,
    executed: bool,
    voters: (list 200 principal)
  }
)

(define-map participant-contributions
  principal
  {
    total-energy-generated: uint,
    total-energy-shared: uint,
    total-trading-volume: uint,
    grid-stability-events: uint,
    community-participation: uint,
    carbon-offset-generated: uint,
    efficiency-improvements: uint
  }
)

(define-map seasonal-campaigns
  uint ;; campaign-id
  {
    campaign-name: (string-ascii 32),
    start-block: uint,
    end-block: uint,
    bonus-multiplier: uint,
    target-metrics: uint,
    participants-enrolled: uint,
    reward-pool: uint,
    campaign-type: uint
  }
)

(define-map staking-pools
  uint ;; pool-id
  {
    pool-name: (string-ascii 32),
    total-staked: uint,
    reward-rate: uint, ;; Annual percentage yield in basis points
    lock-period: uint,
    participants: uint,
    pool-rewards: uint
  }
)

;; Global state variables
(define-data-var token-total-supply uint u0)
(define-data-var current-reward-period uint u1)
(define-data-var total-rewards-distributed uint u0)
(define-data-var next-milestone-id uint u1)
(define-data-var next-proposal-id uint u1)
(define-data-var next-campaign-id uint u1)
(define-data-var next-pool-id uint u1)
(define-data-var governance-active bool true)
(define-data-var early-adopter-period-end uint u1008000) ;; End of early adopter period

;; Token implementation functions (SIP-010)
(define-read-only (get-name)
  (ok TOKEN-NAME)
)

(define-read-only (get-symbol)
  (ok TOKEN-SYMBOL)
)

(define-read-only (get-decimals)
  (ok TOKEN-DECIMALS)
)

(define-read-only (get-balance (who principal))
  (let (
    (balance-data (get-token-balance who))
  )
    (ok (get balance balance-data))
  )
)

(define-read-only (get-total-supply)
  (ok (var-get token-total-supply))
)

(define-read-only (get-token-uri)
  (ok (some "https://microgridchain.org/token-metadata"))
)

;; Helper functions
(define-read-only (get-token-balance (participant principal))
  (default-to 
    {
      balance: u0,
      locked-balance: u0,
      last-reward-claim: u0,
      total-earned: u0,
      participation-score: u0
    }
    (map-get? token-balances participant)
  )
)

(define-read-only (get-reward-calculation (participant principal) (period uint))
  (map-get? reward-calculations { participant: participant, period: period })
)

(define-read-only (get-community-milestone (milestone-id uint))
  (map-get? community-milestones milestone-id)
)

(define-read-only (get-governance-proposal (proposal-id uint))
  (map-get? governance-proposals proposal-id)
)

(define-read-only (get-participant-contributions (participant principal))
  (default-to
    {
      total-energy-generated: u0,
      total-energy-shared: u0,
      total-trading-volume: u0,
      grid-stability-events: u0,
      community-participation: u0,
      carbon-offset-generated: u0,
      efficiency-improvements: u0
    }
    (map-get? participant-contributions participant)
  )
)

(define-read-only (calculate-rewards-for-period
  (participant principal)
  (energy-generated uint)
  (energy-shared uint)
  (stability-contribution uint)
  (trading-volume uint)
  (generation-type uint)
)
  (let (
    ;; Calculate base rewards
    (generation-rewards (* energy-generated BASE-REWARD-RATE))
    (sharing-rewards (* energy-shared (/ BASE-REWARD-RATE u2)))
    (stability-rewards (* stability-contribution (/ BASE-REWARD-RATE u4)))
    (trading-rewards (* trading-volume (/ BASE-REWARD-RATE u10)))
    (base-total (+ generation-rewards (+ sharing-rewards (+ stability-rewards trading-rewards))))
    
    ;; Apply generation type multiplier
    (generation-multiplier (get-generation-multiplier generation-type))
    (multiplied-rewards (/ (* base-total generation-multiplier) u10000))
    
    ;; Apply early adopter bonus if applicable
    (early-bonus (if (< stacks-block-height (var-get early-adopter-period-end))
                   (/ (* multiplied-rewards EARLY-ADOPTER-BONUS) u10000)
                   u0))
    
    ;; Calculate final rewards
    (total-rewards (+ multiplied-rewards early-bonus))
  )
    {
      base-rewards: base-total,
      generation-multiplier: generation-multiplier,
      multiplied-rewards: multiplied-rewards,
      early-bonus: early-bonus,
      total-rewards: total-rewards
    }
  )
)

;; Core reward functions
(define-public (mint-initial-supply (recipient principal) (amount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) (err ERR-UNAUTHORIZED))
    (asserts! (> amount u0) (err ERR-INVALID-AMOUNT))
    (asserts! (<= (+ (var-get token-total-supply) amount) TOKEN-MAX-SUPPLY) (err ERR-INVALID-AMOUNT))
    
    ;; Mint tokens
    (try! (ft-mint? microgrid-energy-token amount recipient))
    
    ;; Update total supply
    (var-set token-total-supply (+ (var-get token-total-supply) amount))
    
    ;; Update recipient balance
    (let (
      (current-balance (get-token-balance recipient))
    )
      (map-set token-balances recipient
        (merge current-balance { balance: (+ (get balance current-balance) amount) })
      )
    )
    
    (ok true)
  )
)

(define-public (record-energy-contribution
  (participant principal)
  (energy-generated uint)
  (energy-shared uint)
  (stability-contribution uint)
  (trading-volume uint)
  (generation-type uint)
  (carbon-offset uint)
)
  (let (
    (current-period (var-get current-reward-period))
    (contributions (get-participant-contributions participant))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) (err ERR-UNAUTHORIZED))
    
    ;; Update participant contributions
    (map-set participant-contributions participant
      {
        total-energy-generated: (+ (get total-energy-generated contributions) energy-generated),
        total-energy-shared: (+ (get total-energy-shared contributions) energy-shared),
        total-trading-volume: (+ (get total-trading-volume contributions) trading-volume),
        grid-stability-events: (+ (get grid-stability-events contributions) stability-contribution),
        community-participation: (+ (get community-participation contributions) u1),
        carbon-offset-generated: (+ (get carbon-offset-generated contributions) carbon-offset),
        efficiency-improvements: (get efficiency-improvements contributions)
      }
    )
    
    ;; Calculate rewards for this contribution
    (let (
      (reward-calc (calculate-rewards-for-period participant energy-generated energy-shared 
                                                stability-contribution trading-volume generation-type))
      (total-rewards (get total-rewards reward-calc))
      (generation-multiplier (get generation-multiplier generation-type))
    )
      ;; Record reward calculation
      (map-set reward-calculations { participant: participant, period: current-period }
        {
          energy-generated: energy-generated,
          energy-shared: energy-shared,
          stability-contribution: stability-contribution,
          trading-volume: trading-volume,
          reward-multiplier: generation-multiplier,
          base-rewards: (get base-rewards reward-calc),
          bonus-rewards: (get early-bonus reward-calc),
          total-rewards: total-rewards,
          claimed: false
        }
      )
    )
    
    (ok true)
  )
)

(define-public (claim-period-rewards (period uint))
  (let (
    (participant tx-sender)
    (reward-data (unwrap! (map-get? reward-calculations { participant: participant, period: period })
                          (err ERR-TOKEN-NOT-FOUND)))
  )
    (asserts! (not (get claimed reward-data)) (err ERR-ALREADY-CLAIMED))
    (asserts! (< period (var-get current-reward-period)) (err ERR-REWARD-PERIOD-NOT-ENDED))
    
    (let (
      (rewards-amount (get total-rewards reward-data))
      (current-balance (get-token-balance participant))
    )
      ;; Mint reward tokens
      (try! (ft-mint? microgrid-energy-token rewards-amount participant))
      
      ;; Update participant balance and tracking
      (map-set token-balances participant
        (merge current-balance 
          {
            balance: (+ (get balance current-balance) rewards-amount),
            last-reward-claim: stacks-block-height,
            total-earned: (+ (get total-earned current-balance) rewards-amount)
          }
        )
      )
      
      ;; Mark reward as claimed
      (map-set reward-calculations { participant: participant, period: period }
        (merge reward-data { claimed: true })
      )
      
      ;; Update global statistics
      (var-set token-total-supply (+ (var-get token-total-supply) rewards-amount))
      (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) rewards-amount))
      
      (ok rewards-amount)
    )
  )
)

(define-public (transfer (amount uint) (sender principal) (recipient principal) (memo (optional (buff 34))))
  (let (
    (sender-balance (get-token-balance sender))
    (recipient-balance (get-token-balance recipient))
  )
    (asserts! (is-eq tx-sender sender) (err ERR-UNAUTHORIZED))
    (asserts! (> amount u0) (err ERR-INVALID-AMOUNT))
    (asserts! (>= (get balance sender-balance) amount) (err ERR-INSUFFICIENT-BALANCE))
    
    ;; Transfer tokens using SIP-010
    (try! (ft-transfer? microgrid-energy-token amount sender recipient))
    
    ;; Update balances
    (map-set token-balances sender
      (merge sender-balance { balance: (- (get balance sender-balance) amount) })
    )
    (map-set token-balances recipient
      (merge recipient-balance { balance: (+ (get balance recipient-balance) amount) })
    )
    
    (match memo to-print (print to-print) 0x)
    (ok true)
  )
)

;; Community milestone functions
(define-public (create-community-milestone
  (milestone-type uint)
  (target-value uint)
  (reward-pool uint)
)
  (let (
    (milestone-id (var-get next-milestone-id))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) (err ERR-UNAUTHORIZED))
    (asserts! (> target-value u0) (err ERR-INVALID-AMOUNT))
    (asserts! (> reward-pool u0) (err ERR-INVALID-AMOUNT))
    
    ;; Create the milestone
    (map-set community-milestones milestone-id
      {
        milestone-type: milestone-type,
        target-value: target-value,
        current-value: u0,
        reward-pool: reward-pool,
        completion-block: u0,
        participants: (list)
      }
    )
    
    (var-set next-milestone-id (+ milestone-id u1))
    (ok milestone-id)
  )
)

;; Governance functions
(define-public (create-governance-proposal
  (title (string-ascii 64))
  (description (string-ascii 256))
  (proposal-type uint)
  (proposed-value uint)
)
  (let (
    (proposer tx-sender)
    (proposer-balance (get-token-balance proposer))
    (proposal-id (var-get next-proposal-id))
  )
    (asserts! (var-get governance-active) (err ERR-GOVERNANCE-ACTIVE))
    (asserts! (>= (get balance proposer-balance) VOTING-THRESHOLD) (err ERR-INSUFFICIENT-BALANCE))
    
    ;; Create the proposal
    (map-set governance-proposals proposal-id
      {
        proposer: proposer,
        title: title,
        description: description,
        proposal-type: proposal-type,
        proposed-value: proposed-value,
        votes-for: u0,
        votes-against: u0,
        creation-block: stacks-block-height,
        expiry-block: (+ stacks-block-height PROPOSAL-DURATION),
        executed: false,
        voters: (list)
      }
    )
    
    (var-set next-proposal-id (+ proposal-id u1))
    (ok proposal-id)
  )
)

(define-public (vote-on-proposal (proposal-id uint) (vote-for bool) (voting-power uint))
  (let (
    (voter tx-sender)
    (voter-balance (get-token-balance voter))
    (proposal-data (unwrap! (map-get? governance-proposals proposal-id) (err ERR-PROPOSAL-NOT-FOUND)))
  )
    (asserts! (var-get governance-active) (err ERR-GOVERNANCE-ACTIVE))
    (asserts! (< stacks-block-height (get expiry-block proposal-data)) (err ERR-REWARD-PERIOD-NOT-ENDED))
    (asserts! (<= voting-power (get balance voter-balance)) (err ERR-INSUFFICIENT-BALANCE))
    (asserts! (not (get executed proposal-data)) (err ERR-ALREADY-CLAIMED))
    
    ;; Cast vote
    (map-set governance-proposals proposal-id
      (merge proposal-data
        {
          votes-for: (if vote-for (+ (get votes-for proposal-data) voting-power) (get votes-for proposal-data)),
          votes-against: (if vote-for (get votes-against proposal-data) (+ (get votes-against proposal-data) voting-power))
        }
      )
    )
    
    (ok true)
  )
)

;; Private helper functions
(define-private (get-generation-multiplier (generation-type uint))
  (if (is-eq generation-type u1)
    SOLAR-GENERATION-MULTIPLIER
    (if (is-eq generation-type u2)
      WIND-GENERATION-MULTIPLIER
      (if (is-eq generation-type u3)
        HYDRO-GENERATION-MULTIPLIER
        (if (is-eq generation-type u4)
          BATTERY-STORAGE-MULTIPLIER
          u10000 ;; Default 1x multiplier
        )
      )
    )
  )
)

;; Admin functions
(define-public (advance-reward-period)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) (err ERR-UNAUTHORIZED))
    (var-set current-reward-period (+ (var-get current-reward-period) u1))
    (ok (var-get current-reward-period))
  )
)

(define-public (set-early-adopter-period-end (end-block uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) (err ERR-UNAUTHORIZED))
    (var-set early-adopter-period-end end-block)
    (ok true)
  )
)

(define-public (toggle-governance (active bool))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) (err ERR-UNAUTHORIZED))
    (var-set governance-active active)
    (ok active)
  )
)

;; title: energy-community-rewards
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


