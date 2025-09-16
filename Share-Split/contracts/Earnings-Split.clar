;; Decentralized Equity Distribution Platform Smart Contract
;;
;; An advanced blockchain-based platform that enables transparent, automated distribution
;; of profits to equity shareholders based on their ownership stakes. This system provides
;; complete transparency, auditability, and programmable profit sharing with sophisticated
;; access controls and multi-cycle distribution tracking.
;;
;; Core Capabilities:
;; - Precision equity management using basis points for 0.01% granularity
;; - Multi-cycle automated profit distribution with complete audit trails  
;; - Comprehensive role-based access control and security protocols
;; - Real-time balance tracking with claim verification system
;; - Administrative controls with emergency recovery mechanisms
;; - Built-in fraud prevention and input validation systems

(define-constant contract-owner tx-sender)

;; Authorization and Access Control Error Constants
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-SHAREHOLDER-RESTRICTED (err u101))
(define-constant ERR-INSUFFICIENT-PRIVILEGES (err u102))

;; System State Management Error Constants  
(define-constant ERR-SYSTEM-ALREADY-INITIALIZED (err u200))
(define-constant ERR-SYSTEM-NOT-READY (err u201))
(define-constant ERR-INVALID-SYSTEM-STATUS (err u202))

;; Input Validation Error Constants
(define-constant ERR-INVALID-OWNERSHIP-AMOUNT (err u300))
(define-constant ERR-INVALID-THRESHOLD-VALUE (err u301))
(define-constant ERR-INVALID-WALLET-ADDRESS (err u302))
(define-constant ERR-ZERO-AMOUNT-REJECTED (err u303))
(define-constant ERR-INVALID-CYCLE-REFERENCE (err u304))

;; Business Logic Error Constants
(define-constant ERR-OWNERSHIP-EXCEEDS-LIMIT (err u400))
(define-constant ERR-SHAREHOLDER-NOT-EXISTS (err u401))
(define-constant ERR-INSUFFICIENT-OWNERSHIP (err u402))
(define-constant ERR-DISTRIBUTION-ALREADY-ACTIVE (err u403))
(define-constant ERR-NO-DISTRIBUTION-ACTIVE (err u404))
(define-constant ERR-ALREADY-CLAIMED-PROFITS (err u405))
(define-constant ERR-SHAREHOLDER-ALREADY-EXISTS (err u406))

;; Financial Transaction Error Constants
(define-constant ERR-INSUFFICIENT-CONTRACT-BALANCE (err u500))
(define-constant ERR-TRANSFER-OPERATION-FAILED (err u501))
(define-constant ERR-INSUFFICIENT-SENDER-BALANCE (err u502))

;; Platform Configuration Constants
(define-constant max-total-ownership-basis-points u10000)
(define-constant default-min-participation-threshold u1000000)
(define-constant platform-contract-address (as-contract tx-sender))

;; Core Platform State Variables
(define-data-var is-platform-initialized bool false)
(define-data-var total-contributions-received uint u0)
(define-data-var active-distribution-cycle bool false)
(define-data-var current-cycle-identifier uint u0)
(define-data-var lifetime-distributed-profits uint u0)
(define-data-var min-participation-threshold uint default-min-participation-threshold)
(define-data-var total-allocated-ownership uint u0)

;; Shareholder Data Management Maps
(define-map equity-holder-registry principal { 
  ownership-basis-points: uint 
})

(define-map shareholder-balance-ledger principal uint)

(define-map distribution-cycle-history uint { 
  total-profit-distributed: uint, 
  completion-block-height: uint 
})

(define-map profit-claim-records { 
  cycle-id: uint, 
  shareholder-address: principal 
} bool)

(define-map restricted-shareholders principal bool)

;; Shareholder Information Query Functions
(define-read-only (get-equity-holder-details (wallet-address principal))
  (default-to { ownership-basis-points: u0 } 
    (map-get? equity-holder-registry wallet-address))
)

(define-read-only (get-shareholder-balance (wallet-address principal))
  (default-to u0 (map-get? shareholder-balance-ledger wallet-address))
)

(define-read-only (get-distribution-cycle-info (cycle-id uint))
  (map-get? distribution-cycle-history cycle-id)
)

(define-read-only (has-claimed-profit (cycle-id uint) (wallet-address principal))
  (default-to false 
    (map-get? profit-claim-records { 
      cycle-id: cycle-id, 
      shareholder-address: wallet-address 
    }))
)

