;; Smart Building Automation Contract
;; Optimizes heating, cooling, and lighting systems for energy efficiency

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-BUILDING-NOT-FOUND (err u101))
(define-constant ERR-INVALID-INPUT (err u102))
(define-constant ERR-SYSTEM-NOT-FOUND (err u103))
(define-constant ERR-ALREADY-EXISTS (err u104))

;; Data Variables
(define-data-var next-building-id uint u1)
(define-data-var contract-active bool true)

;; Data Maps
(define-map buildings
  { building-id: (string-ascii 50) }
  {
    owner: principal,
    address: (string-ascii 200),
    square-footage: uint,
    building-type: (string-ascii 50),
    registered-at: uint,
    active: bool
  }
)

(define-map hvac-systems
  { building-id: (string-ascii 50), system-id: (string-ascii 50) }
  {
    system-type: (string-ascii 20),
    target-temp: uint,
    current-temp: uint,
    efficiency-rating: uint,
    last-maintenance: uint,
    active: bool
  }
)

(define-map lighting-systems
  { building-id: (string-ascii 50), zone-id: (string-ascii 50) }
  {
    light-level: uint,
    occupancy-detected: bool,
    schedule-active: bool,
    energy-consumption: uint,
    last-updated: uint
  }
)

(define-map energy-consumption
  { building-id: (string-ascii 50), timestamp: uint }
  {
    hvac-usage: uint,
    lighting-usage: uint,
    total-usage: uint,
    efficiency-score: uint
  }
)

(define-map optimization-schedules
  { building-id: (string-ascii 50), schedule-id: (string-ascii 50) }
  {
    start-time: uint,
    end-time: uint,
    target-reduction: uint,
    system-adjustments: (string-ascii 500),
    active: bool
  }
)

;; Public Functions

;; Register a new building in the system
(define-public (register-building (building-id (string-ascii 50)) (address (string-ascii 200)) (square-footage uint) (building-type (string-ascii 50)))
  (let ((existing-building (map-get? buildings { building-id: building-id })))
    (asserts! (is-none existing-building) ERR-ALREADY-EXISTS)
    (asserts! (> square-footage u0) ERR-INVALID-INPUT)
    (asserts! (> (len building-id) u0) ERR-INVALID-INPUT)
    (map-set buildings
      { building-id: building-id }
      {
        owner: tx-sender,
        address: address,
        square-footage: square-footage,
        building-type: building-type,
        registered-at: block-height,
        active: true
      }
    )
    (ok building-id)
  )
)

