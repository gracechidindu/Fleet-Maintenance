;; Automated Fleet Maintenance Scheduling Smart Contract
;; This contract manages vehicle maintenance scheduling based on usage data

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-VEHICLE-NOT-FOUND (err u101))
(define-constant ERR-INVALID-VEHICLE-DATA (err u102))
(define-constant ERR-MAINTENANCE-NOT-FOUND (err u103))
(define-constant ERR-INVALID-MAINTENANCE-DATA (err u104))
(define-constant ERR-ALREADY-EXISTS (err u105))
(define-constant ERR-INVALID-THRESHOLD (err u106))
(define-constant ERR-MAINTENANCE-ALREADY-COMPLETED (err u107))
(define-constant ERR-INVALID-DATE (err u108))
(define-constant ERR-VEHICLE-IN-MAINTENANCE (err u109))
(define-constant ERR-INVALID-STATUS (err u110))
(define-constant ERR-INVALID-ID (err u111))
(define-constant ERR-INVALID-MILEAGE (err u112))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Constants for validation
(define-constant MAX-VEHICLE-ID u1000000)
(define-constant MAX-MAINTENANCE-ID u1000000)
(define-constant MAX-MILEAGE u10000000)
(define-constant MIN-YEAR u1900)
(define-constant MAX-YEAR u2030)

;; Data maps
(define-map vehicles
  { vehicle-id: uint }
  {
    owner: principal,
    make: (string-ascii 50),
    model: (string-ascii 50),
    year: uint,
    current-mileage: uint,
    last-maintenance-date: uint,
    last-maintenance-mileage: uint,
    maintenance-interval-miles: uint,
    maintenance-interval-days: uint,
    status: (string-ascii 20),
    created-at: uint
  }
)

(define-map maintenance-records
  { maintenance-id: uint }
  {
    vehicle-id: uint,
    maintenance-type: (string-ascii 50),
    scheduled-date: uint,
    completed-date: (optional uint),
    mileage-at-maintenance: uint,
    cost: uint,
    notes: (string-ascii 500),
    status: (string-ascii 20),
    created-at: uint
  }
)

(define-map maintenance-thresholds
  { maintenance-type: (string-ascii 50) }
  {
    default-interval-miles: uint,
    default-interval-days: uint,
    priority-level: uint
  }
)

;; Data variables
(define-data-var next-vehicle-id uint u1)
(define-data-var next-maintenance-id uint u1)

;; Input validation helper functions
(define-private (is-valid-vehicle-id (vehicle-id uint))
  (and (> vehicle-id u0) (<= vehicle-id MAX-VEHICLE-ID))
)

(define-private (is-valid-maintenance-id (maintenance-id uint))
  (and (> maintenance-id u0) (<= maintenance-id MAX-MAINTENANCE-ID))
)

(define-private (is-valid-mileage (mileage uint))
  (<= mileage MAX-MILEAGE)
)

(define-private (is-valid-year (year uint))
  (and (>= year MIN-YEAR) (<= year MAX-YEAR))
)

(define-private (is-valid-status (status (string-ascii 20)))
  (or (is-eq status "active") 
      (is-eq status "maintenance") 
      (is-eq status "inactive"))
)

;; Initialize default maintenance thresholds
(define-private (initialize-thresholds)
  (begin
    (map-set maintenance-thresholds
      { maintenance-type: "oil-change" }
      { default-interval-miles: u5000, default-interval-days: u90, priority-level: u1 }
    )
    (map-set maintenance-thresholds
      { maintenance-type: "tire-rotation" }
      { default-interval-miles: u7500, default-interval-days: u180, priority-level: u2 }
    )
    (map-set maintenance-thresholds
      { maintenance-type: "brake-inspection" }
      { default-interval-miles: u12000, default-interval-days: u365, priority-level: u1 }
    )
    (map-set maintenance-thresholds
      { maintenance-type: "transmission-service" }
      { default-interval-miles: u30000, default-interval-days: u730, priority-level: u2 }
    )
    (ok true)
  )
)

