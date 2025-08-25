;; phoenix-med-chronicle: Medical Record Management System
;; A sophisticated blockchain-based platform for secure healthcare data management

;; Primary system administrator designation
(define-constant registry-master tx-sender)

;; Operational error response codes
(define-constant ERR_PAYLOAD_EXCEEDS_LIMIT (err u304))
(define-constant ERR_AUTHENTICATION_FAILED (err u305))
(define-constant ERR_HEALTHCARE_ENTITY_UNKNOWN (err u306))
(define-constant ERR_INVALID_FORMAT_DETECTED (err u303))
(define-constant ERR_CLASSIFICATION_REJECTED (err u307))
(define-constant ERR_PERMISSION_DENIED (err u308))
(define-constant ERR_REQUIRES_ADMIN_RIGHTS (err u300))
(define-constant ERR_RECORD_NOT_FOUND (err u301))
(define-constant ERR_ENTRY_ALREADY_EXISTS (err u302))

;; Global tracking mechanisms
(define-data-var total-registry-entries uint u0)

;; Medical record authorization mapping
(define-map access-permissions
  { record-id: uint, accessor-principal: principal }
  { access-granted: bool }
)

;; Core medical record storage architecture
(define-map medical-records-vault
  { record-id: uint }
  {
    patient-code: (string-ascii 64),
    healthcare-entity: principal,
    data-size-bytes: uint,
    creation-block: uint,
    medical-notes: (string-ascii 128),
    classification-tags: (list 10 (string-ascii 32))
  }
)

;; Advanced category validation processor
(define-private (process-tag-validation (single-tag (string-ascii 32)))
  (and 
    (> (len single-tag) u0)
    (< (len single-tag) u33)
  )
)

;; Collection-wide tag validation system
(define-private (validate-tag-collection (tag-list (list 10 (string-ascii 32))))
  (and
    (> (len tag-list) u0)
    (<= (len tag-list) u10)
    (is-eq (len (filter process-tag-validation tag-list)) (len tag-list))
  )
)

;; Record existence verification mechanism
(define-private (record-exists-check (target-record-id uint))
  (is-some (map-get? medical-records-vault { record-id: target-record-id }))
)

;; Healthcare provider ownership validation
(define-private (verify-entity-ownership (target-record-id uint) (entity-principal principal))
  (match (map-get? medical-records-vault { record-id: target-record-id })
    record-data (is-eq (get healthcare-entity record-data) entity-principal)
    false
  )
)

;; Data volume retrieval utility
(define-private (extract-record-size (target-record-id uint))
  (default-to u0
    (get data-size-bytes
      (map-get? medical-records-vault { record-id: target-record-id })
    )
  )
)

;; Primary record creation interface
(define-public (create-medical-entry 
  (patient-identifier (string-ascii 64))
  (payload-size uint)
  (medical-summary (string-ascii 128))
  (category-tags (list 10 (string-ascii 32)))
)
  (let
    (
      (new-record-id (+ (var-get total-registry-entries) u1))
    )
    ;; Comprehensive input validation suite
    (asserts! (> (len patient-identifier) u0) ERR_INVALID_FORMAT_DETECTED)
    (asserts! (< (len patient-identifier) u65) ERR_INVALID_FORMAT_DETECTED)
    (asserts! (> payload-size u0) ERR_PAYLOAD_EXCEEDS_LIMIT)
    (asserts! (< payload-size u1000000000) ERR_PAYLOAD_EXCEEDS_LIMIT)
    (asserts! (> (len medical-summary) u0) ERR_INVALID_FORMAT_DETECTED)
    (asserts! (< (len medical-summary) u129) ERR_INVALID_FORMAT_DETECTED)
    (asserts! (validate-tag-collection category-tags) ERR_CLASSIFICATION_REJECTED)

    ;; Record insertion into primary vault
    (map-insert medical-records-vault
      { record-id: new-record-id }
      {
        patient-code: patient-identifier,
        healthcare-entity: tx-sender,
        data-size-bytes: payload-size,
        creation-block: block-height,
        medical-notes: medical-summary,
        classification-tags: category-tags
      }
    )

    ;; Initialize access permissions for creator
    (map-insert access-permissions
      { record-id: new-record-id, accessor-principal: tx-sender }
      { access-granted: true }
    )

    ;; Update global registry counter
    (var-set total-registry-entries new-record-id)
    (ok new-record-id)
  )
)