;; Add HVAC system to building
(define-public (add-hvac-system (building-id (string-ascii 50)) (system-id (string-ascii 50)) (system-type (string-ascii 20)) (target-temp uint) (efficiency-rating uint))
  (let ((building (unwrap! (map-get? buildings { building-id: building-id }) ERR-BUILDING-NOT-FOUND)))
    (asserts! (is-eq (get owner building) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (and (>= target-temp u60) (<= target-temp u80)) ERR-INVALID-INPUT)
    (asserts! (and (>= efficiency-rating u1) (<= efficiency-rating u10)) ERR-INVALID-INPUT)
    (map-set hvac-systems
      { building-id: building-id, system-id: system-id }
      {
        system-type: system-type,
        target-temp: target-temp,
        current-temp: target-temp,
        efficiency-rating: efficiency-rating,
        last-maintenance: block-height,
        active: true
      }
    )
    (ok system-id)
  )
)

;; Add lighting zone to building
(define-public (add-lighting-zone (building-id (string-ascii 50)) (zone-id (string-ascii 50)) (initial-light-level uint))
  (let ((building (unwrap! (map-get? buildings { building-id: building-id }) ERR-BUILDING-NOT-FOUND)))
    (asserts! (is-eq (get owner building) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (<= initial-light-level u100) ERR-INVALID-INPUT)
    (map-set lighting-systems
      { building-id: building-id, zone-id: zone-id }
      {
        light-level: initial-light-level,
        occupancy-detected: false,
        schedule-active: false,
        energy-consumption: u0,
        last-updated: block-height
      }
    )
    (ok zone-id)
  )
)

;; Update HVAC system temperature
(define-public (update-hvac-temperature (building-id (string-ascii 50)) (system-id (string-ascii 50)) (new-target-temp uint) (current-temp uint))
  (let (
    (building (unwrap! (map-get? buildings { building-id: building-id }) ERR-BUILDING-NOT-FOUND))
    (hvac-system (unwrap! (map-get? hvac-systems { building-id: building-id, system-id: system-id }) ERR-SYSTEM-NOT-FOUND))
  )
    (asserts! (is-eq (get owner building) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (and (>= new-target-temp u60) (<= new-target-temp u80)) ERR-INVALID-INPUT)
    (map-set hvac-systems
      { building-id: building-id, system-id: system-id }
      (merge hvac-system {
        target-temp: new-target-temp,
        current-temp: current-temp
      })
    )
    (ok true)
  )
)

;; Update lighting system based on occupancy
(define-public (update-lighting-occupancy (building-id (string-ascii 50)) (zone-id (string-ascii 50)) (occupancy-detected bool))
  (let (
    (building (unwrap! (map-get? buildings { building-id: building-id }) ERR-BUILDING-NOT-FOUND))
    (lighting-system (unwrap! (map-get? lighting-systems { building-id: building-id, zone-id: zone-id }) ERR-SYSTEM-NOT-FOUND))
  )
    (asserts! (is-eq (get owner building) tx-sender) ERR-NOT-AUTHORIZED)
    (let ((new-light-level (if occupancy-detected u75 u25)))
      (map-set lighting-systems
        { building-id: building-id, zone-id: zone-id }
        (merge lighting-system {
          occupancy-detected: occupancy-detected,
          light-level: new-light-level,
          last-updated: block-height
        })
      )
    )
    (ok true)
  )
)

;; Record energy consumption data
(define-public (record-energy-consumption (building-id (string-ascii 50)) (hvac-usage uint) (lighting-usage uint))
  (let (
    (building (unwrap! (map-get? buildings { building-id: building-id }) ERR-BUILDING-NOT-FOUND))
    (total-usage (+ hvac-usage lighting-usage))
    (efficiency-score (calculate-efficiency-score total-usage (get square-footage building)))
  )
    (asserts! (is-eq (get owner building) tx-sender) ERR-NOT-AUTHORIZED)
    (map-set energy-consumption
      { building-id: building-id, timestamp: block-height }
      {
        hvac-usage: hvac-usage,
        lighting-usage: lighting-usage,
        total-usage: total-usage,
        efficiency-score: efficiency-score
      }
    )
    (ok efficiency-score)
  )
)

;; Create optimization schedule
(define-public (create-optimization-schedule (building-id (string-ascii 50)) (schedule-id (string-ascii 50)) (start-time uint) (end-time uint) (target-reduction uint) (system-adjustments (string-ascii 500)))
  (let ((building (unwrap! (map-get? buildings { building-id: building-id }) ERR-BUILDING-NOT-FOUND)))
    (asserts! (is-eq (get owner building) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (< start-time end-time) ERR-INVALID-INPUT)
    (asserts! (<= target-reduction u50) ERR-INVALID-INPUT)
    (map-set optimization-schedules
      { building-id: building-id, schedule-id: schedule-id }
      {
        start-time: start-time,
        end-time: end-time,
        target-reduction: target-reduction,
        system-adjustments: system-adjustments,
        active: true
      }
    )
    (ok schedule-id)
  )
)

;; Read-only Functions

;; Get building information
(define-read-only (get-building (building-id (string-ascii 50)))
  (map-get? buildings { building-id: building-id })
)

;; Get HVAC system information
(define-read-only (get-hvac-system (building-id (string-ascii 50)) (system-id (string-ascii 50)))
  (map-get? hvac-systems { building-id: building-id, system-id: system-id })
)

;; Get lighting system information
(define-read-only (get-lighting-system (building-id (string-ascii 50)) (zone-id (string-ascii 50)))
  (map-get? lighting-systems { building-id: building-id, zone-id: zone-id })
)

;; Get energy consumption data
(define-read-only (get-energy-consumption (building-id (string-ascii 50)) (timestamp uint))
  (map-get? energy-consumption { building-id: building-id, timestamp: timestamp })
)

;; Get optimization schedule
(define-read-only (get-optimization-schedule (building-id (string-ascii 50)) (schedule-id (string-ascii 50)))
  (map-get? optimization-schedules { building-id: building-id, schedule-id: schedule-id })
)

;; Private Functions

;; Calculate efficiency score based on usage and building size
(define-private (calculate-efficiency-score (total-usage uint) (square-footage uint))
  (let ((usage-per-sqft (/ total-usage square-footage)))
    (if (<= usage-per-sqft u10)
      u100
      (if (<= usage-per-sqft u20)
        u80
        (if (<= usage-per-sqft u30)
          u60
          u40
        )
      )
    )
  )
)