;; Vehicle management functions
(define-public (register-vehicle 
  (make (string-ascii 50))
  (model (string-ascii 50))
  (year uint)
  (current-mileage uint)
  (maintenance-interval-miles uint)
  (maintenance-interval-days uint))
  (let ((vehicle-id (var-get next-vehicle-id)))
    ;; Input validation
    (asserts! (> (len make) u0) ERR-INVALID-VEHICLE-DATA)
    (asserts! (> (len model) u0) ERR-INVALID-VEHICLE-DATA)
    (asserts! (is-valid-year year) ERR-INVALID-VEHICLE-DATA)
    (asserts! (is-valid-mileage current-mileage) ERR-INVALID-MILEAGE)
    (asserts! (> maintenance-interval-miles u0) ERR-INVALID-THRESHOLD)
    (asserts! (> maintenance-interval-days u0) ERR-INVALID-THRESHOLD)
    (asserts! (<= maintenance-interval-miles u100000) ERR-INVALID-THRESHOLD)
    (asserts! (<= maintenance-interval-days u3650) ERR-INVALID-THRESHOLD)
    
    (map-set vehicles
      { vehicle-id: vehicle-id }
      {
        owner: tx-sender,
        make: make,
        model: model,
        year: year,
        current-mileage: current-mileage,
        last-maintenance-date: u0,
        last-maintenance-mileage: u0,
        maintenance-interval-miles: maintenance-interval-miles,
        maintenance-interval-days: maintenance-interval-days,
        status: "active",
        created-at: block-height
      }
    )
    
    (var-set next-vehicle-id (+ vehicle-id u1))
    (ok vehicle-id)
  )
)

(define-public (update-vehicle-mileage (vehicle-id uint) (new-mileage uint))
  (begin
    ;; Input validation
    (asserts! (is-valid-vehicle-id vehicle-id) ERR-INVALID-ID)
    (asserts! (is-valid-mileage new-mileage) ERR-INVALID-MILEAGE)
    
    (let ((vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) ERR-VEHICLE-NOT-FOUND)))
      (asserts! (is-eq (get owner vehicle) tx-sender) ERR-NOT-AUTHORIZED)
      (asserts! (>= new-mileage (get current-mileage vehicle)) ERR-INVALID-VEHICLE-DATA)
      
      (map-set vehicles
        { vehicle-id: vehicle-id }
        (merge vehicle { current-mileage: new-mileage })
      )
      
      ;; Check if maintenance is needed after mileage update
      (try! (check-and-schedule-maintenance vehicle-id))
      (ok true)
    )
  )
)

(define-public (update-vehicle-status (vehicle-id uint) (new-status (string-ascii 20)))
  (begin
    ;; Input validation
    (asserts! (is-valid-vehicle-id vehicle-id) ERR-INVALID-ID)
    (asserts! (is-valid-status new-status) ERR-INVALID-STATUS)
    
    (let ((vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) ERR-VEHICLE-NOT-FOUND)))
      (asserts! (or (is-eq tx-sender (get owner vehicle)) (is-eq tx-sender CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
      
      (map-set vehicles
        { vehicle-id: vehicle-id }
        (merge vehicle { status: new-status })
      )
      (ok true)
    )
  )
)

;; Maintenance scheduling functions
(define-private (check-and-schedule-maintenance (vehicle-id uint))
  (begin
    ;; Input validation (vehicle-id already validated in calling function)
    (let ((vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) ERR-VEHICLE-NOT-FOUND)))
      (let (
        (miles-since-maintenance (- (get current-mileage vehicle) (get last-maintenance-mileage vehicle)))
        (days-since-maintenance (- block-height (get last-maintenance-date vehicle)))
      )
        (if (or 
              (>= miles-since-maintenance (get maintenance-interval-miles vehicle))
              (>= days-since-maintenance (get maintenance-interval-days vehicle)))
          (match (schedule-maintenance vehicle-id "routine-maintenance" (+ block-height u10))
            success (ok true)
            error (ok true)
          )
          (ok true)
        )
      )
    )
  )
)

