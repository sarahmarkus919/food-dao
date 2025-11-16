;; FoodDAO - Decentralized Food Ration System
;; A transparent and fair food distribution platform

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-BENEFICIARY-EXISTS (err u101))
(define-constant ERR-BENEFICIARY-NOT-FOUND (err u102))
(define-constant ERR-INVALID-HOUSEHOLD-SIZE (err u103))
(define-constant ERR-INSUFFICIENT-SUPPLY (err u104))
(define-constant ERR-DISTRIBUTION-TOO-SOON (err u105))
(define-constant ERR-BENEFICIARY-INACTIVE (err u106))
(define-constant ERR-INVALID-AMOUNT (err u107))
(define-constant ERR-SYSTEM-PAUSED (err u108))
(define-constant ERR-ALREADY-ADMIN (err u109))
(define-constant ERR-INVALID-CYCLE (err u110))

;; Distribution parameters
(define-constant GRAINS-PER-PERSON u5000) ;; 5kg in grams
(define-constant PROTEINS-PER-PERSON u2000) ;; 2kg in grams
(define-constant VEGETABLES-PER-PERSON u3000) ;; 3kg in grams
(define-constant DAIRY-PER-PERSON u2) ;; 2 units
(define-constant FRUITS-PER-PERSON u2000) ;; 2kg in grams
(define-constant DEFAULT-CYCLE-DURATION u2592000) ;; 30 days in seconds
(define-constant MINIMUM-INVENTORY-THRESHOLD u50000) ;; 50kg minimum stock

;; Data Variables
(define-data-var distribution-cycle-duration uint DEFAULT-CYCLE-DURATION)
(define-data-var total-beneficiaries uint u0)
(define-data-var total-distributions uint u0)
(define-data-var system-paused bool false)
(define-data-var current-cycle uint u1)

;; Supply inventory tracking
(define-data-var grains-inventory uint u0)
(define-data-var proteins-inventory uint u0)
(define-data-var vegetables-inventory uint u0)
(define-data-var dairy-inventory uint u0)
(define-data-var fruits-inventory uint u0)

;; Total distributed amounts
(define-data-var total-grains-distributed uint u0)
(define-data-var total-proteins-distributed uint u0)
(define-data-var total-vegetables-distributed uint u0)
(define-data-var total-dairy-distributed uint u0)
(define-data-var total-fruits-distributed uint u0)

;; Data Maps
(define-map beneficiaries
  principal
  {
    registered-at: uint,
    household-size: uint,
    is-active: bool,
    last-distribution-block: uint,
    total-distributions-received: uint
  }
)

(define-map administrators principal bool)
(define-map supply-managers principal bool)

(define-map distribution-history
  { beneficiary: principal, cycle: uint }
  {
    timestamp: uint,
    grains: uint,
    proteins: uint,
    vegetables: uint,
    dairy: uint,
    fruits: uint
  }
)

;; Initialize contract owner as first administrator
(map-set administrators CONTRACT-OWNER true)
(map-set supply-managers CONTRACT-OWNER true)

;; Private Functions
(define-private (is-administrator (account principal))
  (default-to false (map-get? administrators account))
)

(define-private (is-supply-manager (account principal))
  (default-to false (map-get? supply-managers account))
)

(define-private (calculate-ration-amount (base-amount uint) (household-size uint))
  (* base-amount household-size)
)

(define-private (check-inventory-sufficient (grains uint) (proteins uint) (vegetables uint) (dairy uint) (fruits uint))
  (and
    (>= (var-get grains-inventory) grains)
    (>= (var-get proteins-inventory) proteins)
    (>= (var-get vegetables-inventory) vegetables)
    (>= (var-get dairy-inventory) dairy)
    (>= (var-get fruits-inventory) fruits)
  )
)

(define-private (deduct-inventory (grains uint) (proteins uint) (vegetables uint) (dairy uint) (fruits uint))
  (begin
    (var-set grains-inventory (- (var-get grains-inventory) grains))
    (var-set proteins-inventory (- (var-get proteins-inventory) proteins))
    (var-set vegetables-inventory (- (var-get vegetables-inventory) vegetables))
    (var-set dairy-inventory (- (var-get dairy-inventory) dairy))
    (var-set fruits-inventory (- (var-get fruits-inventory) fruits))
    (var-set total-grains-distributed (+ (var-get total-grains-distributed) grains))
    (var-set total-proteins-distributed (+ (var-get total-proteins-distributed) proteins))
    (var-set total-vegetables-distributed (+ (var-get total-vegetables-distributed) vegetables))
    (var-set total-dairy-distributed (+ (var-get total-dairy-distributed) dairy))
    (var-set total-fruits-distributed (+ (var-get total-fruits-distributed) fruits))
    true
  )
)

