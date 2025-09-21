;; Quantum Key Distribution Manager Contract
;; Manages quantum-safe cryptographic keys, handles key generation,
;; distribution, rotation, and revocation for the network

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u401))
(define-constant ERR-KEY-NOT-FOUND (err u404))
(define-constant ERR-INVALID-PARAMETERS (err u400))
(define-constant ERR-KEY-EXPIRED (err u405))
(define-constant ERR-KEY-ALREADY-EXISTS (err u409))
(define-constant ERR-INSUFFICIENT-ENTROPY (err u406))
(define-constant ERR-REVOKED-KEY (err u410))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Constants for key management
(define-constant MAX-KEY-LIFETIME u262800) ;; ~5 years in blocks
(define-constant MIN-KEY-LIFETIME u52560)  ;; ~1 year in blocks
(define-constant DEFAULT-KEY-LIFETIME u105120) ;; ~2 years in blocks
(define-constant QUANTUM-RESISTANCE-LEVEL u256) ;; 256-bit quantum resistance

;; Data structures
(define-map quantum-keys
  { key-id: (buff 32) }
  {
    key-owner: principal,
    public-key: (buff 64), ;; Quantum-resistant public key
    key-type: (string-ascii 32), ;; "rsa-pqc", "ecc-pqc", "lattice", "code-based"
    creation-time: uint,
    expiry-time: uint,
    key-status: (string-ascii 16), ;; "active", "expired", "revoked", "pending"
    usage-count: uint,
    max-usage: uint, ;; Maximum allowed uses for perfect forward secrecy
    last-used: uint,
    entropy-source: (string-ascii 64),
    quantum-safe: bool,
    key-strength: uint ;; Key strength in bits
  }
)

(define-map key-distribution-sessions
  { session-id: (buff 32) }
  {
    initiator: principal,
    participant: principal,
    shared-key-id: (buff 32),
    session-start: uint,
    session-end: uint,
    quantum-channel: bool,
    authentication-method: (string-ascii 32),
    session-status: (string-ascii 16), ;; "active", "completed", "failed", "aborted"
    entropy-exchanges: uint,
    perfect-forward-secrecy: bool
  }
)

(define-map key-rotation-schedule
  { rotation-id: (buff 32) }
  {
    key-id: (buff 32),
    rotation-frequency: uint, ;; blocks between rotations
    next-rotation: uint,
    automatic-rotation: bool,
    rotation-policy: (string-ascii 32), ;; "time-based", "usage-based", "security-event"
    last-rotation: uint,
    rotation-count: uint
  }
)

(define-map entropy-pools
  { pool-id: (buff 32) }
  {
    pool-manager: principal,
    entropy-source: (string-ascii 64), ;; "quantum-rng", "atmospheric-noise", "cosmic-rays"
    entropy-quality: uint, ;; 1-10 scale
    total-entropy-generated: uint,
    last-generation: uint,
    pool-status: (string-ascii 16),
    min-entropy-threshold: uint
  }
)

(define-map revocation-certificates
  { cert-id: (buff 32) }
  {
    revoked-key-id: (buff 32),
    revocation-reason: (string-ascii 64),
    revocation-time: uint,
    issuer: principal,
    certificate-hash: (buff 32),
    emergency-revocation: bool
  }
)

;; Network state
(define-data-var total-active-keys uint u0)
(define-data-var total-key-exchanges uint u0)
(define-data-var quantum-entropy-available uint u1000000) ;; Available entropy units
(define-data-var security-level uint u10) ;; Max security by default
(define-data-var auto-rotation-enabled bool true)

;; Helper functions
(define-private (generate-key-id (owner principal) (key-type (string-ascii 32)))
  (keccak256 0xaaaa1111bbbb2222cccc3333dddd4444eeee5555ffff666600007777888899ab)
)

(define-private (generate-session-id (initiator principal) (participant principal))
  (keccak256 0xbbbb2222cccc3333dddd4444eeee5555ffff6666000077778888999aaaabbcde)
)

