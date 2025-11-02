;; update-nag-sprite
;; Ensures documentation stays current through ownership tracking and automated reminders

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-invalid-params (err u203))
(define-constant err-already-assigned (err u204))
(define-constant err-not-stale (err u205))

;; Default staleness threshold (30 days in blocks, ~144 blocks per day)
(define-constant default-staleness-threshold u4320)

;; Data Variables
(define-data-var doc-counter uint u0)
(define-data-var admin principal contract-owner)
(define-data-var global-staleness-threshold uint default-staleness-threshold)

;; Document ownership and tracking
(define-map document-ownership
  uint
  {
    doc-id: uint,
    title: (string-ascii 256),
    owner: principal,
    assigned-at: uint,
    last-updated: uint,
    update-interval: uint,
    status: (string-ascii 20),
    category: (string-ascii 64),
    reminder-count: uint,
    compliance-score: uint
  }
)

;; Update history for compliance tracking
(define-map update-history
  { doc-id: uint, update-num: uint }
  {
    updated-by: principal,
    timestamp: uint,
    was-overdue: bool,
    days-overdue: uint
  }
)

;; Owner statistics and reputation
(define-map owner-stats
  principal
  {
    assigned-docs: uint,
    completed-updates: uint,
    overdue-updates: uint,
    avg-response-time: uint,
    reputation-score: uint
  }
)

;; Reminder tracking
(define-map reminders
  { doc-id: uint, reminder-num: uint }
  {
    sent-at: uint,
    sent-to: principal,
    reason: (string-ascii 128)
  }
)

;; Delegate management for backup ownership
(define-map delegates
  { doc-id: uint, delegate: principal }
  bool
)

;; Administrators who can manage the system
(define-map system-admins
  principal
  bool
)

;; Read-only functions

(define-read-only (get-document (doc-id uint))
  (map-get? document-ownership doc-id)
)

(define-read-only (get-owner-stats (owner principal))
  (default-to
    { assigned-docs: u0, completed-updates: u0, overdue-updates: u0, avg-response-time: u0, reputation-score: u0 }
    (map-get? owner-stats owner)
  )
)

(define-read-only (get-update-history (doc-id uint) (update-num uint))
  (map-get? update-history { doc-id: doc-id, update-num: update-num })
)

(define-read-only (get-reminder (doc-id uint) (reminder-num uint))
  (map-get? reminders { doc-id: doc-id, reminder-num: reminder-num })
)

(define-read-only (is-delegate (doc-id uint) (delegate principal))
  (default-to false (map-get? delegates { doc-id: doc-id, delegate: delegate }))
)

(define-read-only (is-admin (user principal))
  (default-to false (map-get? system-admins user))
)

(define-read-only (check-staleness (doc-id uint))
  (let (
    (doc (unwrap! (get-document doc-id) err-not-found))
    (current-block stacks-block-height)
    (last-update (get last-updated doc))
    (threshold (get update-interval doc))
    (blocks-since-update (- current-block last-update))
  )
    (ok {
      is-stale: (>= blocks-since-update threshold),
      blocks-overdue: (if (>= blocks-since-update threshold) 
                         (- blocks-since-update threshold) 
                         u0),
      last-updated: last-update,
      threshold: threshold
    })
  )
)

(define-read-only (get-doc-counter)
  (var-get doc-counter)
)

(define-read-only (get-global-threshold)
  (var-get global-staleness-threshold)
)

;; Private helper functions

(define-private (increment-doc-counter)
  (let ((current (var-get doc-counter)))
    (var-set doc-counter (+ current u1))
    current
  )
)

(define-private (update-owner-assignment (owner principal))
  (let (
    (stats (get-owner-stats owner))
    (new-count (+ (get assigned-docs stats) u1))
  )
    (map-set owner-stats owner
      (merge stats { assigned-docs: new-count })
    )
  )
)

(define-private (update-owner-completion (owner principal) (was-overdue bool) (days-late uint))
  (let (
    (stats (get-owner-stats owner))
    (new-completed (+ (get completed-updates stats) u1))
    (new-overdue (if was-overdue (+ (get overdue-updates stats) u1) (get overdue-updates stats)))
    (reputation-change (if was-overdue u0 u15))
    (new-reputation (+ (get reputation-score stats) reputation-change))
  )
    (map-set owner-stats owner
      (merge stats {
        completed-updates: new-completed,
        overdue-updates: new-overdue,
        reputation-score: new-reputation
      })
    )
  )
)

;; Public functions

(define-public (register-document
  (title (string-ascii 256))
  (owner principal)
  (category (string-ascii 64))
  (update-interval uint)
)
  (let (
    (doc-id (increment-doc-counter))
    (timestamp stacks-block-height)
  )
    ;; Only admins can register documents
    (asserts! (is-admin tx-sender) err-unauthorized)
    (asserts! (> update-interval u0) err-invalid-params)
    
    ;; Create document record
    (map-set document-ownership doc-id {
      doc-id: doc-id,
      title: title,
      owner: owner,
      assigned-at: timestamp,
      last-updated: timestamp,
      update-interval: update-interval,
      status: "active",
      category: category,
      reminder-count: u0,
      compliance-score: u100
    })
    
    ;; Update owner stats
    (update-owner-assignment owner)
    
    (ok doc-id)
  )
)