;; Public Functions - Beneficiary Management
(define-public (register-beneficiary (beneficiary principal) (household-size uint))
  (begin
    (asserts! (is-administrator tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-none (map-get? beneficiaries beneficiary)) ERR-BENEFICIARY-EXISTS)
    (asserts! (and (> household-size u0) (<= household-size u20)) ERR-INVALID-HOUSEHOLD-SIZE)
    (map-set beneficiaries beneficiary {
      registered-at: stacks-block-height,
      household-size: household-size,
      is-active: true,
      last-distribution-block: u0,
      total-distributions-received: u0
    })
    (var-set total-beneficiaries (+ (var-get total-beneficiaries) u1))
    (ok true)
  )
)

(define-public (update-beneficiary-status (beneficiary principal) (active bool))
  (let (
    (beneficiary-data (unwrap! (map-get? beneficiaries beneficiary) ERR-BENEFICIARY-NOT-FOUND))
  )
    (asserts! (is-administrator tx-sender) ERR-NOT-AUTHORIZED)
    (map-set beneficiaries beneficiary (merge beneficiary-data { is-active: active }))
    (ok true)
  )
)

(define-public (update-household-size (beneficiary principal) (new-size uint))
  (let (
    (beneficiary-data (unwrap! (map-get? beneficiaries beneficiary) ERR-BENEFICIARY-NOT-FOUND))
  )
    (asserts! (is-administrator tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (and (> new-size u0) (<= new-size u20)) ERR-INVALID-HOUSEHOLD-SIZE)
    (map-set beneficiaries beneficiary (merge beneficiary-data { household-size: new-size }))
    (ok true)
  )
)

;; Supply Management
(define-public (add-supply (grains uint) (proteins uint) (vegetables uint) (dairy uint) (fruits uint))
  (begin
    (asserts! (is-supply-manager tx-sender) ERR-NOT-AUTHORIZED)
    (var-set grains-inventory (+ (var-get grains-inventory) grains))
    (var-set proteins-inventory (+ (var-get proteins-inventory) proteins))
    (var-set vegetables-inventory (+ (var-get vegetables-inventory) vegetables))
    (var-set dairy-inventory (+ (var-get dairy-inventory) dairy))
    (var-set fruits-inventory (+ (var-get fruits-inventory) fruits))
    (ok true)
  )
)

;; Distribution Functions
(define-public (distribute-ration (beneficiary principal))
  (let (
    (beneficiary-data (unwrap! (map-get? beneficiaries beneficiary) ERR-BENEFICIARY-NOT-FOUND))
    (household-size (get household-size beneficiary-data))
    (last-distribution (get last-distribution-block beneficiary-data))
    (cycle-duration (var-get distribution-cycle-duration))
    (grains-amount (calculate-ration-amount GRAINS-PER-PERSON household-size))
    (proteins-amount (calculate-ration-amount PROTEINS-PER-PERSON household-size))
    (vegetables-amount (calculate-ration-amount VEGETABLES-PER-PERSON household-size))
    (dairy-amount (calculate-ration-amount DAIRY-PER-PERSON household-size))
    (fruits-amount (calculate-ration-amount FRUITS-PER-PERSON household-size))
    (current-cycle-id (var-get current-cycle))
  )
    (asserts! (not (var-get system-paused)) ERR-SYSTEM-PAUSED)
    (asserts! (get is-active beneficiary-data) ERR-BENEFICIARY-INACTIVE)
    (asserts! (>= stacks-block-height (+ last-distribution cycle-duration)) ERR-DISTRIBUTION-TOO-SOON)
    (asserts! (check-inventory-sufficient grains-amount proteins-amount vegetables-amount dairy-amount fruits-amount) ERR-INSUFFICIENT-SUPPLY)
    
    (deduct-inventory grains-amount proteins-amount vegetables-amount dairy-amount fruits-amount)
    
    (map-set beneficiaries beneficiary (merge beneficiary-data {
      last-distribution-block: stacks-block-height,
      total-distributions-received: (+ (get total-distributions-received beneficiary-data) u1)
    }))
    
    (map-set distribution-history { beneficiary: beneficiary, cycle: current-cycle-id } {
      timestamp: stacks-block-height,
      grains: grains-amount,
      proteins: proteins-amount,
      vegetables: vegetables-amount,
      dairy: dairy-amount,
      fruits: fruits-amount
    })
    
    (var-set total-distributions (+ (var-get total-distributions) u1))
    (ok true)
  )
)

(define-public (emergency-distribution (beneficiary principal) (multiplier uint))
  (let (
    (beneficiary-data (unwrap! (map-get? beneficiaries beneficiary) ERR-BENEFICIARY-NOT-FOUND))
    (household-size (get household-size beneficiary-data))
    (grains-amount (* (calculate-ration-amount GRAINS-PER-PERSON household-size) multiplier))
    (proteins-amount (* (calculate-ration-amount PROTEINS-PER-PERSON household-size) multiplier))
    (vegetables-amount (* (calculate-ration-amount VEGETABLES-PER-PERSON household-size) multiplier))
    (dairy-amount (* (calculate-ration-amount DAIRY-PER-PERSON household-size) multiplier))
    (fruits-amount (* (calculate-ration-amount FRUITS-PER-PERSON household-size) multiplier))
    (current-cycle-id (var-get current-cycle))
  )
    (asserts! (is-administrator tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (get is-active beneficiary-data) ERR-BENEFICIARY-INACTIVE)
    (asserts! (and (> multiplier u0) (<= multiplier u5)) ERR-INVALID-AMOUNT)
    (asserts! (check-inventory-sufficient grains-amount proteins-amount vegetables-amount dairy-amount fruits-amount) ERR-INSUFFICIENT-SUPPLY)
    
    (deduct-inventory grains-amount proteins-amount vegetables-amount dairy-amount fruits-amount)
    
    (map-set beneficiaries beneficiary (merge beneficiary-data {
      last-distribution-block: stacks-block-height,
      total-distributions-received: (+ (get total-distributions-received beneficiary-data) u1)
    }))
    
    (map-set distribution-history { beneficiary: beneficiary, cycle: current-cycle-id } {
      timestamp: stacks-block-height,
      grains: grains-amount,
      proteins: proteins-amount,
      vegetables: vegetables-amount,
      dairy: dairy-amount,
      fruits: fruits-amount
    })
    
    (var-set total-distributions (+ (var-get total-distributions) u1))
    (ok true)
  )
)

;; Administrative Functions
(define-public (add-administrator (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-administrator new-admin)) ERR-ALREADY-ADMIN)
    (map-set administrators new-admin true)
    (ok true)
  )
)