(define-private (validate-key-type (key-type (string-ascii 32)))
  (or 
    (is-eq key-type "rsa-pqc")
    (is-eq key-type "ecc-pqc")
    (is-eq key-type "lattice")
    (is-eq key-type "code-based")
    (is-eq key-type "hash-based")
    (is-eq key-type "multivariate")
  )
)

(define-private (calculate-key-strength (key-type (string-ascii 32)) (base-strength uint))
  (if (is-eq key-type "lattice")
    (+ base-strength u128) ;; Lattice-based gets bonus strength
    (if (is-eq key-type "code-based")
      (+ base-strength u64) ;; Code-based gets moderate bonus
      base-strength
    )
  )
)

(define-private (is-key-expired (key-id (buff 32)))
  (match (map-get? quantum-keys { key-id: key-id })
    key (> burn-block-height (get expiry-time key))
    true
  )
)

;; Public functions
(define-public (generate-quantum-key
  (key-type (string-ascii 32))
  (lifetime uint)
  (max-usage uint)
  (entropy-source (string-ascii 64)))
  (let 
    ((key-id (generate-key-id tx-sender key-type))
     (current-time burn-block-height)
     (expiry-time (+ current-time (if (and (>= lifetime MIN-KEY-LIFETIME) 
                                           (<= lifetime MAX-KEY-LIFETIME)) 
                                      lifetime 
                                      DEFAULT-KEY-LIFETIME)))
     (base-strength QUANTUM-RESISTANCE-LEVEL)
     (key-strength (calculate-key-strength key-type base-strength))
     ;; Simulated quantum-resistant public key generation
     (public-key 0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef))
    (asserts! (validate-key-type key-type) ERR-INVALID-PARAMETERS)
    (asserts! (> max-usage u0) ERR-INVALID-PARAMETERS)
    (asserts! (>= (var-get quantum-entropy-available) u1000) ERR-INSUFFICIENT-ENTROPY)
    ;; Check if key already exists
    (asserts! (is-none (map-get? quantum-keys { key-id: key-id })) ERR-KEY-ALREADY-EXISTS)
    
    (map-set quantum-keys
      { key-id: key-id }
      {
        key-owner: tx-sender,
        public-key: public-key,
        key-type: key-type,
        creation-time: current-time,
        expiry-time: expiry-time,
        key-status: "active",
        usage-count: u0,
        max-usage: max-usage,
        last-used: u0,
        entropy-source: entropy-source,
        quantum-safe: true,
        key-strength: key-strength
      })
    ;; Consume entropy
    (var-set quantum-entropy-available (- (var-get quantum-entropy-available) u1000))
    (var-set total-active-keys (+ (var-get total-active-keys) u1))
    (ok { key-id: key-id, public-key: public-key, strength: key-strength })))

(define-public (initiate-key-distribution
  (participant principal)
  (key-id (buff 32))
  (quantum-channel bool)
  (authentication-method (string-ascii 32)))
  (let 
    ((session-id (generate-session-id tx-sender participant))
     (key (unwrap! (map-get? quantum-keys { key-id: key-id }) ERR-KEY-NOT-FOUND)))
    (asserts! (is-eq (get key-owner key) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get key-status key) "active") ERR-REVOKED-KEY)
    (asserts! (not (is-key-expired key-id)) ERR-KEY-EXPIRED)
    (asserts! (< (get usage-count key) (get max-usage key)) ERR-KEY-EXPIRED)
    
    (map-set key-distribution-sessions
      { session-id: session-id }
      {
        initiator: tx-sender,
        participant: participant,
        shared-key-id: key-id,
        session-start: burn-block-height,
        session-end: u0,
        quantum-channel: quantum-channel,
        authentication-method: authentication-method,
        session-status: "active",
        entropy-exchanges: u0,
        perfect-forward-secrecy: true
      })
    ;; Update key usage
    (map-set quantum-keys
      { key-id: key-id }
      (merge key {
        usage-count: (+ (get usage-count key) u1),
        last-used: burn-block-height
      }))
    (var-set total-key-exchanges (+ (var-get total-key-exchanges) u1))
    (ok { session-id: session-id, status: "initiated" })))

