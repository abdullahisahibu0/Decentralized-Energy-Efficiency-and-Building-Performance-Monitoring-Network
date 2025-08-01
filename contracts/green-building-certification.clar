;; Green Building Certification Contract
;; Tracks LEED and other sustainability certifications for buildings

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u300))
(define-constant ERR-CERTIFICATION-NOT-FOUND (err u301))
(define-constant ERR-INVALID-INPUT (err u302))
(define-constant ERR-ALREADY-CERTIFIED (err u303))
(define-constant ERR-EXPIRED-CERTIFICATION (err u304))

;; Data Variables
(define-data-var next-certification-id uint u1)
(define-data-var certification-fee uint u1000000) ;; 1 STX in microSTX

;; Data Maps
(define-map building-certifications
  { building-id: (string-ascii 50), certification-type: (string-ascii 20) }
  {
    certification-id: uint,
    level: (string-ascii 20),
    points-earned: uint,
    points-required: uint,
    issued-date: uint,
    expiry-date: uint,
    certifying-body: (string-ascii 100),
    certificate-hash: (string-ascii 64),
    active: bool
  }
)

(define-map certification-standards
  { certification-type: (string-ascii 20), level: (string-ascii 20) }
  {
    points-required: uint,
    validity-period: uint,
    renewal-required: bool,
    fee-multiplier: uint
  }
)

(define-map certification-criteria
  { certification-type: (string-ascii 20), category: (string-ascii 50) }
  {
    max-points: uint,
    required-points: uint,
    description: (string-ascii 200),
    verification-required: bool
  }
)

(define-map building-performance-data
  { building-id: (string-ascii 50) }
  {
    energy-efficiency-score: uint,
    water-efficiency-score: uint,
    indoor-air-quality-score: uint,
    materials-sustainability-score: uint,
    innovation-score: uint,
    last-updated: uint
  }
)

(define-map certification-applications
  { application-id: uint }
  {
    building-id: (string-ascii 50),
    applicant: principal,
    certification-type: (string-ascii 20),
    target-level: (string-ascii 20),
    submitted-date: uint,
    status: (string-ascii 20),
    reviewer: (optional principal),
    documentation-hash: (string-ascii 64)
  }
)

(define-map authorized-certifiers
  { certifier: principal }
  {
    organization: (string-ascii 100),
    certification-types: (list 10 (string-ascii 20)),
    active: bool,
    certifications-issued: uint
  }
)

;; Public Functions

;; Initialize certification standards
(define-public (initialize-standards)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

    ;; LEED Standards
    (map-set certification-standards
      { certification-type: "LEED", level: "Certified" }
      { points-required: u40, validity-period: u262800, renewal-required: true, fee-multiplier: u1 }
    )
    (map-set certification-standards
      { certification-type: "LEED", level: "Silver" }
      { points-required: u50, validity-period: u262800, renewal-required: true, fee-multiplier: u2 }
    )
    (map-set certification-standards
      { certification-type: "LEED", level: "Gold" }
      { points-required: u60, validity-period: u262800, renewal-required: true, fee-multiplier: u3 }
    )
    (map-set certification-standards
      { certification-type: "LEED", level: "Platinum" }
      { points-required: u80, validity-period: u262800, renewal-required: true, fee-multiplier: u4 }
    )

    ;; BREEAM Standards
    (map-set certification-standards
      { certification-type: "BREEAM", level: "Pass" }
      { points-required: u30, validity-period: u262800, renewal-required: true, fee-multiplier: u1 }
    )
    (map-set certification-standards
      { certification-type: "BREEAM", level: "Good" }
      { points-required: u45, validity-period: u262800, renewal-required: true, fee-multiplier: u2 }
    )
    (map-set certification-standards
      { certification-type: "BREEAM", level: "Very Good" }
      { points-required: u55, validity-period: u262800, renewal-required: true, fee-multiplier: u3 }
    )
    (map-set certification-standards
      { certification-type: "BREEAM", level: "Excellent" }
      { points-required: u70, validity-period: u262800, renewal-required: true, fee-multiplier: u4 }
    )

    (ok true)
  )
)

;; Register as authorized certifier
(define-public (register-certifier (organization (string-ascii 100)) (certification-types (list 10 (string-ascii 20))))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (map-set authorized-certifiers
      { certifier: tx-sender }
      {
        organization: organization,
        certification-types: certification-types,
        active: true,
        certifications-issued: u0
      }
    )
    (ok tx-sender)
  )
)

;; Submit certification application
(define-public (submit-certification-application (building-id (string-ascii 50)) (certification-type (string-ascii 20)) (target-level (string-ascii 20)) (documentation-hash (string-ascii 64)))
  (let ((application-id (var-get next-certification-id)))
    (asserts! (> (len building-id) u0) ERR-INVALID-INPUT)
    (asserts! (is-some (map-get? certification-standards { certification-type: certification-type, level: target-level })) ERR-INVALID-INPUT)

    (map-set certification-applications
      { application-id: application-id }
      {
        building-id: building-id,
        applicant: tx-sender,
        certification-type: certification-type,
        target-level: target-level,
        submitted-date: block-height,
        status: "submitted",
        reviewer: none,
        documentation-hash: documentation-hash
      }
    )

    (var-set next-certification-id (+ application-id u1))
    (ok application-id)
  )
)