(define-public (set-supply-manager (manager principal) (authorized bool))
  (begin
    (asserts! (is-administrator tx-sender) ERR-NOT-AUTHORIZED)
    (map-set supply-managers manager authorized)
    (ok true)
  )
)

(define-public (update-distribution-cycle (new-duration uint))
  (begin
    (asserts! (is-administrator tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (and (>= new-duration u86400) (<= new-duration u7776000)) ERR-INVALID-CYCLE)
    (var-set distribution-cycle-duration new-duration)
    (ok true)
  )
)

(define-public (advance-cycle)
  (begin
    (asserts! (is-administrator tx-sender) ERR-NOT-AUTHORIZED)
    (var-set current-cycle (+ (var-get current-cycle) u1))
    (ok (var-get current-cycle))
  )
)

(define-public (pause-system (paused bool))
  (begin
    (asserts! (is-administrator tx-sender) ERR-NOT-AUTHORIZED)
    (var-set system-paused paused)
    (ok true)
  )
)

;; Read-only Functions
(define-read-only (get-beneficiary-info (beneficiary principal))
  (map-get? beneficiaries beneficiary)
)

(define-read-only (get-distribution-record (beneficiary principal) (cycle uint))
  (map-get? distribution-history { beneficiary: beneficiary, cycle: cycle })
)

(define-read-only (get-inventory-status)
  {
    grains: (var-get grains-inventory),
    proteins: (var-get proteins-inventory),
    vegetables: (var-get vegetables-inventory),
    dairy: (var-get dairy-inventory),
    fruits: (var-get fruits-inventory)
  }
)

(define-read-only (get-total-distributed)
  {
    grains: (var-get total-grains-distributed),
    proteins: (var-get total-proteins-distributed),
    vegetables: (var-get total-vegetables-distributed),
    dairy: (var-get total-dairy-distributed),
    fruits: (var-get total-fruits-distributed)
  }
)

(define-read-only (get-system-stats)
  {
    total-beneficiaries: (var-get total-beneficiaries),
    total-distributions: (var-get total-distributions),
    current-cycle: (var-get current-cycle),
    system-paused: (var-get system-paused),
    cycle-duration: (var-get distribution-cycle-duration)
  }
)

(define-read-only (check-distribution-eligibility (beneficiary principal))
  (match (map-get? beneficiaries beneficiary)
    beneficiary-data
      (let (
        (last-distribution (get last-distribution-block beneficiary-data))
        (cycle-duration (var-get distribution-cycle-duration))
        (is-active (get is-active beneficiary-data))
      )
        (ok {
          eligible: (and is-active (>= stacks-block-height (+ last-distribution cycle-duration))),
          blocks-until-eligible: (if (>= stacks-block-height (+ last-distribution cycle-duration)) 
            u0 
            (- (+ last-distribution cycle-duration) stacks-block-height)),
          is-active: is-active
        })
      )
    ERR-BENEFICIARY-NOT-FOUND
  )
)

(define-read-only (check-minimum-threshold)
  {
    grains-low: (< (var-get grains-inventory) MINIMUM-INVENTORY-THRESHOLD),
    proteins-low: (< (var-get proteins-inventory) MINIMUM-INVENTORY-THRESHOLD),
    vegetables-low: (< (var-get vegetables-inventory) MINIMUM-INVENTORY-THRESHOLD),
    dairy-low: (< (var-get dairy-inventory) MINIMUM-INVENTORY-THRESHOLD),
    fruits-low: (< (var-get fruits-inventory) MINIMUM-INVENTORY-THRESHOLD)
  }
)

(define-read-only (is-admin (account principal))
  (is-administrator account)
)

(define-read-only (is-manager (account principal))
  (is-supply-manager account)
)

(define-read-only (get-contract-owner)
  CONTRACT-OWNER
)

;; title: food-ration-system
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