(define-public (complete-key-distribution
  (session-id (buff 32))
  (success bool))
  (let 
    ((session (unwrap! (map-get? key-distribution-sessions { session-id: session-id }) ERR-KEY-NOT-FOUND)))
    (asserts! (or (is-eq tx-sender (get initiator session)) 
                  (is-eq tx-sender (get participant session))) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get session-status session) "active") ERR-INVALID-PARAMETERS)
    
    (map-set key-distribution-sessions
      { session-id: session-id }
      (merge session {
        session-end: burn-block-height,
        session-status: (if success "completed" "failed")
      }))
    (ok { session-id: session-id, completed: success })))

(define-public (schedule-key-rotation
  (key-id (buff 32))
  (rotation-frequency uint)
  (automatic bool)
  (policy (string-ascii 32)))
  (let 
    ((key (unwrap! (map-get? quantum-keys { key-id: key-id }) ERR-KEY-NOT-FOUND))
     (rotation-id (keccak256 0xcccc3333dddd4444eeee5555ffff6666000077778888999aaaabbbbccccdef12)))
    (asserts! (is-eq (get key-owner key) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> rotation-frequency u144) ERR-INVALID-PARAMETERS) ;; At least 1 day
    
    (map-set key-rotation-schedule
      { rotation-id: rotation-id }
      {
        key-id: key-id,
        rotation-frequency: rotation-frequency,
        next-rotation: (+ burn-block-height rotation-frequency),
        automatic-rotation: automatic,
        rotation-policy: policy,
        last-rotation: burn-block-height,
        rotation-count: u0
      })
    (ok { rotation-id: rotation-id, next-rotation: (+ burn-block-height rotation-frequency) })))

