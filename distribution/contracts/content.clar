;; Content Distribution Contract
;; A robust smart contract for managing content creation, distribution, and revenue sharing

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_CONTENT_NOT_FOUND (err u101))
(define-constant ERR_INSUFFICIENT_PAYMENT (err u102))
(define-constant ERR_INVALID_PERCENTAGE (err u103))
(define-constant ERR_ALREADY_EXISTS (err u104))
(define-constant ERR_INVALID_DISTRIBUTOR (err u105))
(define-constant ERR_CONTENT_DISABLED (err u106))
(define-constant ERR_INVALID_INPUT (err u107))
(define-constant PLATFORM_FEE_PERCENTAGE u5) ;; 5% platform fee
(define-constant MAX_CONTENT_ID u1000000)
(define-constant MAX_PRICE u1000000000) ;; 1 billion microSTX

;; Data Variables
(define-data-var next-content-id uint u1)
(define-data-var platform-revenue uint u0)
(define-data-var contract-paused bool false)

;; Data Maps
(define-map Contents
  { content-id: uint }
  {
    creator: principal,
    title: (string-ascii 128),
    description: (string-ascii 512),
    price: uint,
    total-sales: uint,
    revenue-earned: uint,
    active: bool,
    created-at: uint
  }
)

(define-map ContentDistributors
  { content-id: uint, distributor: principal }
  {
    commission-percentage: uint,
    sales-count: uint,
    earnings: uint,
    authorized: bool
  }
)

(define-map CreatorProfiles
  { creator: principal }
  {
    total-contents: uint,
    total-revenue: uint,
    reputation-score: uint,
    verified: bool
  }
)

(define-map ContentPurchases
  { content-id: uint, buyer: principal }
  {
    purchase-price: uint,
    purchased-at: uint,
    distributor: (optional principal)
  }
)

(define-map DistributorApplications
  { content-id: uint, applicant: principal }
  {
    requested-commission: uint,
    application-message: (string-ascii 256),
    status: (string-ascii 20) ;; "pending", "approved", "rejected"
  }
)

;; Private Functions
(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT_OWNER)
)

(define-private (calculate-platform-fee (amount uint))
  (/ (* amount PLATFORM_FEE_PERCENTAGE) u100)
)

(define-private (calculate-commission (amount uint) (percentage uint))
  (/ (* amount percentage) u100)
)

(define-private (update-creator-stats (creator principal) (revenue uint))
  (let ((current-profile (default-to 
                          { total-contents: u0, total-revenue: u0, reputation-score: u0, verified: false }
                          (map-get? CreatorProfiles { creator: creator })))
        (new-reputation (+ (get reputation-score current-profile) u1)))
    (map-set CreatorProfiles
      { creator: creator }
      (merge current-profile {
        total-revenue: (+ (get total-revenue current-profile) revenue),
        reputation-score: (if (> new-reputation u100) u100 new-reputation)
      })
    )
  )
)

;; Public Functions

;; Create new content
(define-public (create-content (title (string-ascii 128)) (description (string-ascii 512)) (price uint))
  (let ((content-id (var-get next-content-id))
        (creator tx-sender))
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (and (> price u0) (<= price MAX_PRICE)) ERR_INSUFFICIENT_PAYMENT)
    (asserts! (>= (len title) u1) ERR_INVALID_INPUT)
    (asserts! (>= (len description) u1) ERR_INVALID_INPUT)
    
    ;; Create content entry
    (map-set Contents
      { content-id: content-id }
      {
        creator: creator,
        title: title,
        description: description,
        price: price,
        total-sales: u0,
        revenue-earned: u0,
        active: true,
        created-at: block-height
      }
    )
    
    ;; Update creator profile
    (let ((current-profile (default-to 
                            { total-contents: u0, total-revenue: u0, reputation-score: u0, verified: false }
                            (map-get? CreatorProfiles { creator: creator }))))
      (map-set CreatorProfiles
        { creator: creator }
        (merge current-profile {
          total-contents: (+ (get total-contents current-profile) u1)
        })
      )
    )
    
    ;; Increment content ID counter
    (var-set next-content-id (+ content-id u1))
    (ok content-id)
  )
)

