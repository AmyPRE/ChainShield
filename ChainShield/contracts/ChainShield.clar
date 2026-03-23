;; ============================================================
;; ChainShield - AI Smart Contract Auditor Registry
;; Built on Stacks (Clarity 4) | Bitcoin-secured
;; ============================================================
;;
;; This contract serves as the on-chain registry for ChainShield.
;; It allows:
;;   - Registering contracts submitted for audit
;;   - Storing AI-generated audit reports on-chain
;;   - Tracking vulnerability severity scores
;;   - Managing auditor roles (owner + approved AI agents)
;;   - Allowing contract owners to acknowledge/dispute findings
;; ============================================================


;; ============================================================
;; CONSTANTS
;; ============================================================

(define-constant SHIELD-OWNER tx-sender)

(define-constant ERR-SHIELD-NOT-AUTHORIZED      (err u100))
(define-constant ERR-SHIELD-ALREADY-REGISTERED  (err u101))
(define-constant ERR-SHIELD-NOT-FOUND           (err u102))
(define-constant ERR-SHIELD-INVALID-SEVERITY    (err u103))
(define-constant ERR-SHIELD-AUDIT-EXISTS        (err u104))
(define-constant ERR-SHIELD-INVALID-STATUS      (err u105))


;; ============================================================
;; DATA MAPS & VARS
;; ============================================================

;; Approved AI auditor agents (principals allowed to submit reports)
(define-map shield-approved-auditors principal bool)

;; Registry of submitted contracts awaiting or having received audits
;; Key: shield-contract-id (uint, auto-incremented)
(define-map shield-contract-registry
  { shield-contract-id: uint }
  {
    shield-submitter:      principal,          ;; who submitted the contract for audit
    shield-contract-name:  (string-ascii 64),
    shield-contract-hash:  (buff 32),          ;; sha256 hash of the contract source
    shield-submitted-at:   uint,               ;; burn-block-height at submission
    shield-audit-status:   (string-ascii 16)   ;; "pending" | "completed" | "disputed"
  }
)

;; Audit reports submitted by approved AI agents
;; Key: shield-contract-id
(define-map shield-audit-reports
  { shield-contract-id: uint }
  {
    shield-auditor:         principal,
    shield-severity-score:  uint,              ;; 0 (clean) to 100 (critical)
    shield-vuln-count:      uint,              ;; total vulnerabilities found
    shield-critical-count:  uint,
    shield-high-count:      uint,
    shield-medium-count:    uint,
    shield-low-count:       uint,
    shield-report-cid:      (string-ascii 128), ;; IPFS CID pointing to full AI report
    shield-audited-at:      uint               ;; burn-block-height at audit submission
  }
)

;; Disputes raised by contract submitters
(define-map shield-audit-disputes
  { shield-contract-id: uint }
  {
    shield-raised-by:   principal,
    shield-reason:      (string-ascii 256),
    shield-raised-at:   uint
  }
)

;; Auto-increment counter for contract IDs
(define-data-var shield-contract-id-nonce uint u0)

;; Total audits completed
(define-data-var shield-total-audits-completed uint u0)


;; ============================================================
;; PRIVATE HELPERS
;; ============================================================

(define-private (is-shield-owner)
  (is-eq tx-sender SHIELD-OWNER)
)

(define-private (is-shield-approved-auditor)
  (default-to false (map-get? shield-approved-auditors tx-sender))
)

(define-private (next-shield-contract-id)
  (let ((current (var-get shield-contract-id-nonce)))
    (var-set shield-contract-id-nonce (+ current u1))
    current
  )
)

;; Severity score must be 0-100
(define-private (shield-valid-severity (score uint))
  (<= score u100)
)


;; ============================================================
;; ADMIN FUNCTIONS
;; ============================================================

;; Add an approved AI auditor agent
(define-public (shield-add-auditor (auditor principal))
  (begin
    (asserts! (is-shield-owner) ERR-SHIELD-NOT-AUTHORIZED)
    (map-set shield-approved-auditors auditor true)
    (ok true)
  )
)

;; Remove an approved AI auditor agent
(define-public (shield-remove-auditor (auditor principal))
  (begin
    (asserts! (is-shield-owner) ERR-SHIELD-NOT-AUTHORIZED)
    (map-delete shield-approved-auditors auditor)
    (ok true)
  )
)


;; ============================================================
;; CORE PUBLIC FUNCTIONS
;; ============================================================

;; Submit a contract for auditing
;; Anyone can submit a contract; they provide the name and source hash
(define-public (shield-submit-contract
    (shield-contract-name (string-ascii 64))
    (shield-contract-hash (buff 32)))
  (let ((new-id (next-shield-contract-id)))
    (map-set shield-contract-registry
      { shield-contract-id: new-id }
      {
        shield-submitter:      tx-sender,
        shield-contract-name:  shield-contract-name,
        shield-contract-hash:  shield-contract-hash,
        shield-submitted-at:   burn-block-height,
        shield-audit-status:   "pending"
      }
    )
    (ok new-id)
  )
)