(define-read-only (is-shareholder-restricted (wallet-address principal))
  (default-to false (map-get? restricted-shareholders wallet-address))
)

;; Platform Status and Administrative Query Functions
(define-read-only (is-platform-administrator (requesting-wallet principal))
  (is-eq requesting-wallet contract-owner)
)

(define-read-only (get-platform-initialization-status)
  (var-get is-platform-initialized)
)

(define-read-only (is-distribution-cycle-active)
  (var-get active-distribution-cycle)
)

(define-read-only (get-current-cycle-number)
  (var-get current-cycle-identifier)
)

(define-read-only (get-total-ownership-allocated)
  (var-get total-allocated-ownership)
)

(define-read-only (get-platform-balance)
  (stx-get-balance platform-contract-address)
)

;; Profit Calculation and Analysis Functions
(define-read-only (calculate-profit-share (cycle-id uint) (wallet-address principal))
  (let (
    (cycle-data (map-get? distribution-cycle-history cycle-id))
    (shareholder-data (get-equity-holder-details wallet-address))
  )
    (if (and (is-some cycle-data) 
             (> (get ownership-basis-points shareholder-data) u0))
      (let (
        (cycle-info (unwrap-panic cycle-data))
        (ownership-percentage (get ownership-basis-points shareholder-data))
      )
        (if (has-claimed-profit cycle-id wallet-address)
          u0
          (/ (* (get total-profit-distributed cycle-info) ownership-percentage) 
             max-total-ownership-basis-points)
        )
      )
      u0
    )
  )
)

(define-read-only (get-platform-overview)
  {
    platform-owner: contract-owner,
    is-initialized: (var-get is-platform-initialized),
    total-contributions: (var-get total-contributions-received),
    distribution-active: (var-get active-distribution-cycle),
    current-cycle: (var-get current-cycle-identifier),
    lifetime-distributions: (var-get lifetime-distributed-profits),
    participation-threshold: (var-get min-participation-threshold),
    allocated-ownership: (var-get total-allocated-ownership),
    platform-balance: (stx-get-balance platform-contract-address)
  }
)

;; Internal Access Control Validation Functions
(define-private (verify-administrator-privileges)
  (if (is-eq tx-sender contract-owner)
    (ok true)
    (err ERR-UNAUTHORIZED-ACCESS)
  )
)

(define-private (verify-platform-ready)
  (if (var-get is-platform-initialized)
    (ok true)
    (err ERR-SYSTEM-NOT-READY)
  )
)

(define-private (verify-platform-not-initialized)
  (if (not (var-get is-platform-initialized))
    (ok true)
    (err ERR-SYSTEM-ALREADY-INITIALIZED)
  )
)

(define-private (verify-shareholder-access (user-address principal))
  (if (is-shareholder-restricted user-address)
    (err ERR-SHAREHOLDER-RESTRICTED)
    (ok true)
  )
)

(define-private (verify-no-active-distribution)
  (if (not (var-get active-distribution-cycle))
    (ok true)
    (err ERR-DISTRIBUTION-ALREADY-ACTIVE)
  )
)

(define-private (verify-distribution-active)
  (if (var-get active-distribution-cycle)
    (ok true)
    (err ERR-NO-DISTRIBUTION-ACTIVE)
  )
)

;; Platform Setup and Configuration Functions
(define-public (setup-equity-platform (minimum-participation-amount uint))
  (begin
    (try! (verify-administrator-privileges))
    (try! (verify-platform-not-initialized))
    (asserts! (> minimum-participation-amount u0) (err ERR-INVALID-THRESHOLD-VALUE))
    
    (var-set min-participation-threshold minimum-participation-amount)
    (var-set is-platform-initialized true)
    (ok true)
  )
)