(define-public (schedule-maintenance 
  (vehicle-id uint)
  (maintenance-type (string-ascii 50))
  (scheduled-date uint))
  (begin
    ;; Input validation
    (asserts! (is-valid-vehicle-id vehicle-id) ERR-INVALID-ID)
    (asserts! (> (len maintenance-type) u0) ERR-INVALID-MAINTENANCE-DATA)
    (asserts! (<= (len maintenance-type) u50) ERR-INVALID-MAINTENANCE-DATA)
    (asserts! (> scheduled-date block-height) ERR-INVALID-DATE)
    
    (let (
      (vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) ERR-VEHICLE-NOT-FOUND))
      (maintenance-id (var-get next-maintenance-id))
    )
      (asserts! (or (is-eq tx-sender (get owner vehicle)) (is-eq tx-sender CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
      (asserts! (not (is-eq (get status vehicle) "maintenance")) ERR-VEHICLE-IN-MAINTENANCE)
      
      (map-set maintenance-records
        { maintenance-id: maintenance-id }
        {
          vehicle-id: vehicle-id,
          maintenance-type: maintenance-type,
          scheduled-date: scheduled-date,
          completed-date: none,
          mileage-at-maintenance: (get current-mileage vehicle),
          cost: u0,
          notes: "",
          status: "scheduled",
          created-at: block-height
        }
      )
      
      (var-set next-maintenance-id (+ maintenance-id u1))
      (ok maintenance-id)
    )
  )
)

(define-public (complete-maintenance 
  (maintenance-id uint)
  (cost uint)
  (notes (string-ascii 500)))
  (begin
    ;; Input validation
    (asserts! (is-valid-maintenance-id maintenance-id) ERR-INVALID-ID)
    (asserts! (<= cost u1000000) ERR-INVALID-MAINTENANCE-DATA)
    (asserts! (<= (len notes) u500) ERR-INVALID-MAINTENANCE-DATA)
    
    (let (
      (maintenance (unwrap! (map-get? maintenance-records { maintenance-id: maintenance-id }) ERR-MAINTENANCE-NOT-FOUND))
      (vehicle (unwrap! (map-get? vehicles { vehicle-id: (get vehicle-id maintenance) }) ERR-VEHICLE-NOT-FOUND))
    )
      (asserts! (or (is-eq tx-sender (get owner vehicle)) (is-eq tx-sender CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
      (asserts! (is-eq (get status maintenance) "scheduled") ERR-MAINTENANCE-ALREADY-COMPLETED)
      
      ;; Update maintenance record
      (map-set maintenance-records
        { maintenance-id: maintenance-id }
        (merge maintenance {
          completed-date: (some block-height),
          cost: cost,
          notes: notes,
          status: "completed"
        })
      )
      
      ;; Update vehicle's last maintenance info
      (map-set vehicles
        { vehicle-id: (get vehicle-id maintenance) }
        (merge vehicle {
          last-maintenance-date: block-height,
          last-maintenance-mileage: (get current-mileage vehicle),
          status: "active"
        })
      )
      
      (ok true)
    )
  )
)

(define-public (cancel-maintenance (maintenance-id uint))
  (begin
    ;; Input validation
    (asserts! (is-valid-maintenance-id maintenance-id) ERR-INVALID-ID)
    
    (let (
      (maintenance (unwrap! (map-get? maintenance-records { maintenance-id: maintenance-id }) ERR-MAINTENANCE-NOT-FOUND))
      (vehicle (unwrap! (map-get? vehicles { vehicle-id: (get vehicle-id maintenance) }) ERR-VEHICLE-NOT-FOUND))
    )
      (asserts! (or (is-eq tx-sender (get owner vehicle)) (is-eq tx-sender CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
      (asserts! (is-eq (get status maintenance) "scheduled") ERR-MAINTENANCE-ALREADY-COMPLETED)
      
      (map-set maintenance-records
        { maintenance-id: maintenance-id }
        (merge maintenance { status: "cancelled" })
      )
      (ok true)
    )
  )
)

;; Threshold management functions
(define-public (set-maintenance-threshold 
  (maintenance-type (string-ascii 50))
  (interval-miles uint)
  (interval-days uint)
  (priority-level uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (> (len maintenance-type) u0) ERR-INVALID-MAINTENANCE-DATA)
    (asserts! (<= (len maintenance-type) u50) ERR-INVALID-MAINTENANCE-DATA)
    (asserts! (> interval-miles u0) ERR-INVALID-THRESHOLD)
    (asserts! (> interval-days u0) ERR-INVALID-THRESHOLD)
    (asserts! (<= interval-miles u200000) ERR-INVALID-THRESHOLD)
    (asserts! (<= interval-days u7300) ERR-INVALID-THRESHOLD)
    (asserts! (<= priority-level u5) ERR-INVALID-THRESHOLD)
    
    (map-set maintenance-thresholds
      { maintenance-type: maintenance-type }
      {
        default-interval-miles: interval-miles,
        default-interval-days: interval-days,
        priority-level: priority-level
      }
    )
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-vehicle-info (vehicle-id uint))
  (if (is-valid-vehicle-id vehicle-id)
    (map-get? vehicles { vehicle-id: vehicle-id })
    none
  )
)

(define-read-only (get-maintenance-record (maintenance-id uint))
  (if (is-valid-maintenance-id maintenance-id)
    (map-get? maintenance-records { maintenance-id: maintenance-id })
    none
  )
)

(define-read-only (get-maintenance-threshold (maintenance-type (string-ascii 50)))
  (if (and (> (len maintenance-type) u0) (<= (len maintenance-type) u50))
    (map-get? maintenance-thresholds { maintenance-type: maintenance-type })
    none
  )
)

(define-read-only (is-maintenance-due (vehicle-id uint))
  (if (is-valid-vehicle-id vehicle-id)
    (match (map-get? vehicles { vehicle-id: vehicle-id })
      vehicle
      (let (
        (miles-since-maintenance (- (get current-mileage vehicle) (get last-maintenance-mileage vehicle)))
        (days-since-maintenance (- block-height (get last-maintenance-date vehicle)))
      )
        (or 
          (>= miles-since-maintenance (get maintenance-interval-miles vehicle))
          (>= days-since-maintenance (get maintenance-interval-days vehicle))
        )
      )
      false
    )
    false
  )
)

(define-read-only (get-vehicles-needing-maintenance)
  (ok "Use off-chain indexing to query vehicles needing maintenance")
)

(define-read-only (get-vehicle-maintenance-history (vehicle-id uint))
  (if (is-valid-vehicle-id vehicle-id)
    (ok "Use off-chain indexing to query maintenance history")
    ERR-INVALID-ID
  )
)

(define-read-only (calculate-maintenance-cost-estimate (vehicle-id uint) (maintenance-type (string-ascii 50)))
  (if (and (is-valid-vehicle-id vehicle-id) (> (len maintenance-type) u0) (<= (len maintenance-type) u50))
    (match (map-get? vehicles { vehicle-id: vehicle-id })
      vehicle
      (match (map-get? maintenance-thresholds { maintenance-type: maintenance-type })
        threshold
        (let ((base-cost (if (is-eq maintenance-type "oil-change") u50
                            (if (is-eq maintenance-type "tire-rotation") u80
                               (if (is-eq maintenance-type "brake-inspection") u150
                                  (if (is-eq maintenance-type "transmission-service") u300 u100))))))
          (ok base-cost))
        (ok u100))
      ERR-VEHICLE-NOT-FOUND)
    ERR-INVALID-ID
  )
)

;; Initialize the contract
(initialize-thresholds)