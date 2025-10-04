;; MicrogridChain Energy Network - Participant Registry Contract
;; Register community members participating in local energy sharing and microgrid systems

;; Error constants
(define-constant ERR-UNAUTHORIZED u1000)
(define-constant ERR-ALREADY-REGISTERED u1001)
(define-constant ERR-NOT-REGISTERED u1002)
(define-constant ERR-INVALID-PARTICIPANT u1003)
(define-constant ERR-ASSET-NOT-FOUND u1004)
(define-constant ERR-ASSET-ALREADY-EXISTS u1005)
(define-constant ERR-INVALID-ASSET-TYPE u1006)
(define-constant ERR-INSUFFICIENT-BALANCE u1007)
(define-constant ERR-INVALID-CAPACITY u1008)

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Asset types
(define-constant ASSET-TYPE-SOLAR u1)
(define-constant ASSET-TYPE-WIND u2)
(define-constant ASSET-TYPE-BATTERY u3)
(define-constant ASSET-TYPE-GENERATOR u4)

;; Participant status constants
(define-constant STATUS-PENDING u0)
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-SUSPENDED u2)
(define-constant STATUS-INACTIVE u3)

;; Data structures
(define-map participants
  principal
  {
    name: (string-ascii 64),
    location: (string-ascii 128),
    status: uint,
    registration-date: uint,
    total-capacity: uint,
    contact-info: (string-ascii 256),
    verification-score: uint,
    energy-rating: uint
  }
)

(define-map energy-assets
  { participant: principal, asset-id: uint }
  {
    asset-type: uint,
    capacity: uint,
    installation-date: uint,
    status: uint,
    manufacturer: (string-ascii 64),
    model: (string-ascii 64),
    efficiency-rating: uint,
    maintenance-due: uint
  }
)

(define-map participant-asset-count
  principal
  uint
)

(define-map asset-verification
  { participant: principal, asset-id: uint }
  {
    verified: bool,
    verifier: principal,
    verification-date: uint,
    certification: (string-ascii 128)
  }
)

;; Global counters
(define-data-var total-participants uint u0)
(define-data-var next-asset-id uint u1)
(define-data-var registry-active bool true)

;; Helper functions
(define-read-only (get-participant (participant principal))
  (map-get? participants participant)
)

(define-read-only (get-energy-asset (participant principal) (asset-id uint))
  (map-get? energy-assets { participant: participant, asset-id: asset-id })
)

(define-read-only (get-asset-verification (participant principal) (asset-id uint))
  (map-get? asset-verification { participant: participant, asset-id: asset-id })
)

(define-read-only (get-participant-asset-count (participant principal))
  (default-to u0 (map-get? participant-asset-count participant))
)

(define-read-only (get-total-participants)
  (var-get total-participants)
)

(define-read-only (get-registry-status)
  (var-get registry-active)
)

(define-read-only (is-participant-registered (participant principal))
  (is-some (map-get? participants participant))
)

(define-read-only (is-participant-active (participant principal))
  (match (map-get? participants participant)
    participant-data (is-eq (get status participant-data) STATUS-ACTIVE)
    false
  )
)

(define-read-only (calculate-total-capacity (participant principal))
  (let (
    (asset-count (get-participant-asset-count participant))
  )
    (fold calculate-participant-capacity (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10) u0)
  )
)

(define-private (calculate-participant-capacity (asset-id uint) (total-capacity uint))
  (match (map-get? energy-assets { participant: tx-sender, asset-id: asset-id })
    asset-data (+ total-capacity (get capacity asset-data))
    total-capacity
  )
)

;; Validation functions
(define-private (is-valid-asset-type (asset-type uint))
  (or (is-eq asset-type ASSET-TYPE-SOLAR)
      (or (is-eq asset-type ASSET-TYPE-WIND)
          (or (is-eq asset-type ASSET-TYPE-BATTERY)
              (is-eq asset-type ASSET-TYPE-GENERATOR)
          )
      )
  )
)

(define-private (is-valid-status (status uint))
  (or (is-eq status STATUS-PENDING)
      (or (is-eq status STATUS-ACTIVE)
          (or (is-eq status STATUS-SUSPENDED)
              (is-eq status STATUS-INACTIVE)
          )
      )
  )
)

;; Main functions
(define-public (register-participant
  (name (string-ascii 64))
  (location (string-ascii 128))
  (contact-info (string-ascii 256))
)
  (let (
    (participant tx-sender)
    (current-block stacks-block-height)
  )
    (asserts! (var-get registry-active) (err ERR-UNAUTHORIZED))
    (asserts! (is-none (map-get? participants participant)) (err ERR-ALREADY-REGISTERED))
    (asserts! (> (len name) u0) (err ERR-INVALID-PARTICIPANT))
    (asserts! (> (len location) u0) (err ERR-INVALID-PARTICIPANT))
    
    ;; Register the participant
    (map-set participants participant
      {
        name: name,
        location: location,
        status: STATUS-PENDING,
        registration-date: current-block,
        total-capacity: u0,
        contact-info: contact-info,
        verification-score: u0,
        energy-rating: u500 ;; Starting rating
      }
    )
    
    ;; Initialize asset count
    (map-set participant-asset-count participant u0)
    
    ;; Increment total participants
    (var-set total-participants (+ (var-get total-participants) u1))
    
    (ok true)
  )
)

