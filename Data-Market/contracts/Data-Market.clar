;; DataMarket - Privacy-preserving data monetization with consent management
;; Built on Stacks blockchain using Clarity

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-price (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-consent-expired (err u105))
(define-constant err-already-exists (err u106))
(define-constant err-invalid-data (err u107))

;; Data Variables
(define-data-var platform-fee uint u250) ;; 2.5% in basis points
(define-data-var next-data-id uint u1)
(define-data-var next-request-id uint u1)

;; Data Maps
;; Data providers and their information
(define-map data-providers principal {
    reputation-score: uint,
    total-earnings: uint,
    active-datasets: uint,
    joined-at: uint
})

;; Data sets registered by providers
(define-map data-sets uint {
    provider: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    category: (string-ascii 50),
    price-per-access: uint,
    data-hash: (buff 32), ;; Hash of the actual data for integrity
    metadata-hash: (buff 32), ;; Hash of metadata
    privacy-level: uint, ;; 1=public, 2=private, 3=confidential
    created-at: uint,
    is-active: bool,
    total-purchases: uint,
    consent-duration: uint ;; Duration in blocks for consent validity
})

;; Consent records for data usage
(define-map consent-records {data-id: uint, buyer: principal} {
    granted-at: uint,
    expires-at: uint,
    usage-purpose: (string-ascii 200),
    is-active: bool,
    usage-count: uint,
    max-usage: uint
})

;; Data access requests
(define-map access-requests uint {
    data-id: uint,
    requester: principal,
    purpose: (string-ascii 200),
    offered-price: uint,
    status: (string-ascii 20), ;; "pending", "approved", "rejected", "completed"
    created-at: uint,
    processed-at: (optional uint)
})

;; Revenue tracking
(define-map revenue-records {provider: principal, period: uint} {
    total-earned: uint,
    transactions: uint,
    period-start: uint,
    period-end: uint
})

;; Read-only functions

;; Get data provider information
(define-read-only (get-provider-info (provider principal))
    (map-get? data-providers provider)
)

;; Get dataset information
(define-read-only (get-data-set (data-id uint))
    (map-get? data-sets data-id)
)

;; Check if consent is valid
(define-read-only (is-consent-valid (data-id uint) (buyer principal))
    (match (map-get? consent-records {data-id: data-id, buyer: buyer})
        consent (and 
            (get is-active consent)
            (>= (get expires-at consent) stacks-block-height)
            (< (get usage-count consent) (get max-usage consent))
        )
        false
    )
)

;; Get consent details
(define-read-only (get-consent (data-id uint) (buyer principal))
    (map-get? consent-records {data-id: data-id, buyer: buyer})
)

;; Get access request
(define-read-only (get-access-request (request-id uint))
    (map-get? access-requests request-id)
)

;; Get platform fee
(define-read-only (get-platform-fee)
    (var-get platform-fee)
)

;; Check if user can access data
(define-read-only (can-access-data (data-id uint) (user principal))
    (match (get-data-set data-id)
        dataset (or
            ;; Owner can always access
            (is-eq user (get provider dataset))
            ;; Check valid consent
            (is-consent-valid data-id user)
        )
        false
    )
)

;; Public functions

;; Register as a data provider
(define-public (register-provider)
    (let ((existing-provider (get-provider-info tx-sender)))
        (if (is-some existing-provider)
            (err err-already-exists)
            (begin
                (map-set data-providers tx-sender {
                    reputation-score: u100,
                    total-earnings: u0,
                    active-datasets: u0,
                    joined-at: stacks-block-height
                })
                (ok true)
            )
        )
    )
)

;; Register a new dataset
(define-public (register-dataset 
    (title (string-ascii 100))
    (description (string-ascii 500))
    (category (string-ascii 50))
    (price-per-access uint)
    (data-hash (buff 32))
    (metadata-hash (buff 32))
    (privacy-level uint)
    (consent-duration uint)
)
    (let (
        (data-id (var-get next-data-id))
        (provider-info (get-provider-info tx-sender))
    )
        (asserts! (is-some provider-info) (err err-unauthorized))
        (asserts! (> price-per-access u0) (err err-invalid-price))
        (asserts! (and (>= privacy-level u1) (<= privacy-level u3)) (err err-invalid-data))
        
        (map-set data-sets data-id {
            provider: tx-sender,
            title: title,
            description: description,
            category: category,
            price-per-access: price-per-access,
            data-hash: data-hash,
            metadata-hash: metadata-hash,
            privacy-level: privacy-level,
            created-at: stacks-block-height,
            is-active: true,
            total-purchases: u0,
            consent-duration: consent-duration
        })
        
        ;; Update provider stats
        (match provider-info
            info (map-set data-providers tx-sender 
                (merge info {active-datasets: (+ (get active-datasets info) u1)})
            )
            false
        )
        
        (var-set next-data-id (+ data-id u1))
        (ok data-id)
    )
)

;; Create data access request
(define-public (request-data-access 
    (data-id uint) 
    (purpose (string-ascii 200))
    (offered-price uint)
)
    (let (
        (request-id (var-get next-request-id))
        (dataset (get-data-set data-id))
    )
        (asserts! (is-some dataset) (err err-not-found))
        (asserts! (> offered-price u0) (err err-invalid-price))
        
        (map-set access-requests request-id {
            data-id: data-id,
            requester: tx-sender,
            purpose: purpose,
            offered-price: offered-price,
            status: "pending",
            created-at: stacks-block-height,
            processed-at: none
        })
        
        (var-set next-request-id (+ request-id u1))
        (ok request-id)
    )
)