;; Purchase content directly
(define-public (purchase-content (content-id uint))
  (let ((content-info (unwrap! (map-get? Contents { content-id: content-id }) ERR_CONTENT_NOT_FOUND))
        (buyer tx-sender)
        (price (get price content-info))
        (creator (get creator content-info)))
    
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (and (> content-id u0) (< content-id MAX_CONTENT_ID)) ERR_INVALID_INPUT)
    (asserts! (get active content-info) ERR_CONTENT_DISABLED)
    (asserts! (is-none (map-get? ContentPurchases { content-id: content-id, buyer: buyer })) ERR_ALREADY_EXISTS)
    
    ;; Calculate fees
    (let ((platform-fee (calculate-platform-fee price))
          (creator-revenue (- price platform-fee)))
      
      ;; Transfer payment to creator
      (try! (stx-transfer? creator-revenue tx-sender creator))
      
      ;; Update platform revenue
      (var-set platform-revenue (+ (var-get platform-revenue) platform-fee))
      
      ;; Record purchase
      (map-set ContentPurchases
        { content-id: content-id, buyer: buyer }
        {
          purchase-price: price,
          purchased-at: block-height,
          distributor: none
        }
      )
      
      ;; Update content stats
      (map-set Contents
        { content-id: content-id }
        (merge content-info {
          total-sales: (+ (get total-sales content-info) u1),
          revenue-earned: (+ (get revenue-earned content-info) creator-revenue)
        })
      )
      
      ;; Update creator stats
      (update-creator-stats creator creator-revenue)
      (ok true)
    )
  )
)

;; Purchase through distributor
(define-public (purchase-via-distributor (content-id uint) (distributor principal))
  (let ((content-info (unwrap! (map-get? Contents { content-id: content-id }) ERR_CONTENT_NOT_FOUND))
        (distributor-info (unwrap! (map-get? ContentDistributors { content-id: content-id, distributor: distributor }) ERR_INVALID_DISTRIBUTOR))
        (buyer tx-sender)
        (price (get price content-info))
        (creator (get creator content-info)))
    
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (and (> content-id u0) (< content-id MAX_CONTENT_ID)) ERR_INVALID_INPUT)
    (asserts! (get active content-info) ERR_CONTENT_DISABLED)
    (asserts! (get authorized distributor-info) ERR_INVALID_DISTRIBUTOR)
    (asserts! (is-none (map-get? ContentPurchases { content-id: content-id, buyer: buyer })) ERR_ALREADY_EXISTS)
    
    ;; Calculate revenue distribution
    (let ((platform-fee (calculate-platform-fee price))
          (distributor-commission (calculate-commission price (get commission-percentage distributor-info)))
          (creator-revenue (- (- price platform-fee) distributor-commission)))
      
      ;; Transfer payments
      (try! (stx-transfer? creator-revenue tx-sender creator))
      (try! (stx-transfer? distributor-commission tx-sender distributor))
      
      ;; Update platform revenue
      (var-set platform-revenue (+ (var-get platform-revenue) platform-fee))
      
      ;; Record purchase
      (map-set ContentPurchases
        { content-id: content-id, buyer: buyer }
        {
          purchase-price: price,
          purchased-at: block-height,
          distributor: (some distributor)
        }
      )
      
      ;; Update content stats
      (map-set Contents
        { content-id: content-id }
        (merge content-info {
          total-sales: (+ (get total-sales content-info) u1),
          revenue-earned: (+ (get revenue-earned content-info) creator-revenue)
        })
      )
      
      ;; Update distributor stats
      (map-set ContentDistributors
        { content-id: content-id, distributor: distributor }
        (merge distributor-info {
          sales-count: (+ (get sales-count distributor-info) u1),
          earnings: (+ (get earnings distributor-info) distributor-commission)
        })
      )
      
      ;; Update creator stats
      (update-creator-stats creator creator-revenue)
      (ok true)
    )
  )
)