(define-public (assign-owner
  (doc-id uint)
  (new-owner principal)
  (update-interval uint)
)
  (let (
    (doc (unwrap! (get-document doc-id) err-not-found))
  )
    ;; Only current owner or admin can reassign
    (asserts! 
      (or 
        (is-eq tx-sender (get owner doc))
        (is-admin tx-sender)
      )
      err-unauthorized
    )
    
    ;; Update document ownership
    (map-set document-ownership doc-id
      (merge doc {
        owner: new-owner,
        assigned-at: stacks-block-height,
        update-interval: update-interval
      })
    )
    
    ;; Update new owner stats
    (update-owner-assignment new-owner)
    
    (ok true)
  )
)

(define-public (record-update (doc-id uint))
  (let (
    (doc (unwrap! (get-document doc-id) err-not-found))
    (staleness-check (unwrap! (check-staleness doc-id) err-not-found))
    (is-overdue (get is-stale staleness-check))
    (blocks-late (get blocks-overdue staleness-check))
    (current-block stacks-block-height)
  )
    ;; Only owner or delegates can record updates
    (asserts! 
      (or 
        (is-eq tx-sender (get owner doc))
        (is-delegate doc-id tx-sender)
        (is-admin tx-sender)
      )
      err-unauthorized
    )
    
    ;; Update document
    (map-set document-ownership doc-id
      (merge doc {
        last-updated: current-block,
        status: "current",
        compliance-score: (if is-overdue 
                             (if (> (get compliance-score doc) u10) 
                                (- (get compliance-score doc) u10) 
                                u0)
                             (if (< (get compliance-score doc) u100)
                                (+ (get compliance-score doc) u5)
                                u100))
      })
    )
    
    ;; Record in history
    (map-set update-history
      { doc-id: doc-id, update-num: (get completed-updates (get-owner-stats tx-sender)) }
      {
        updated-by: tx-sender,
        timestamp: current-block,
        was-overdue: is-overdue,
        days-overdue: blocks-late
      }
    )
    
    ;; Update owner stats
    (update-owner-completion tx-sender is-overdue blocks-late)
    
    (ok true)
  )
)

(define-public (send-reminder (doc-id uint) (reason (string-ascii 128)))
  (let (
    (doc (unwrap! (get-document doc-id) err-not-found))
    (staleness-check (unwrap! (check-staleness doc-id) err-not-found))
    (new-reminder-count (+ (get reminder-count doc) u1))
  )
    ;; Only admins can send reminders
    (asserts! (is-admin tx-sender) err-unauthorized)
    
    ;; Must be stale to send reminder
    (asserts! (get is-stale staleness-check) err-not-stale)
    
    ;; Record reminder
    (map-set reminders
      { doc-id: doc-id, reminder-num: new-reminder-count }
      {
        sent-at: stacks-block-height,
        sent-to: (get owner doc),
        reason: reason
      }
    )
    
    ;; Update document
    (map-set document-ownership doc-id
      (merge doc {
        reminder-count: new-reminder-count,
        status: "overdue"
      })
    )
    
    (ok new-reminder-count)
  )
)

(define-public (add-delegate (doc-id uint) (delegate principal))
  (let (
    (doc (unwrap! (get-document doc-id) err-not-found))
  )
    ;; Only owner can add delegates
    (asserts! (is-eq tx-sender (get owner doc)) err-unauthorized)
    
    (map-set delegates { doc-id: doc-id, delegate: delegate } true)
    (ok true)
  )
)

(define-public (remove-delegate (doc-id uint) (delegate principal))
  (let (
    (doc (unwrap! (get-document doc-id) err-not-found))
  )
    ;; Only owner can remove delegates
    (asserts! (is-eq tx-sender (get owner doc)) err-unauthorized)
    
    (map-set delegates { doc-id: doc-id, delegate: delegate } false)
    (ok true)
  )
)

(define-public (add-admin (user principal))
  (begin
    (asserts! (is-eq tx-sender (var-get admin)) err-owner-only)
    (map-set system-admins user true)
    (ok true)
  )
)

(define-public (remove-admin (user principal))
  (begin
    (asserts! (is-eq tx-sender (var-get admin)) err-owner-only)
    (map-set system-admins user false)
    (ok true)
  )
)

(define-public (set-global-threshold (new-threshold uint))
  (begin
    (asserts! (is-eq tx-sender (var-get admin)) err-owner-only)
    (asserts! (> new-threshold u0) err-invalid-params)
    (var-set global-staleness-threshold new-threshold)
    (ok true)
  )
)

;; Initialize contract owner as first admin
(map-set system-admins contract-owner true)

;; title: update-nag-sprite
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