;; Update building performance data
(define-public (update-building-performance (building-id (string-ascii 50)) (energy-score uint) (water-score uint) (air-quality-score uint) (materials-score uint) (innovation-score uint))
  (begin
    (asserts! (and (<= energy-score u100) (<= water-score u100) (<= air-quality-score u100) (<= materials-score u100) (<= innovation-score u100)) ERR-INVALID-INPUT)

    (map-set building-performance-data
      { building-id: building-id }
      {
        energy-efficiency-score: energy-score,
        water-efficiency-score: water-score,
        indoor-air-quality-score: air-quality-score,
        materials-sustainability-score: materials-score,
        innovation-score: innovation-score,
        last-updated: block-height
      }
    )
    (ok true)
  )
)

;; Issue certification
(define-public (issue-certification (application-id uint) (points-earned uint) (certificate-hash (string-ascii 64)))
  (let (
    (application (unwrap! (map-get? certification-applications { application-id: application-id }) ERR-CERTIFICATION-NOT-FOUND))
    (standards (unwrap! (map-get? certification-standards { certification-type: (get certification-type application), level: (get target-level application) }) ERR-INVALID-INPUT))
    (certifier-info (unwrap! (map-get? authorized-certifiers { certifier: tx-sender }) ERR-NOT-AUTHORIZED))
  )
    (asserts! (get active certifier-info) ERR-NOT-AUTHORIZED)
    (asserts! (>= points-earned (get points-required standards)) ERR-INVALID-INPUT)

    (map-set building-certifications
      { building-id: (get building-id application), certification-type: (get certification-type application) }
      {
        certification-id: application-id,
        level: (get target-level application),
        points-earned: points-earned,
        points-required: (get points-required standards),
        issued-date: block-height,
        expiry-date: (+ block-height (get validity-period standards)),
        certifying-body: (get organization certifier-info),
        certificate-hash: certificate-hash,
        active: true
      }
    )

    ;; Update application status
    (map-set certification-applications
      { application-id: application-id }
      (merge application {
        status: "approved",
        reviewer: (some tx-sender)
      })
    )

    ;; Update certifier stats
    (map-set authorized-certifiers
      { certifier: tx-sender }
      (merge certifier-info {
        certifications-issued: (+ (get certifications-issued certifier-info) u1)
      })
    )

    (ok application-id)
  )
)

;; Renew certification
(define-public (renew-certification (building-id (string-ascii 50)) (certification-type (string-ascii 20)) (new-points-earned uint) (new-certificate-hash (string-ascii 64)))
  (let (
    (existing-cert (unwrap! (map-get? building-certifications { building-id: building-id, certification-type: certification-type }) ERR-CERTIFICATION-NOT-FOUND))
    (standards (unwrap! (map-get? certification-standards { certification-type: certification-type, level: (get level existing-cert) }) ERR-INVALID-INPUT))
    (certifier-info (unwrap! (map-get? authorized-certifiers { certifier: tx-sender }) ERR-NOT-AUTHORIZED))
  )
    (asserts! (get active certifier-info) ERR-NOT-AUTHORIZED)
    (asserts! (>= new-points-earned (get points-required standards)) ERR-INVALID-INPUT)

    (map-set building-certifications
      { building-id: building-id, certification-type: certification-type }
      (merge existing-cert {
        points-earned: new-points-earned,
        issued-date: block-height,
        expiry-date: (+ block-height (get validity-period standards)),
        certificate-hash: new-certificate-hash
      })
    )
    (ok true)
  )
)

;; Read-only Functions

;; Get building certification
(define-read-only (get-building-certification (building-id (string-ascii 50)) (certification-type (string-ascii 20)))
  (map-get? building-certifications { building-id: building-id, certification-type: certification-type })
)

;; Get certification standards
(define-read-only (get-certification-standards (certification-type (string-ascii 20)) (level (string-ascii 20)))
  (map-get? certification-standards { certification-type: certification-type, level: level })
)

;; Get building performance data
(define-read-only (get-building-performance (building-id (string-ascii 50)))
  (map-get? building-performance-data { building-id: building-id })
)

;; Get certification application
(define-read-only (get-certification-application (application-id uint))
  (map-get? certification-applications { application-id: application-id })
)

;; Get certifier information
(define-read-only (get-certifier-info (certifier principal))
  (map-get? authorized-certifiers { certifier: certifier })
)

;; Check if certification is valid
(define-read-only (is-certification-valid (building-id (string-ascii 50)) (certification-type (string-ascii 20)))
  (match (map-get? building-certifications { building-id: building-id, certification-type: certification-type })
    certification (and (get active certification) (< block-height (get expiry-date certification)))
    false
  )
)

;; Calculate total certification points
(define-read-only (calculate-total-points (building-id (string-ascii 50)))
  (match (map-get? building-performance-data { building-id: building-id })
    performance (+
      (get energy-efficiency-score performance)
      (get water-efficiency-score performance)
      (get indoor-air-quality-score performance)
      (get materials-sustainability-score performance)
      (get innovation-score performance)
    )
    u0
  )
)

;; Private Functions

;; Calculate certification fee
(define-private (calculate-certification-fee (certification-type (string-ascii 20)) (level (string-ascii 20)))
  (match (map-get? certification-standards { certification-type: certification-type, level: level })
    standards (* (var-get certification-fee) (get fee-multiplier standards))
    (var-get certification-fee)
  )
)