;; Apply to become distributor
(define-public (apply-as-distributor (content-id uint) (commission-percentage uint) (message (string-ascii 256)))
  (let ((content-info (unwrap! (map-get? Contents { content-id: content-id }) ERR_CONTENT_NOT_FOUND)))
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (and (> content-id u0) (< content-id MAX_CONTENT_ID)) ERR_INVALID_INPUT)
    (asserts! (and (> commission-percentage u0) (<= commission-percentage u50)) ERR_INVALID_PERCENTAGE)
    (asserts! (>= (len message) u1) ERR_INVALID_INPUT)
    (asserts! (is-none (map-get? DistributorApplications { content-id: content-id, applicant: tx-sender })) ERR_ALREADY_EXISTS)
    
    (map-set DistributorApplications
      { content-id: content-id, applicant: tx-sender }
      {
        requested-commission: commission-percentage,
        application-message: message,
        status: "pending"
      }
    )
    (ok true)
  )
)

;; Approve distributor (creator only)
(define-public (approve-distributor (content-id uint) (distributor principal))
  (let ((content-info (unwrap! (map-get? Contents { content-id: content-id }) ERR_CONTENT_NOT_FOUND))
        (application (unwrap! (map-get? DistributorApplications { content-id: content-id, applicant: distributor }) ERR_INVALID_DISTRIBUTOR)))
    
    (asserts! (and (> content-id u0) (< content-id MAX_CONTENT_ID)) ERR_INVALID_INPUT)
    (asserts! (is-eq tx-sender (get creator content-info)) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status application) "pending") ERR_INVALID_DISTRIBUTOR)
    
    ;; Authorize distributor
    (map-set ContentDistributors
      { content-id: content-id, distributor: distributor }
      {
        commission-percentage: (get requested-commission application),
        sales-count: u0,
        earnings: u0,
        authorized: true
      }
    )
    
    ;; Update application status
    (map-set DistributorApplications
      { content-id: content-id, applicant: distributor }
      (merge application { status: "approved" })
    )
    (ok true)
  )
)

;; Update content price (creator only)
(define-public (update-content-price (content-id uint) (new-price uint))
  (let ((content-info (unwrap! (map-get? Contents { content-id: content-id }) ERR_CONTENT_NOT_FOUND)))
    (asserts! (and (> content-id u0) (< content-id MAX_CONTENT_ID)) ERR_INVALID_INPUT)
    (asserts! (and (> new-price u0) (<= new-price MAX_PRICE)) ERR_INSUFFICIENT_PAYMENT)
    (asserts! (is-eq tx-sender (get creator content-info)) ERR_UNAUTHORIZED)
    
    (map-set Contents
      { content-id: content-id }
      (merge content-info { price: new-price })
    )
    (ok true)
  )
)

;; Toggle content active status (creator only)
(define-public (toggle-content-status (content-id uint))
  (let ((content-info (unwrap! (map-get? Contents { content-id: content-id }) ERR_CONTENT_NOT_FOUND)))
    (asserts! (and (> content-id u0) (< content-id MAX_CONTENT_ID)) ERR_INVALID_INPUT)
    (asserts! (is-eq tx-sender (get creator content-info)) ERR_UNAUTHORIZED)
    
    (map-set Contents
      { content-id: content-id }
      (merge content-info { active: (not (get active content-info)) })
    )
    (ok (not (get active content-info)))
  )
)