(define-public (rotate-key
  (key-id (buff 32))
  (new-key-type (string-ascii 32))
  (entropy-source (string-ascii 64)))
  (let 
    ((old-key (unwrap! (map-get? quantum-keys { key-id: key-id }) ERR-KEY-NOT-FOUND))
     (new-key-id (generate-key-id tx-sender new-key-type))
     (new-public-key 0x9876543210fedcba9876543210fedcba9876543210fedcba9876543210fedcba9876543210fedcba9876543210fedcba9876543210fedcba9876543210fedcba))
    (asserts! (is-eq (get key-owner old-key) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (validate-key-type new-key-type) ERR-INVALID-PARAMETERS)
    (asserts! (>= (var-get quantum-entropy-available) u1000) ERR-INSUFFICIENT-ENTROPY)
    
    ;; Mark old key as expired
    (map-set quantum-keys
      { key-id: key-id }
      (merge old-key { key-status: "expired" }))
    
    ;; Create new key
    (map-set quantum-keys
      { key-id: new-key-id }
      {
        key-owner: tx-sender,
        public-key: new-public-key,
        key-type: new-key-type,
        creation-time: burn-block-height,
        expiry-time: (+ burn-block-height DEFAULT-KEY-LIFETIME),
        key-status: "active",
        usage-count: u0,
        max-usage: (get max-usage old-key),
        last-used: u0,
        entropy-source: entropy-source,
        quantum-safe: true,
        key-strength: (calculate-key-strength new-key-type QUANTUM-RESISTANCE-LEVEL)
      })
    
    (var-set quantum-entropy-available (- (var-get quantum-entropy-available) u1000))
    (ok { old-key-id: key-id, new-key-id: new-key-id, rotated: true })))

(define-public (revoke-key
  (key-id (buff 32))
  (reason (string-ascii 64))
  (emergency bool))
  (let 
    ((key (unwrap! (map-get? quantum-keys { key-id: key-id }) ERR-KEY-NOT-FOUND))
     (cert-id (keccak256 0xdddd4444eeee5555ffff6666000077778888999aaaabbbbccccddddeeeeef123)))
    (asserts! (or (is-eq (get key-owner key) tx-sender) 
                  (is-eq tx-sender CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
    
    ;; Update key status
    (map-set quantum-keys
      { key-id: key-id }
      (merge key { key-status: "revoked" }))
    
    ;; Create revocation certificate
    (map-set revocation-certificates
      { cert-id: cert-id }
      {
        revoked-key-id: key-id,
        revocation-reason: reason,
        revocation-time: burn-block-height,
        issuer: tx-sender,
        certificate-hash: (keccak256 0xeeee5555ffff6666000077778888999aaaabbbbccccddddeeeeffffaabbcd345),
        emergency-revocation: emergency
      })
    
    (var-set total-active-keys (- (var-get total-active-keys) u1))
    (ok { key-id: key-id, revocation-cert: cert-id, revoked: true })))

(define-public (register-entropy-pool
  (entropy-source (string-ascii 64))
  (quality uint)
  (min-threshold uint))
  (let 
    ((pool-id (keccak256 0xffff6666000077778888999aaaabbbbccccddddeeeeffffaabbccddeeff56789)))
    (asserts! (and (>= quality u1) (<= quality u10)) ERR-INVALID-PARAMETERS)
    (asserts! (> min-threshold u0) ERR-INVALID-PARAMETERS)
    
    (map-set entropy-pools
      { pool-id: pool-id }
      {
        pool-manager: tx-sender,
        entropy-source: entropy-source,
        entropy-quality: quality,
        total-entropy-generated: u0,
        last-generation: burn-block-height,
        pool-status: "active",
        min-entropy-threshold: min-threshold
      })
    (ok { pool-id: pool-id, registered: true })))

;; Read-only functions
(define-read-only (get-key-info (key-id (buff 32)))
  (map-get? quantum-keys { key-id: key-id })
)

(define-read-only (get-session-info (session-id (buff 32)))
  (map-get? key-distribution-sessions { session-id: session-id })
)

(define-read-only (get-rotation-schedule (rotation-id (buff 32)))
  (map-get? key-rotation-schedule { rotation-id: rotation-id })
)

(define-read-only (get-entropy-pool (pool-id (buff 32)))
  (map-get? entropy-pools { pool-id: pool-id })
)

(define-read-only (get-revocation-certificate (cert-id (buff 32)))
  (map-get? revocation-certificates { cert-id: cert-id })
)

(define-read-only (get-network-stats)
  {
    total-active-keys: (var-get total-active-keys),
    total-key-exchanges: (var-get total-key-exchanges),
    quantum-entropy-available: (var-get quantum-entropy-available),
    security-level: (var-get security-level),
    auto-rotation-enabled: (var-get auto-rotation-enabled)
  }
)

(define-read-only (is-key-valid (key-id (buff 32)))
  (match (map-get? quantum-keys { key-id: key-id })
    key (and 
          (is-eq (get key-status key) "active")
          (not (is-key-expired key-id))
          (< (get usage-count key) (get max-usage key)))
    false
  )
)

;; Administrative functions
(define-public (set-security-level (new-level uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (and (>= new-level u1) (<= new-level u10)) ERR-INVALID-PARAMETERS)
    (var-set security-level new-level)
    (ok new-level)))

(define-public (emergency-key-revocation (key-id (buff 32)) (reason (string-ascii 64)))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (try! (revoke-key key-id reason true))
    (ok { emergency-revoked: key-id, reason: reason })))

(define-public (replenish-entropy (amount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-PARAMETERS)
    (var-set quantum-entropy-available (+ (var-get quantum-entropy-available) amount))
    (ok { entropy-added: amount, total-available: (var-get quantum-entropy-available) })))