;; Approve data access request and grant consent
(define-public (approve-access-request (request-id uint) (max-usage uint))
    (let (
        (request (get-access-request request-id))
        (dataset-opt (match request req (get-data-set (get data-id req)) none))
    )
        (asserts! (is-some request) (err err-not-found))
        (asserts! (is-some dataset-opt) (err err-not-found))
        
        (match request req 
            (match dataset-opt dataset
                (begin
                    (asserts! (is-eq tx-sender (get provider dataset)) (err err-unauthorized))
                    (asserts! (is-eq (get status req) "pending") (err err-invalid-data))
                    
                    ;; Update request status
                    (map-set access-requests request-id 
                        (merge req {
                            status: "approved",
                            processed-at: (some stacks-block-height)
                        })
                    )
                    
                    ;; Grant consent
                    (map-set consent-records 
                        {data-id: (get data-id req), buyer: (get requester req)} 
                        {
                            granted-at: stacks-block-height,
                            expires-at: (+ stacks-block-height (get consent-duration dataset)),
                            usage-purpose: (get purpose req),
                            is-active: true,
                            usage-count: u0,
                            max-usage: max-usage
                        }
                    )
                    
                    (ok true)
                )
                (err err-not-found)
            )
            (err err-not-found)
        )
    )
)

;; Purchase data access (direct purchase without request)
(define-public (purchase-data-access (data-id uint) (purpose (string-ascii 200)) (max-usage uint))
    (let (
        (dataset (get-data-set data-id))
        (buyer-balance (stx-get-balance tx-sender))
    )
        (asserts! (is-some dataset) (err err-not-found))
        
        (match dataset ds
            (let (
                (price (get price-per-access ds))
                (platform-fee-amount (/ (* price (var-get platform-fee)) u10000))
                (provider-amount (- price platform-fee-amount))
            )
                (asserts! (get is-active ds) (err err-invalid-data))
                (asserts! (>= buyer-balance price) (err err-insufficient-funds))
                
                ;; Transfer payment to provider
                (unwrap! (stx-transfer? provider-amount tx-sender (get provider ds)) (err err-insufficient-funds))
                ;; Transfer platform fee
                (unwrap! (stx-transfer? platform-fee-amount tx-sender contract-owner) (err err-insufficient-funds))
                
                ;; Grant consent
                (map-set consent-records {data-id: data-id, buyer: tx-sender} {
                    granted-at: stacks-block-height,
                    expires-at: (+ stacks-block-height (get consent-duration ds)),
                    usage-purpose: purpose,
                    is-active: true,
                    usage-count: u0,
                    max-usage: max-usage
                })
                
                ;; Update dataset stats
                (map-set data-sets data-id 
                    (merge ds {total-purchases: (+ (get total-purchases ds) u1)})
                )
                
                ;; Update provider earnings
                (match (get-provider-info (get provider ds))
                    provider-info (map-set data-providers (get provider ds)
                        (merge provider-info {
                            total-earnings: (+ (get total-earnings provider-info) provider-amount),
                            reputation-score: (if (< (+ (get reputation-score provider-info) u1) u1000)
                                (+ (get reputation-score provider-info) u1)
                                u1000)
                        })
                    )
                    false
                )
                
                (ok true)
            )
            (err err-not-found)
        )
    )
)

;; Record data usage (called when data is actually accessed)
(define-public (record-usage (data-id uint))
    (let (
        (consent-key {data-id: data-id, buyer: tx-sender})
        (consent (get-consent data-id tx-sender))
    )
        (asserts! (is-some consent) (err err-unauthorized))
        (asserts! (is-consent-valid data-id tx-sender) (err err-consent-expired))
        
        (match consent c
            (begin
                (map-set consent-records consent-key 
                    (merge c {usage-count: (+ (get usage-count c) u1)})
                )
                (ok true)
            )
            (err err-not-found)
        )
    )
)

;; Revoke consent (by data owner)
(define-public (revoke-consent (data-id uint) (buyer principal))
    (let (
        (dataset (get-data-set data-id))
        (consent-key {data-id: data-id, buyer: buyer})
    )
        (asserts! (is-some dataset) (err err-not-found))
        
        (match dataset ds
            (begin
                (asserts! (is-eq tx-sender (get provider ds)) (err err-unauthorized))
                
                (match (get-consent data-id buyer)
                    consent (map-set consent-records consent-key 
                        (merge consent {is-active: false})
                    )
                    false
                )
                
                (ok true)
            )
            (err err-not-found)
        )
    )
)

;; Deactivate dataset
(define-public (deactivate-dataset (data-id uint))
    (let ((dataset (get-data-set data-id)))
        (asserts! (is-some dataset) (err err-not-found))
        
        (match dataset ds
            (begin
                (asserts! (is-eq tx-sender (get provider ds)) (err err-unauthorized))
                
                (map-set data-sets data-id (merge ds {is-active: false}))
                
                ;; Update provider stats
                (match (get-provider-info tx-sender)
                    info (map-set data-providers tx-sender 
                        (merge info {active-datasets: (- (get active-datasets info) u1)})
                    )
                    false
                )
                
                (ok true)
            )
            (err err-not-found)
        )
    )
)

;; Admin functions (only contract owner)

;; Update platform fee
(define-public (set-platform-fee (new-fee uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) (err err-owner-only))
        (asserts! (<= new-fee u1000) (err err-invalid-data)) ;; Max 10%
        (var-set platform-fee new-fee)
        (ok true)
    )
)

;; Emergency pause dataset
(define-public (emergency-pause-dataset (data-id uint))
    (let ((dataset (get-data-set data-id)))
        (asserts! (is-eq tx-sender contract-owner) (err err-owner-only))
        (asserts! (is-some dataset) (err err-not-found))
        
        (match dataset ds
            (begin
                (map-set data-sets data-id (merge ds {is-active: false}))
                (ok true)
            )
            (err err-not-found)
        )
    )
)