;; Withdraw platform revenue (owner only)
(define-public (withdraw-platform-revenue (amount uint))
  (begin
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    (asserts! (> amount u0) ERR_INVALID_INPUT)
    (asserts! (<= amount (var-get platform-revenue)) ERR_INSUFFICIENT_PAYMENT)
    
    (var-set platform-revenue (- (var-get platform-revenue) amount))
    (try! (as-contract (stx-transfer? amount tx-sender CONTRACT_OWNER)))
    (ok true)
  )
)

;; Pause/unpause contract (owner only)
(define-public (toggle-contract-pause)
  (begin
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    (var-set contract-paused (not (var-get contract-paused)))
    (ok (var-get contract-paused))
  )
)

;; Verify creator (owner only)
(define-public (verify-creator (creator principal))
  (begin
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    
    (let ((validated-creator creator)
          (current-profile (default-to 
                            { total-contents: u0, total-revenue: u0, reputation-score: u0, verified: false }
                            (map-get? CreatorProfiles { creator: validated-creator }))))
      
      (map-set CreatorProfiles
        { creator: validated-creator }
        (merge current-profile { verified: true })
      )
      (ok true)
    )
  )
)

;; Read-only Functions

;; Get content details
(define-read-only (get-content-info (content-id uint))
  (if (and (> content-id u0) (< content-id MAX_CONTENT_ID))
    (map-get? Contents { content-id: content-id })
    none
  )
)

;; Get creator profile
(define-read-only (get-creator-profile (creator principal))
  (map-get? CreatorProfiles { creator: creator })
)

;; Get distributor info
(define-read-only (get-distributor-info (content-id uint) (distributor principal))
  (if (and (> content-id u0) (< content-id MAX_CONTENT_ID))
    (map-get? ContentDistributors { content-id: content-id, distributor: distributor })
    none
  )
)

;; Check if user purchased content
(define-read-only (has-purchased-content (content-id uint) (buyer principal))
  (if (and (> content-id u0) (< content-id MAX_CONTENT_ID))
    (is-some (map-get? ContentPurchases { content-id: content-id, buyer: buyer }))
    false
  )
)

;; Get purchase details
(define-read-only (get-purchase-info (content-id uint) (buyer principal))
  (if (and (> content-id u0) (< content-id MAX_CONTENT_ID))
    (map-get? ContentPurchases { content-id: content-id, buyer: buyer })
    none
  )
)

;; Get distributor application
(define-read-only (get-distributor-application (content-id uint) (applicant principal))
  (if (and (> content-id u0) (< content-id MAX_CONTENT_ID))
    (map-get? DistributorApplications { content-id: content-id, applicant: applicant })
    none
  )
)

;; Get contract stats
(define-read-only (get-contract-stats)
  {
    total-contents: (- (var-get next-content-id) u1),
    platform-revenue: (var-get platform-revenue),
    contract-paused: (var-get contract-paused),
    platform-fee-percentage: PLATFORM_FEE_PERCENTAGE
  }
)

;; Get content revenue breakdown
(define-read-only (get-content-revenue-breakdown (content-id uint) (sale-price uint))
  (if (and (and (> content-id u0) (< content-id MAX_CONTENT_ID)) (and (> sale-price u0) (<= sale-price MAX_PRICE)))
    (let ((platform-fee (calculate-platform-fee sale-price)))
      (some {
        total-price: sale-price,
        platform-fee: platform-fee,
        creator-base-revenue: (- sale-price platform-fee),
        platform-fee-percentage: PLATFORM_FEE_PERCENTAGE
      })
    )
    none
  )
)

;; Check content ownership
(define-read-only (is-content-creator (content-id uint) (user principal))
  (if (and (> content-id u0) (< content-id MAX_CONTENT_ID))
    (match (map-get? Contents { content-id: content-id })
      content-info (is-eq user (get creator content-info))
      false
    )
    false
  )
)

;; Get next available content ID
(define-read-only (get-next-content-id)
  (var-get next-content-id)
)

;; Validation function for commission percentage
(define-read-only (is-valid-commission (percentage uint))
  (and (> percentage u0) (<= percentage u50))
)