;; Shareholder Management Functions
(define-public (add-equity-holder (wallet-address principal) (ownership-basis-points uint))
  (begin
    (try! (verify-administrator-privileges))
    (try! (verify-platform-ready))
    (try! (verify-no-active-distribution))
    (asserts! (and (not (is-eq wallet-address contract-owner))
                   (not (is-eq wallet-address platform-contract-address))) 
              (err ERR-INVALID-WALLET-ADDRESS))
    (asserts! (<= ownership-basis-points max-total-ownership-basis-points) 
              (err ERR-INVALID-OWNERSHIP-AMOUNT))
    
    (let (
      (current-total-ownership (var-get total-allocated-ownership))
      (new-total-ownership (+ current-total-ownership ownership-basis-points))
    )
      (asserts! (<= new-total-ownership max-total-ownership-basis-points) 
        (err ERR-OWNERSHIP-EXCEEDS-LIMIT))
      
      (asserts! (is-eq (get ownership-basis-points 
                         (get-equity-holder-details wallet-address)) u0)
        (err ERR-SHAREHOLDER-ALREADY-EXISTS))
      
      (map-set equity-holder-registry wallet-address { 
        ownership-basis-points: ownership-basis-points 
      })
      (map-set shareholder-balance-ledger wallet-address u0)
      (var-set total-allocated-ownership new-total-ownership)
      (ok true)
    )
  )
)

(define-public (update-equity-allocation (wallet-address principal) (new-ownership-basis-points uint))
  (begin
    (try! (verify-administrator-privileges))
    (try! (verify-platform-ready))
    (try! (verify-no-active-distribution))
    (asserts! (and (not (is-eq wallet-address contract-owner))
                   (not (is-eq wallet-address platform-contract-address))) 
              (err ERR-INVALID-WALLET-ADDRESS))
    (asserts! (<= new-ownership-basis-points max-total-ownership-basis-points) 
              (err ERR-INVALID-OWNERSHIP-AMOUNT))
    
    (let (
      (current-shareholder-data (get-equity-holder-details wallet-address))
      (current-ownership (get ownership-basis-points current-shareholder-data))
    )
      (asserts! (> current-ownership u0) (err ERR-SHAREHOLDER-NOT-EXISTS))
      
      (let (
        (adjusted-total-ownership (+ (- (var-get total-allocated-ownership) current-ownership) 
                                    new-ownership-basis-points))
      )
        (asserts! (<= adjusted-total-ownership max-total-ownership-basis-points) 
          (err ERR-OWNERSHIP-EXCEEDS-LIMIT))
        
        (map-set equity-holder-registry wallet-address { 
          ownership-basis-points: new-ownership-basis-points 
        })
        (var-set total-allocated-ownership adjusted-total-ownership)
        (ok true)
      )
    )
  )
)

(define-public (remove-equity-holder (wallet-address principal))
  (begin
    (try! (verify-administrator-privileges))
    (try! (verify-platform-ready))
    (try! (verify-no-active-distribution))
    (asserts! (and (not (is-eq wallet-address contract-owner))
                   (not (is-eq wallet-address platform-contract-address))) 
              (err ERR-INVALID-WALLET-ADDRESS))
    
    (let (
      (shareholder-data (get-equity-holder-details wallet-address))
      (ownership-amount (get ownership-basis-points shareholder-data))
    )
      (asserts! (> ownership-amount u0) (err ERR-SHAREHOLDER-NOT-EXISTS))
      
      (map-delete equity-holder-registry wallet-address)
      (var-set total-allocated-ownership 
        (- (var-get total-allocated-ownership) ownership-amount))
      (ok true)
    )
  )
)

;; Shareholder Access Control Functions
(define-public (restrict-shareholder-access (wallet-address principal))
  (begin
    (try! (verify-administrator-privileges))
    (try! (verify-platform-ready))
    (asserts! (and (not (is-eq wallet-address contract-owner))
                   (not (is-eq wallet-address platform-contract-address))) 
              (err ERR-INVALID-WALLET-ADDRESS))
    
    (map-set restricted-shareholders wallet-address true)
    (ok true)
  )
)

(define-public (restore-shareholder-access (wallet-address principal))
  (begin
    (try! (verify-administrator-privileges))
    (try! (verify-platform-ready))
    (asserts! (and (not (is-eq wallet-address contract-owner))
                   (not (is-eq wallet-address platform-contract-address))) 
              (err ERR-INVALID-WALLET-ADDRESS))
    
    (map-set restricted-shareholders wallet-address false)
    (ok true)
  )
)

;; Distribution Cycle Management Functions
(define-public (start-profit-distribution)
  (begin
    (try! (verify-administrator-privileges))
    (try! (verify-platform-ready))
    (try! (verify-no-active-distribution))
    
    (var-set active-distribution-cycle true)
    (ok true)
  )
)

