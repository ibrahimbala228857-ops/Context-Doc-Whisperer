;; tribal-knowledge-extractor
;; Converts ephemeral tribal knowledge into permanent blockchain-backed documentation

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-params (err u103))
(define-constant err-already-exists (err u104))

;; Data Variables
(define-data-var knowledge-counter uint u0)
(define-data-var admin principal contract-owner)

;; Knowledge Entry Structure
(define-map knowledge-entries
  uint
  {
    title: (string-ascii 256),
    content: (string-utf8 2048),
    source: (string-ascii 256),
    submitter: principal,
    timestamp: uint,
    status: (string-ascii 20),
    category: (string-ascii 64),
    version: uint,
    last-updated: uint,
    update-count: uint
  }
)

;; Tags mapping for searchability
(define-map knowledge-tags
  { entry-id: uint, tag: (string-ascii 64) }
  bool
)

;; Version history tracking
(define-map knowledge-versions
  { entry-id: uint, version: uint }
  {
    content: (string-utf8 2048),
    updated-by: principal,
    timestamp: uint,
    change-note: (string-ascii 256)
  }
)

;; Contributor tracking for reputation
(define-map contributor-stats
  principal
  {
    submissions: uint,
    updates: uint,
    approvals: uint,
    reputation-score: uint
  }
)

;; Approval workflow
(define-map approvers
  principal
  bool
)

;; Read-only functions

(define-read-only (get-knowledge-entry (entry-id uint))
  (map-get? knowledge-entries entry-id)
)

(define-read-only (get-knowledge-version (entry-id uint) (version uint))
  (map-get? knowledge-versions { entry-id: entry-id, version: version })
)

(define-read-only (has-tag (entry-id uint) (tag (string-ascii 64)))
  (default-to false (map-get? knowledge-tags { entry-id: entry-id, tag: tag }))
)

(define-read-only (get-contributor-stats (contributor principal))
  (default-to 
    { submissions: u0, updates: u0, approvals: u0, reputation-score: u0 }
    (map-get? contributor-stats contributor)
  )
)

(define-read-only (is-approver (user principal))
  (default-to false (map-get? approvers user))
)

(define-read-only (get-current-counter)
  (var-get knowledge-counter)
)

(define-read-only (get-admin)
  (var-get admin)
)

;; Private helper functions

(define-private (increment-counter)
  (let ((current (var-get knowledge-counter)))
    (var-set knowledge-counter (+ current u1))
    current
  )
)

(define-private (update-contributor-submissions (contributor principal))
  (let (
    (stats (get-contributor-stats contributor))
    (new-submissions (+ (get submissions stats) u1))
    (new-score (+ (get reputation-score stats) u10))
  )
    (map-set contributor-stats contributor
      (merge stats { 
        submissions: new-submissions,
        reputation-score: new-score
      })
    )
  )
)

(define-private (update-contributor-updates (contributor principal))
  (let (
    (stats (get-contributor-stats contributor))
    (new-updates (+ (get updates stats) u1))
    (new-score (+ (get reputation-score stats) u5))
  )
    (map-set contributor-stats contributor
      (merge stats { 
        updates: new-updates,
        reputation-score: new-score
      })
    )
  )
)

;; Public functions

(define-public (submit-knowledge 
  (title (string-ascii 256))
  (content (string-utf8 2048))
  (source (string-ascii 256))
  (category (string-ascii 64))
  (tags (list 10 (string-ascii 64)))
)
  (let (
    (entry-id (increment-counter))
    (timestamp stacks-block-height)
  )
    ;; Create knowledge entry
    (map-set knowledge-entries entry-id {
      title: title,
      content: content,
      source: source,
      submitter: tx-sender,
      timestamp: timestamp,
      status: "pending",
      category: category,
      version: u1,
      last-updated: timestamp,
      update-count: u0
    })
    
    ;; Store initial version
    (map-set knowledge-versions 
      { entry-id: entry-id, version: u1 }
      {
        content: content,
        updated-by: tx-sender,
        timestamp: timestamp,
        change-note: "Initial submission"
      }
    )
    
    ;; Add tags
    (fold add-tag-helper tags entry-id)
    
    ;; Update contributor stats
    (update-contributor-submissions tx-sender)
    
    (ok entry-id)
  )
)

(define-private (add-tag-helper (tag (string-ascii 64)) (entry-id uint))
  (begin
    (map-set knowledge-tags { entry-id: entry-id, tag: tag } true)
    entry-id
  )
)

(define-public (update-knowledge
  (entry-id uint)
  (new-content (string-utf8 2048))
  (change-note (string-ascii 256))
)
  (let (
    (entry (unwrap! (get-knowledge-entry entry-id) err-not-found))
    (new-version (+ (get version entry) u1))
    (timestamp stacks-block-height)
  )
    ;; Check if submitter or approver
    (asserts! 
      (or 
        (is-eq tx-sender (get submitter entry))
        (is-approver tx-sender)
      )
      err-unauthorized
    )
    
    ;; Update main entry
    (map-set knowledge-entries entry-id
      (merge entry {
        content: new-content,
        version: new-version,
        last-updated: timestamp,
        update-count: (+ (get update-count entry) u1)
      })
    )
    
    ;; Store version history
    (map-set knowledge-versions
      { entry-id: entry-id, version: new-version }
      {
        content: new-content,
        updated-by: tx-sender,
        timestamp: timestamp,
        change-note: change-note
      }
    )
    
    ;; Update contributor stats
    (update-contributor-updates tx-sender)
    
    (ok new-version)
  )
)

(define-public (approve-knowledge (entry-id uint))
  (let (
    (entry (unwrap! (get-knowledge-entry entry-id) err-not-found))
  )
    ;; Only approvers can approve
    (asserts! (is-approver tx-sender) err-unauthorized)
    
    ;; Update status
    (map-set knowledge-entries entry-id
      (merge entry { status: "approved" })
    )
    
    ;; Update submitter's reputation
    (let (
      (submitter (get submitter entry))
      (stats (get-contributor-stats submitter))
    )
      (map-set contributor-stats submitter
        (merge stats {
          approvals: (+ (get approvals stats) u1),
          reputation-score: (+ (get reputation-score stats) u20)
        })
      )
    )
    
    (ok true)
  )
)

(define-public (reject-knowledge (entry-id uint) (reason (string-ascii 256)))
  (let (
    (entry (unwrap! (get-knowledge-entry entry-id) err-not-found))
  )
    ;; Only approvers can reject
    (asserts! (is-approver tx-sender) err-unauthorized)
    
    ;; Update status
    (map-set knowledge-entries entry-id
      (merge entry { status: "rejected" })
    )
    
    (ok true)
  )
)

(define-public (add-approver (user principal))
  (begin
    (asserts! (is-eq tx-sender (var-get admin)) err-owner-only)
    (map-set approvers user true)
    (ok true)
  )
)

(define-public (remove-approver (user principal))
  (begin
    (asserts! (is-eq tx-sender (var-get admin)) err-owner-only)
    (map-set approvers user false)
    (ok true)
  )
)

(define-public (set-admin (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender (var-get admin)) err-owner-only)
    (var-set admin new-admin)
    (ok true)
  )
)

;; Initialize contract owner as first approver
(map-set approvers contract-owner true)

;; title: tribal-knowledge-extractor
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

