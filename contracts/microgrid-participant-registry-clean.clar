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
        energy-rating: u500
      }
    )
    
    ;; Initialize asset count
    (map-set participant-asset-count participant u0)
    
    ;; Increment total participants
    (var-set total-participants (+ (var-get total-participants) u1))
    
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