(define-public (add-energy-asset
  (asset-type uint)
  (capacity uint)
  (manufacturer (string-ascii 64))
  (model (string-ascii 64))
  (efficiency-rating uint)
)
  (let (
    (participant tx-sender)
    (asset-id (var-get next-asset-id))
    (current-block stacks-block-height)
  )
    (asserts! (is-participant-registered participant) (err ERR-NOT-REGISTERED))
    (asserts! (is-valid-asset-type asset-type) (err ERR-INVALID-ASSET-TYPE))
    (asserts! (> capacity u0) (err ERR-INVALID-CAPACITY))
    (asserts! (<= efficiency-rating u1000) (err ERR-INVALID-CAPACITY)) ;; Max 100.0% (1000 basis points)
    
    ;; Add the energy asset
    (map-set energy-assets { participant: participant, asset-id: asset-id }
      {
        asset-type: asset-type,
        capacity: capacity,
        installation-date: current-block,
        status: STATUS-PENDING,
        manufacturer: manufacturer,
        model: model,
        efficiency-rating: efficiency-rating,
        maintenance-due: (+ current-block u52560) ;; ~1 year in blocks
      }
    )
    
    ;; Initialize asset verification
    (map-set asset-verification { participant: participant, asset-id: asset-id }
      {
        verified: false,
        verifier: participant,
        verification-date: u0,
        certification: ""
      }
    )
    
    ;; Update asset count and participant capacity
    (let (
      (current-count (get-participant-asset-count participant))
    )
      (map-set participant-asset-count participant (+ current-count u1))
      (update-participant-capacity participant capacity true)
    )
    
    ;; Increment asset ID counter
    (var-set next-asset-id (+ asset-id u1))
    
    (ok asset-id)
  )
)

(define-public (verify-asset
  (participant principal)
  (asset-id uint)
  (certification (string-ascii 128))
)
  (let (
    (verifier tx-sender)
    (current-block stacks-block-height)
  )
    (asserts! (is-some (map-get? energy-assets { participant: participant, asset-id: asset-id }))
              (err ERR-ASSET-NOT-FOUND))
    
    ;; Update asset verification
    (map-set asset-verification { participant: participant, asset-id: asset-id }
      {
        verified: true,
        verifier: verifier,
        verification-date: current-block,
        certification: certification
      }
    )
    
    ;; Update participant verification score
    (update-verification-score participant)
    
    (ok true)
  )
)

(define-public (activate-participant (participant principal))
  (begin
    (asserts! (or (is-eq tx-sender CONTRACT-OWNER) (is-eq tx-sender participant)) (err ERR-UNAUTHORIZED))
    (asserts! (is-participant-registered participant) (err ERR-NOT-REGISTERED))
    
    (map-set participants participant
      (merge (unwrap! (map-get? participants participant) (err ERR-NOT-REGISTERED))
             { status: STATUS-ACTIVE })
    )
    
    (ok true)
  )
)

(define-public (update-participant-status
  (participant principal)
  (new-status uint)
)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) (err ERR-UNAUTHORIZED))
    (asserts! (is-participant-registered participant) (err ERR-NOT-REGISTERED))
    (asserts! (is-valid-status new-status) (err ERR-INVALID-PARTICIPANT))
    
    (map-set participants participant
      (merge (unwrap! (map-get? participants participant) (err ERR-NOT-REGISTERED))
             { status: new-status })
    )
    
    (ok true)
  )
)

(define-public (update-energy-rating
  (participant principal)
  (new-rating uint)
)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) (err ERR-UNAUTHORIZED))
    (asserts! (is-participant-registered participant) (err ERR-NOT-REGISTERED))
    (asserts! (<= new-rating u1000) (err ERR-INVALID-CAPACITY)) ;; Max 100.0 rating
    
    (map-set participants participant
      (merge (unwrap! (map-get? participants participant) (err ERR-NOT-REGISTERED))
             { energy-rating: new-rating })
    )
    
    (ok true)
  )
)

;; Private helper functions
(define-private (update-participant-capacity (participant principal) (capacity uint) (add bool))
  (let (
    (current-data (unwrap! (map-get? participants participant) false))
    (current-capacity (get total-capacity current-data))
    (new-capacity (if add (+ current-capacity capacity) (- current-capacity capacity)))
  )
    (map-set participants participant
      (merge current-data { total-capacity: new-capacity })
    )
    true
  )
)

(define-private (update-verification-score (participant principal))
  (let (
    (current-data (unwrap! (map-get? participants participant) false))
    (current-score (get verification-score current-data))
    (new-score (+ current-score u10)) ;; Add 10 points per verified asset
  )
    (map-set participants participant
      (merge current-data { verification-score: new-score })
    )
    true
  )
)

;; Admin functions
(define-public (toggle-registry-status)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) (err ERR-UNAUTHORIZED))
    (var-set registry-active (not (var-get registry-active)))
    (ok (var-get registry-active))
  )
)

(define-public (remove-asset
  (participant principal)
  (asset-id uint)
)
  (let (
    (asset-data (unwrap! (map-get? energy-assets { participant: participant, asset-id: asset-id })
                        (err ERR-ASSET-NOT-FOUND)))
  )
    (asserts! (or (is-eq tx-sender CONTRACT-OWNER) (is-eq tx-sender participant)) (err ERR-UNAUTHORIZED))
    
    ;; Remove the asset
    (map-delete energy-assets { participant: participant, asset-id: asset-id })
    (map-delete asset-verification { participant: participant, asset-id: asset-id })
    
    ;; Update participant capacity and asset count
    (let (
      (current-count (get-participant-asset-count participant))
    )
      (map-set participant-asset-count participant (- current-count u1))
      (update-participant-capacity participant (get capacity asset-data) false)
    )
    
    (ok true)
  )