;; Healthcare entity reassignment functionality
(define-public (transfer-record-ownership (target-record-id uint) (destination-entity principal))
  (let
    (
      (current-record-data (unwrap! (map-get? medical-records-vault { record-id: target-record-id }) ERR_RECORD_NOT_FOUND))
    )
    ;; Ownership and existence validation
    (asserts! (record-exists-check target-record-id) ERR_RECORD_NOT_FOUND)
    (asserts! (is-eq (get healthcare-entity current-record-data) tx-sender) ERR_AUTHENTICATION_FAILED)

    ;; Execute ownership transfer
    (map-set medical-records-vault
      { record-id: target-record-id }
      (merge current-record-data { healthcare-entity: destination-entity })
    )
    (ok true)
  )
)

;; Classification tag retrieval service
(define-public (fetch-record-classifications (target-record-id uint))
  (let
    (
      (record-metadata (unwrap! (map-get? medical-records-vault { record-id: target-record-id }) ERR_RECORD_NOT_FOUND))
    )
    (ok (get classification-tags record-metadata))
  )
)

;; Healthcare entity identification service
(define-public (identify-record-entity (target-record-id uint))
  (let
    (
      (record-metadata (unwrap! (map-get? medical-records-vault { record-id: target-record-id }) ERR_RECORD_NOT_FOUND))
    )
    (ok (get healthcare-entity record-metadata))
  )
)

;; Creation timestamp query interface
(define-public (get-record-creation-time (target-record-id uint))
  (let
    (
      (record-metadata (unwrap! (map-get? medical-records-vault { record-id: target-record-id }) ERR_RECORD_NOT_FOUND))
    )
    (ok (get creation-block record-metadata))
  )
)

;; System-wide registry statistics
(define-public (get-total-entries-count)
  (ok (var-get total-registry-entries))
)

;; Data volume information retrieval
(define-public (fetch-record-data-volume (target-record-id uint))
  (let
    (
      (record-metadata (unwrap! (map-get? medical-records-vault { record-id: target-record-id }) ERR_RECORD_NOT_FOUND))
    )
    (ok (get data-size-bytes record-metadata))
  )
)

;; Medical summary extraction service
(define-public (extract-clinical-notes (target-record-id uint))
  (let
    (
      (record-metadata (unwrap! (map-get? medical-records-vault { record-id: target-record-id }) ERR_RECORD_NOT_FOUND))
    )
    (ok (get medical-notes record-metadata))
  )
)

;; Access permission verification system
(define-public (check-access-authorization (target-record-id uint) (requesting-principal principal))
  (let
    (
      (permission-data (unwrap! (map-get? access-permissions { record-id: target-record-id, accessor-principal: requesting-principal }) ERR_PERMISSION_DENIED))
    )
    (ok (get access-granted permission-data))
  )
)

;; Comprehensive record metadata modification interface
(define-public (modify-record-information 
  (target-record-id uint)
  (updated-patient-code (string-ascii 64))
  (updated-payload-size uint)
  (updated-medical-summary (string-ascii 128))
  (updated-category-tags (list 10 (string-ascii 32)))
)
  (let
    (
      (existing-record-data (unwrap! (map-get? medical-records-vault { record-id: target-record-id }) ERR_RECORD_NOT_FOUND))
    )
    ;; Authorization and validation checks
    (asserts! (record-exists-check target-record-id) ERR_RECORD_NOT_FOUND)
    (asserts! (is-eq (get healthcare-entity existing-record-data) tx-sender) ERR_AUTHENTICATION_FAILED)
    (asserts! (> (len updated-patient-code) u0) ERR_INVALID_FORMAT_DETECTED)
    (asserts! (< (len updated-patient-code) u65) ERR_INVALID_FORMAT_DETECTED)
    (asserts! (> updated-payload-size u0) ERR_PAYLOAD_EXCEEDS_LIMIT)
    (asserts! (< updated-payload-size u1000000000) ERR_PAYLOAD_EXCEEDS_LIMIT)
    (asserts! (> (len updated-medical-summary) u0) ERR_INVALID_FORMAT_DETECTED)
    (asserts! (< (len updated-medical-summary) u129) ERR_INVALID_FORMAT_DETECTED)
    (asserts! (validate-tag-collection updated-category-tags) ERR_CLASSIFICATION_REJECTED)

    ;; Execute comprehensive record update
    (map-set medical-records-vault
      { record-id: target-record-id }
      (merge existing-record-data { 
        patient-code: updated-patient-code, 
        data-size-bytes: updated-payload-size, 
        medical-notes: updated-medical-summary, 
        classification-tags: updated-category-tags 
      })
    )
    (ok true)
  )
)