;; Submit an AI-generated audit report for a registered contract
;; Only approved auditor agents can call this
(define-public (shield-submit-audit-report
    (shield-contract-id     uint)
    (shield-severity-score  uint)
    (shield-vuln-count      uint)
    (shield-critical-count  uint)
    (shield-high-count      uint)
    (shield-medium-count    uint)
    (shield-low-count       uint)
    (shield-report-cid      (string-ascii 128)))
  (begin
    (asserts! (is-shield-approved-auditor) ERR-SHIELD-NOT-AUTHORIZED)
    (asserts! (shield-valid-severity shield-severity-score) ERR-SHIELD-INVALID-SEVERITY)
    (asserts! (is-some (map-get? shield-contract-registry { shield-contract-id: shield-contract-id })) ERR-SHIELD-NOT-FOUND)
    (asserts! (is-none (map-get? shield-audit-reports { shield-contract-id: shield-contract-id })) ERR-SHIELD-AUDIT-EXISTS)

    ;; Store the report
    (map-set shield-audit-reports
      { shield-contract-id: shield-contract-id }
      {
        shield-auditor:         tx-sender,
        shield-severity-score:  shield-severity-score,
        shield-vuln-count:      shield-vuln-count,
        shield-critical-count:  shield-critical-count,
        shield-high-count:      shield-high-count,
        shield-medium-count:    shield-medium-count,
        shield-low-count:       shield-low-count,
        shield-report-cid:      shield-report-cid,
        shield-audited-at:      burn-block-height
      }
    )

    ;; Update the contract status to "completed"
    (map-set shield-contract-registry
      { shield-contract-id: shield-contract-id }
      (merge (unwrap-panic (map-get? shield-contract-registry { shield-contract-id: shield-contract-id }))
             { shield-audit-status: "completed" })
    )

    ;; Increment global audit counter
    (var-set shield-total-audits-completed (+ (var-get shield-total-audits-completed) u1))

    (ok true)
  )
)

;; Contract submitter raises a dispute against an audit result
(define-public (shield-raise-dispute
    (shield-contract-id uint)
    (shield-reason (string-ascii 256)))
  (let (
    (entry (unwrap! (map-get? shield-contract-registry { shield-contract-id: shield-contract-id }) ERR-SHIELD-NOT-FOUND))
  )
    ;; Only the original submitter can dispute
    (asserts! (is-eq tx-sender (get shield-submitter entry)) ERR-SHIELD-NOT-AUTHORIZED)
    ;; Audit must be completed to dispute
    (asserts! (is-eq (get shield-audit-status entry) "completed") ERR-SHIELD-INVALID-STATUS)

    (map-set shield-audit-disputes
      { shield-contract-id: shield-contract-id }
      {
        shield-raised-by:   tx-sender,
        shield-reason:      shield-reason,
        shield-raised-at:   burn-block-height
      }
    )

    ;; Update status to "disputed"
    (map-set shield-contract-registry
      { shield-contract-id: shield-contract-id }
      (merge entry { shield-audit-status: "disputed" })
    )

    (ok true)
  )
)

;; Owner resolves a dispute (marks it back to "completed")
(define-public (shield-resolve-dispute (shield-contract-id uint))
  (let (
    (entry (unwrap! (map-get? shield-contract-registry { shield-contract-id: shield-contract-id }) ERR-SHIELD-NOT-FOUND))
  )
    (asserts! (is-shield-owner) ERR-SHIELD-NOT-AUTHORIZED)
    (asserts! (is-eq (get shield-audit-status entry) "disputed") ERR-SHIELD-INVALID-STATUS)

    (map-set shield-contract-registry
      { shield-contract-id: shield-contract-id }
      (merge entry { shield-audit-status: "completed" })
    )
    (ok true)
  )
)


;; ============================================================
;; READ-ONLY FUNCTIONS
;; ============================================================

;; Get a contract's registry entry
(define-read-only (shield-get-contract (shield-contract-id uint))
  (map-get? shield-contract-registry { shield-contract-id: shield-contract-id })
)

;; Get the audit report for a contract
(define-read-only (shield-get-audit-report (shield-contract-id uint))
  (map-get? shield-audit-reports { shield-contract-id: shield-contract-id })
)

;; Get dispute details for a contract
(define-read-only (shield-get-dispute (shield-contract-id uint))
  (map-get? shield-audit-disputes { shield-contract-id: shield-contract-id })
)

;; Check if a principal is an approved auditor
(define-read-only (shield-is-auditor (auditor principal))
  (default-to false (map-get? shield-approved-auditors auditor))
)

;; Get total number of contracts submitted
(define-read-only (shield-get-total-contracts)
  (var-get shield-contract-id-nonce)
)

;; Get total number of completed audits
(define-read-only (shield-get-total-audits)
  (var-get shield-total-audits-completed)
)

;; Get severity score for a contract (returns none if not audited)
(define-read-only (shield-get-severity-score (shield-contract-id uint))
  (match (map-get? shield-audit-reports { shield-contract-id: shield-contract-id })
    report (some (get shield-severity-score report))
    none
  )
)