(define-public (stop-profit-distribution)
  (begin
    (try! (verify-administrator-privileges))
    (try! (verify-platform-ready))
    (try! (verify-distribution-active))
    
    (var-set active-distribution-cycle false)
    (ok true)
  )
)

;; Contribution and Funding Functions
(define-public (contribute-full-balance)
  (let (
    (sender-balance (stx-get-balance tx-sender))
  )
    (begin
      (try! (verify-platform-ready))
      (try! (verify-distribution-active))
      (asserts! (> sender-balance u0) (err ERR-ZERO-AMOUNT-REJECTED))
      
      (match (stx-transfer? sender-balance tx-sender platform-contract-address)
        success (begin
          (var-set total-contributions-received 
            (+ (var-get total-contributions-received) sender-balance))
          (ok sender-balance)
        )
        error (err ERR-TRANSFER-OPERATION-FAILED)
      )
    )
  )
)

(define-public (contribute-specific-amount (contribution-amount uint))
  (begin
    (try! (verify-platform-ready))
    (try! (verify-distribution-active))
    (asserts! (> contribution-amount u0) (err ERR-ZERO-AMOUNT-REJECTED))
    
    (match (stx-transfer? contribution-amount tx-sender platform-contract-address)
      success (begin
        (var-set total-contributions-received 
          (+ (var-get total-contributions-received) contribution-amount))
        (ok contribution-amount)
      )
      error (err ERR-TRANSFER-OPERATION-FAILED)
    )
  )
)

;; Profit Distribution and Claim Functions
(define-public (execute-profit-distribution)
  (let (
    (contract-balance (stx-get-balance platform-contract-address))
    (next-cycle-id (+ (var-get current-cycle-identifier) u1))
  )
    (begin
      (try! (verify-administrator-privileges))
      (try! (verify-platform-ready))
      (try! (verify-distribution-active))
      (asserts! (> contract-balance u0) (err ERR-ZERO-AMOUNT-REJECTED))
      
      (map-set distribution-cycle-history next-cycle-id { 
        total-profit-distributed: contract-balance, 
        completion-block-height: block-height 
      })
      
      (var-set current-cycle-identifier next-cycle-id)
      (var-set lifetime-distributed-profits 
        (+ (var-get lifetime-distributed-profits) contract-balance))
      (var-set total-contributions-received u0)
      (var-set active-distribution-cycle false)
      
      (ok next-cycle-id)
    )
  )
)

(define-public (claim-profit-share (cycle-id uint))
  (let (
    (cycle-data (map-get? distribution-cycle-history cycle-id))
    (claimant-data (get-equity-holder-details tx-sender))
    (already-claimed (has-claimed-profit cycle-id tx-sender))
  )
    (begin
      (try! (verify-platform-ready))
      (try! (verify-shareholder-access tx-sender))
      
      (asserts! (is-some cycle-data) (err ERR-INVALID-CYCLE-REFERENCE))
      (asserts! (not already-claimed) (err ERR-ALREADY-CLAIMED-PROFITS))
      (asserts! (> (get ownership-basis-points claimant-data) u0) 
        (err ERR-INSUFFICIENT-OWNERSHIP))
      
      (let (
        (cycle-info (unwrap-panic cycle-data))
        (ownership-percentage (get ownership-basis-points claimant-data))
        (profit-amount (/ (* (get total-profit-distributed cycle-info) ownership-percentage) 
                         max-total-ownership-basis-points))
      )
        (map-set profit-claim-records { 
          cycle-id: cycle-id, 
          shareholder-address: tx-sender 
        } true)
        
        (map-set shareholder-balance-ledger tx-sender 
          (+ (get-shareholder-balance tx-sender) profit-amount))
        
        (match (as-contract (stx-transfer? profit-amount tx-sender tx-sender))
          success (ok profit-amount)
          error (err ERR-TRANSFER-OPERATION-FAILED)
        )
      )
    )
  )
)

;; Emergency Management Functions
(define-public (emergency-withdraw-funds)
  (let (
    (contract-balance (stx-get-balance platform-contract-address))
  )
    (begin
      (try! (verify-administrator-privileges))
      (asserts! (> contract-balance u0) (err ERR-ZERO-AMOUNT-REJECTED))
      
      (match (as-contract (stx-transfer? contract-balance tx-sender contract-owner))
        success (ok contract-balance)
        error (err ERR-TRANSFER-OPERATION-FAILED)
      )
    )
  )
)