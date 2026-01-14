;; Food Safety Certification and Supply Chain Traceability Platform Contract
;; This smart contract provides a comprehensive blockchain-based system for managing
;; food safety certifications, authorized inspector credentials, complete supply chain
;; tracking with environmental monitoring, and immutable audit trails that ensure full
;; transparency throughout the entire product lifecycle from manufacturing to distribution.

;; Contract operation error codes
(define-constant ERR-UNAUTHORIZED-ACCESS (err u1001))
(define-constant ERR-PRODUCT-NOT-FOUND (err u1002))
(define-constant ERR-CERTIFICATE-NOT-FOUND (err u1003))
(define-constant ERR-INVALID-CERTIFICATE-TYPE (err u1004))
(define-constant ERR-PRODUCT-ALREADY-EXISTS (err u1005))
(define-constant ERR-CERTIFICATE-EXPIRED (err u1006))
(define-constant ERR-INSPECTOR-NOT-AUTHORIZED (err u1007))
(define-constant ERR-INVALID-INPUT (err u1008))
(define-constant ERR-CERTIFICATE-ALREADY-ISSUED (err u1009))
(define-constant ERR-SUPPLY-CHAIN-EVENT-NOT-FOUND (err u1010))

;; Contract administrator with elevated system permissions
(define-constant contract-admin tx-sender)

;; Food safety certification type identifiers
(define-constant cert-type-organic u1)
(define-constant cert-type-halal u2)
(define-constant cert-type-kosher u3)
(define-constant cert-type-non-gmo u4)
(define-constant cert-type-fair-trade u5)
(define-constant cert-type-gluten-free u6)
(define-constant cert-type-vegan u7)

;; Storage for registered food products with complete manufacturing metadata
(define-map registered-products
    { product-id: (string-ascii 64) }
    {
        manufacturer: principal,
        name: (string-utf8 256),
        category: (string-ascii 32),
        origin: (string-utf8 128),
        production-date: uint,
        batch-number: (string-ascii 32),
        is-active: bool,
        registered-at-block: uint
    }
)

;; Storage for issued certifications with validation and expiration tracking
(define-map product-certifications
    { product-id: (string-ascii 64), cert-type: uint }
    {
        inspector: principal,
        issued-at-block: uint,
        expires-at-block: uint,
        document-hash: (buff 32),
        is-valid: bool,
        notes: (string-utf8 512)
    }
)

;; Registry mapping inspectors to their authorized certification types
(define-map inspector-authorizations
    { inspector: principal, cert-type: uint }
    {
        authorized-by: principal,
        authorized-at-block: uint,
        is-active: bool,
        inspector-full-name: (string-utf8 128)
    }
)

;; Supply chain event tracking with environmental condition data
(define-map chain-events
    { product-id: (string-ascii 64), event-number: uint }
    {
        event-type: (string-ascii 32),
        location: (string-utf8 128),
        recorded-at-block: uint,
        handler: principal,
        description: (string-utf8 256),
        temperature: (optional int),
        humidity: (optional uint)
    }
)

;; Comprehensive audit trail for all certification actions
(define-map audit-records
    { product-id: (string-ascii 64), record-number: uint }
    {
        cert-type: uint,
        action: (string-ascii 32),
        performed-at-block: uint,
        performer: principal,
        justification: (string-utf8 512)
    }
)

;; Counters for generating unique sequence numbers
(define-data-var next-event-id uint u1)
(define-data-var next-audit-id uint u1)
(define-data-var contract-is-active bool true)

;; Validates that ASCII string length is within specified bounds
(define-private (is-valid-ascii-length (text (string-ascii 64)) (min-len uint) (max-len uint))
    (let ((text-length (len text)))
        (and (>= text-length min-len) (<= text-length max-len))
    )
)

;; Validates UTF-8 string (256 char limit) meets minimum length requirement
(define-private (is-valid-utf8-256 (text (string-utf8 256)) (min-len uint))
    (>= (len text) min-len)
)

;; Validates UTF-8 string (128 char limit) meets minimum length requirement
(define-private (is-valid-utf8-128 (text (string-utf8 128)) (min-len uint))
    (>= (len text) min-len)
)

;; Validates UTF-8 string (512 char limit) meets minimum length requirement
(define-private (is-valid-utf8-512 (text (string-utf8 512)) (min-len uint))
    (>= (len text) min-len)
)

;; Validates ASCII string (32 char limit) meets minimum length requirement
(define-private (is-valid-ascii-32 (text (string-ascii 32)) (min-len uint))
    (>= (len text) min-len)
)

;; Validates batch number format is within acceptable parameters
(define-private (is-valid-batch-format (batch (string-ascii 32)))
    (and 
        (> (len batch) u0)
        (<= (len batch) u32)
    )
)

;; Validates temperature reading is within safe storage range
(define-private (is-valid-temperature (temp (optional int)))
    (match temp
        value (and (>= value -100) (<= value 100))
        true
    )
)

;; Validates humidity percentage is within measurement range
(define-private (is-valid-humidity (humidity (optional uint)))
    (match humidity
        value (<= value u100)
        true
    )
)

;; Validates that document hash buffer contains valid data
(define-private (is-valid-hash (hash (buff 32)))
    (> (len hash) u0)
)

;; Sanitizes batch identifier to prevent malformed data
(define-private (sanitize-batch (batch (string-ascii 32)))
    (if (is-valid-batch-format batch)
        batch
        "SANITIZED-BATCH"
    )
)

;; Retrieves complete product information by identifier
(define-read-only (get-product (product-id (string-ascii 64)))
    (map-get? registered-products { product-id: product-id })
)

;; Retrieves active certification if valid and not expired
(define-read-only (get-valid-certification (product-id (string-ascii 64)) (cert-type uint))
    (let ((cert (map-get? product-certifications { product-id: product-id, cert-type: cert-type })))
        (match cert
            record (if (and (get is-valid record) (>= (get expires-at-block record) block-height))
                    (some record)
                    none)
            none
        )
    )
)

;; Verifies inspector has active authorization for certification type
(define-read-only (is-inspector-authorized (inspector principal) (cert-type uint))
    (match (map-get? inspector-authorizations { inspector: inspector, cert-type: cert-type })
        auth (get is-active auth)
        false
    )
)

;; Retrieves all valid certifications for a product
(define-read-only (get-all-certifications (product-id (string-ascii 64)))
    (let ((organic (get-valid-certification product-id cert-type-organic))
          (halal (get-valid-certification product-id cert-type-halal))
          (kosher (get-valid-certification product-id cert-type-kosher))
          (non-gmo (get-valid-certification product-id cert-type-non-gmo))
          (fair-trade (get-valid-certification product-id cert-type-fair-trade))
          (gluten-free (get-valid-certification product-id cert-type-gluten-free))
          (vegan (get-valid-certification product-id cert-type-vegan)))
        {
            organic: organic,
            halal: halal,
            kosher: kosher,
            non-gmo: non-gmo,
            fair-trade: fair-trade,
            gluten-free: gluten-free,
            vegan: vegan
        }
    )
)

;; Retrieves specific supply chain event by sequence number
(define-read-only (get-chain-event (product-id (string-ascii 64)) (event-number uint))
    (map-get? chain-events { product-id: product-id, event-number: event-number })
)

;; Retrieves specific audit trail entry by sequence number
(define-read-only (get-audit-record (product-id (string-ascii 64)) (record-number uint))
    (map-get? audit-records { product-id: product-id, record-number: record-number })
)

;; Validates certification type is within supported range
(define-read-only (is-valid-cert-type (cert-type uint))
    (and (>= cert-type u1) (<= cert-type u7))
)

;; Checks if product exists in registry
(define-read-only (product-exists (product-id (string-ascii 64)))
    (is-some (map-get? registered-products { product-id: product-id }))
)

;; Registers new food product with manufacturing details
(define-public (register-product 
    (product-id (string-ascii 64))
    (name (string-utf8 256))
    (category (string-ascii 32))
    (origin (string-utf8 128))
    (production-date uint)
    (batch-number (string-ascii 32)))
    (begin
        (asserts! (is-valid-ascii-length product-id u1 u64) ERR-INVALID-INPUT)
        (asserts! (is-valid-utf8-256 name u1) ERR-INVALID-INPUT)
        (asserts! (is-valid-ascii-32 category u1) ERR-INVALID-INPUT)
        (asserts! (is-valid-utf8-128 origin u1) ERR-INVALID-INPUT)
        (asserts! (> production-date u0) ERR-INVALID-INPUT)
        (asserts! (is-valid-batch-format batch-number) ERR-INVALID-INPUT)
        (asserts! (var-get contract-is-active) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-none (map-get? registered-products { product-id: product-id })) ERR-PRODUCT-ALREADY-EXISTS)
        
        (let ((clean-batch (sanitize-batch batch-number)))
            (map-set registered-products
                { product-id: product-id }
                {
                    manufacturer: tx-sender,
                    name: name,
                    category: category,
                    origin: origin,
                    production-date: production-date,
                    batch-number: clean-batch,
                    is-active: true,
                    registered-at-block: block-height
                }
            )
            
            (let ((current-event (var-get next-event-id)))
                (map-set chain-events
                    { product-id: product-id, event-number: current-event }
                    {
                        event-type: "PRODUCTION",
                        location: origin,
                        recorded-at-block: block-height,
                        handler: tx-sender,
                        description: u"Product registered and manufactured",
                        temperature: none,
                        humidity: none
                    }
                )
                (var-set next-event-id (+ current-event u1))
            )
            
            (ok product-id)
        )
    )
)

;; Grants inspector authorization for specific certification type
(define-public (authorize-inspector 
    (inspector principal)
    (cert-type uint)
    (inspector-name (string-utf8 128)))
    (begin
        (asserts! (is-eq tx-sender contract-admin) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-valid-cert-type cert-type) ERR-INVALID-CERTIFICATE-TYPE)
        (asserts! (is-valid-utf8-128 inspector-name u1) ERR-INVALID-INPUT)
        (asserts! (not (is-eq inspector 'SP000000000000000000002Q6VF78)) ERR-INVALID-INPUT)
        
        (map-set inspector-authorizations
            { inspector: inspector, cert-type: cert-type }
            {
                authorized-by: tx-sender,
                authorized-at-block: block-height,
                is-active: true,
                inspector-full-name: inspector-name
            }
        )
        
        (ok true)
    )
)

;; Revokes inspector authorization for specified certification type
(define-public (revoke-inspector (inspector principal) (cert-type uint))
    (begin
        (asserts! (is-eq tx-sender contract-admin) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-valid-cert-type cert-type) ERR-INVALID-CERTIFICATE-TYPE)
        (asserts! (not (is-eq inspector 'SP000000000000000000002Q6VF78)) ERR-INVALID-INPUT)
        
        (match (map-get? inspector-authorizations { inspector: inspector, cert-type: cert-type })
            auth (begin
                (map-set inspector-authorizations
                    { inspector: inspector, cert-type: cert-type }
                    (merge auth { is-active: false })
                )
                (ok true)
            )
            ERR-INSPECTOR-NOT-AUTHORIZED
        )
    )
)

;; Issues new food safety certification with expiration and documentation
(define-public (issue-certification
    (product-id (string-ascii 64))
    (cert-type uint)
    (expires-at-block uint)
    (document-hash (buff 32))
    (notes (string-utf8 512)))
    (begin
        (asserts! (product-exists product-id) ERR-PRODUCT-NOT-FOUND)
        (asserts! (is-valid-cert-type cert-type) ERR-INVALID-CERTIFICATE-TYPE)
        (asserts! (> expires-at-block block-height) ERR-INVALID-INPUT)
        (asserts! (is-valid-hash document-hash) ERR-INVALID-INPUT)
        (asserts! (is-valid-utf8-512 notes u1) ERR-INVALID-INPUT)
        (asserts! (is-inspector-authorized tx-sender cert-type) ERR-INSPECTOR-NOT-AUTHORIZED)
        (asserts! (is-none (get-valid-certification product-id cert-type)) ERR-CERTIFICATE-ALREADY-ISSUED)
        
        (map-set product-certifications
            { product-id: product-id, cert-type: cert-type }
            {
                inspector: tx-sender,
                issued-at-block: block-height,
                expires-at-block: expires-at-block,
                document-hash: document-hash,
                is-valid: true,
                notes: notes
            }
        )
        
        (let ((current-audit (var-get next-audit-id)))
            (map-set audit-records
                { product-id: product-id, record-number: current-audit }
                {
                    cert-type: cert-type,
                    action: "ISSUED",
                    performed-at-block: block-height,
                    performer: tx-sender,
                    justification: notes
                }
            )
            (var-set next-audit-id (+ current-audit u1))
        )
        
        (ok true)
    )
)

;; Renews existing certification with updated expiration and documentation
(define-public (renew-certification
    (product-id (string-ascii 64))
    (cert-type uint)
    (new-expiry uint)
    (new-hash (buff 32))
    (notes (string-utf8 512)))
    (begin
        (asserts! (product-exists product-id) ERR-PRODUCT-NOT-FOUND)
        (asserts! (is-valid-cert-type cert-type) ERR-INVALID-CERTIFICATE-TYPE)
        (asserts! (> new-expiry block-height) ERR-INVALID-INPUT)
        (asserts! (is-valid-hash new-hash) ERR-INVALID-INPUT)
        (asserts! (is-valid-utf8-512 notes u1) ERR-INVALID-INPUT)
        (asserts! (is-inspector-authorized tx-sender cert-type) ERR-INSPECTOR-NOT-AUTHORIZED)
        
        (match (map-get? product-certifications { product-id: product-id, cert-type: cert-type })
            cert (begin
                (map-set product-certifications
                    { product-id: product-id, cert-type: cert-type }
                    (merge cert
                        {
                            inspector: tx-sender,
                            issued-at-block: block-height,
                            expires-at-block: new-expiry,
                            document-hash: new-hash,
                            is-valid: true,
                            notes: notes
                        }
                    )
                )
                
                (let ((current-audit (var-get next-audit-id)))
                    (map-set audit-records
                        { product-id: product-id, record-number: current-audit }
                        {
                            cert-type: cert-type,
                            action: "RENEWED",
                            performed-at-block: block-height,
                            performer: tx-sender,
                            justification: notes
                        }
                    )
                    (var-set next-audit-id (+ current-audit u1))
                )
                
                (ok true)
            )
            ERR-CERTIFICATE-NOT-FOUND
        )
    )
)

;; Revokes product certification due to violations or non-compliance
(define-public (revoke-certification
    (product-id (string-ascii 64))
    (cert-type uint)
    (reason (string-utf8 256)))
    (begin
        (asserts! (product-exists product-id) ERR-PRODUCT-NOT-FOUND)
        (asserts! (is-valid-cert-type cert-type) ERR-INVALID-CERTIFICATE-TYPE)
        (asserts! (is-valid-utf8-256 reason u1) ERR-INVALID-INPUT)
        (asserts! (is-inspector-authorized tx-sender cert-type) ERR-INSPECTOR-NOT-AUTHORIZED)
        
        (match (map-get? product-certifications { product-id: product-id, cert-type: cert-type })
            cert (begin
                (map-set product-certifications
                    { product-id: product-id, cert-type: cert-type }
                    (merge cert { is-valid: false })
                )
                
                (let ((current-audit (var-get next-audit-id)))
                    (map-set audit-records
                        { product-id: product-id, record-number: current-audit }
                        {
                            cert-type: cert-type,
                            action: "REVOKED",
                            performed-at-block: block-height,
                            performer: tx-sender,
                            justification: reason
                        }
                    )
                    (var-set next-audit-id (+ current-audit u1))
                )
                
                (ok true)
            )
            ERR-CERTIFICATE-NOT-FOUND
        )
    )
)

;; Records supply chain event with location and environmental data
(define-public (record-event
    (product-id (string-ascii 64))
    (event-type (string-ascii 32))
    (location (string-utf8 128))
    (description (string-utf8 256))
    (temperature (optional int))
    (humidity (optional uint)))
    (begin
        (asserts! (product-exists product-id) ERR-PRODUCT-NOT-FOUND)
        (asserts! (is-valid-ascii-32 event-type u1) ERR-INVALID-INPUT)
        (asserts! (is-valid-utf8-128 location u1) ERR-INVALID-INPUT)
        (asserts! (is-valid-utf8-256 description u0) ERR-INVALID-INPUT)
        (asserts! (is-valid-temperature temperature) ERR-INVALID-INPUT)
        (asserts! (is-valid-humidity humidity) ERR-INVALID-INPUT)
        
        (let ((product (unwrap! (get-product product-id) ERR-PRODUCT-NOT-FOUND)))
            (asserts! (or 
                (is-eq tx-sender (get manufacturer product))
                (or (is-inspector-authorized tx-sender cert-type-organic)
                    (or (is-inspector-authorized tx-sender cert-type-halal)
                        (or (is-inspector-authorized tx-sender cert-type-kosher)
                            (or (is-inspector-authorized tx-sender cert-type-non-gmo)
                                (or (is-inspector-authorized tx-sender cert-type-fair-trade)
                                    (or (is-inspector-authorized tx-sender cert-type-gluten-free)
                                        (is-inspector-authorized tx-sender cert-type-vegan))))))))
                ERR-UNAUTHORIZED-ACCESS)
        )
        
        (let ((current-event (var-get next-event-id))
              (safe-desc (if (> (len description) u0) description u"Event recorded"))
              (valid-temp (if (is-valid-temperature temperature) temperature none))
              (valid-humidity (if (is-valid-humidity humidity) humidity none)))
            (map-set chain-events
                { product-id: product-id, event-number: current-event }
                {
                    event-type: event-type,
                    location: location,
                    recorded-at-block: block-height,
                    handler: tx-sender,
                    description: safe-desc,
                    temperature: valid-temp,
                    humidity: valid-humidity
                }
            )
            (var-set next-event-id (+ current-event u1))
            (ok current-event)
        )
    )
)

;; Updates product active status flag
(define-public (set-product-status (product-id (string-ascii 64)) (new-status bool))
    (begin
        (asserts! (product-exists product-id) ERR-PRODUCT-NOT-FOUND)
        
        (let ((product (unwrap! (get-product product-id) ERR-PRODUCT-NOT-FOUND)))
            (asserts! (is-eq tx-sender (get manufacturer product)) ERR-UNAUTHORIZED-ACCESS)
            
            (map-set registered-products
                { product-id: product-id }
                (merge product { is-active: new-status })
            )
            
            (ok true)
        )
    )
)

;; Batch verification of organic certifications for multiple products
(define-public (batch-verify-organic (product-ids (list 10 (string-ascii 64))))
    (ok (map check-organic product-ids))
)

;; Batch verification of halal certifications for multiple products
(define-public (batch-verify-halal (product-ids (list 10 (string-ascii 64))))
    (ok (map check-halal product-ids))
)

;; Batch verification of kosher certifications for multiple products
(define-public (batch-verify-kosher (product-ids (list 10 (string-ascii 64))))
    (ok (map check-kosher product-ids))
)

;; Helper function to verify organic certification status
(define-private (check-organic (product-id (string-ascii 64)))
    {
        product-id: product-id,
        is-certified: (is-some (get-valid-certification product-id cert-type-organic))
    }
)

;; Helper function to verify halal certification status
(define-private (check-halal (product-id (string-ascii 64)))
    {
        product-id: product-id,
        is-certified: (is-some (get-valid-certification product-id cert-type-halal))
    }
)

;; Helper function to verify kosher certification status
(define-private (check-kosher (product-id (string-ascii 64)))
    {
        product-id: product-id,
        is-certified: (is-some (get-valid-certification product-id cert-type-kosher))
    }
)

;; Generic single certification verification helper
(define-private (check-single-cert (product-id (string-ascii 64)) (cert-type uint))
    {
        product-id: product-id,
        is-certified: (is-some (get-valid-certification product-id cert-type))
    }
)

;; Transfers product ownership to different manufacturer
(define-public (transfer-ownership 
    (product-id (string-ascii 64))
    (new-owner principal))
    (begin
        (asserts! (product-exists product-id) ERR-PRODUCT-NOT-FOUND)
        (asserts! (not (is-eq new-owner 'SP000000000000000000002Q6VF78)) ERR-INVALID-INPUT)
        
        (let ((product (unwrap! (get-product product-id) ERR-PRODUCT-NOT-FOUND)))
            (asserts! (is-eq tx-sender (get manufacturer product)) ERR-UNAUTHORIZED-ACCESS)
            
            (map-set registered-products
                { product-id: product-id }
                (merge product { manufacturer: new-owner })
            )
            
            (let ((current-event (var-get next-event-id)))
                (map-set chain-events
                    { product-id: product-id, event-number: current-event }
                    {
                        event-type: "OWNERSHIP-TRANSFER",
                        location: u"Transfer Location",
                        recorded-at-block: block-height,
                        handler: tx-sender,
                        description: u"Ownership transferred",
                        temperature: none,
                        humidity: none
                    }
                )
                (var-set next-event-id (+ current-event u1))
            )
            
            (ok true)
        )
    )
)

;; Emergency suspension of all contract operations
(define-public (emergency-pause)
    (begin
        (asserts! (is-eq tx-sender contract-admin) ERR-UNAUTHORIZED-ACCESS)
        (var-set contract-is-active false)
        (ok true)
    )
)

;; Resumes normal contract operations after emergency suspension
(define-public (resume-operations)
    (begin
        (asserts! (is-eq tx-sender contract-admin) ERR-UNAUTHORIZED-ACCESS)
        (var-set contract-is-active true)
        (ok true)
    )
)

;; Emergency revocation of certificate by contract administrator
(define-public (admin-revoke-cert
    (product-id (string-ascii 64))
    (cert-type uint)
    (reason (string-utf8 256)))
    (begin
        (asserts! (is-eq tx-sender contract-admin) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (product-exists product-id) ERR-PRODUCT-NOT-FOUND)
        (asserts! (is-valid-cert-type cert-type) ERR-INVALID-CERTIFICATE-TYPE)
        (asserts! (is-valid-utf8-256 reason u1) ERR-INVALID-INPUT)
        
        (match (map-get? product-certifications { product-id: product-id, cert-type: cert-type })
            cert (begin
                (map-set product-certifications
                    { product-id: product-id, cert-type: cert-type }
                    (merge cert { is-valid: false })
                )
                
                (let ((current-audit (var-get next-audit-id)))
                    (map-set audit-records
                        { product-id: product-id, record-number: current-audit }
                        {
                            cert-type: cert-type,
                            action: "EMERGENCY-REVOKED",
                            performed-at-block: block-height,
                            performer: tx-sender,
                            justification: reason
                        }
                    )
                    (var-set next-audit-id (+ current-audit u1))
                )
                
                (ok true)
            )
            ERR-CERTIFICATE-NOT-FOUND
        )
    )
)

;; Retrieves products by manufacturer (requires external indexing)
(define-read-only (get-by-manufacturer (manufacturer principal))
    (ok "Requires external indexing for optimal performance")
)

;; Verifies certificate document hash matches stored hash
(define-public (verify-hash 
    (product-id (string-ascii 64))
    (cert-type uint)
    (hash (buff 32)))
    (begin
        (asserts! (product-exists product-id) ERR-PRODUCT-NOT-FOUND)
        (asserts! (is-valid-cert-type cert-type) ERR-INVALID-CERTIFICATE-TYPE)
        (asserts! (is-valid-hash hash) ERR-INVALID-INPUT)
        
        (match (get-valid-certification product-id cert-type)
            cert (ok (is-eq (get document-hash cert) hash))
            ERR-CERTIFICATE-NOT-FOUND
        )
    )
)

;; Checks whether certification has expired based on block height
(define-read-only (is-cert-expired (product-id (string-ascii 64)) (cert-type uint))
    (match (map-get? product-certifications { product-id: product-id, cert-type: cert-type })
        cert (< (get expires-at-block cert) block-height)
        true
    )
)

;; Returns current contract operational statistics and state
(define-read-only (get-stats)
    {
        is-active: (var-get contract-is-active),
        next-event-id: (var-get next-event-id),
        next-audit-id: (var-get next-audit-id),
        current-block: block-height
    }
)

;; Validates product data integrity and returns status information
(define-read-only (validate-product (product-id (string-ascii 64)))
    (match (get-product product-id)
        product (ok {
            exists: true,
            is-active: (get is-active product),
            manufacturer: (get manufacturer product),
            registered-at: (get registered-at-block product)
        })
        (ok {
            exists: false,
            is-active: false,
            manufacturer: contract-admin,
            registered-at: u0
        })
    )
)

;; Verifies all certification types for specified product
(define-public (verify-all-certs (product-id (string-ascii 64)))
    (begin
        (asserts! (product-exists product-id) ERR-PRODUCT-NOT-FOUND)
        
        (let ((organic-ok (is-some (get-valid-certification product-id cert-type-organic)))
              (halal-ok (is-some (get-valid-certification product-id cert-type-halal)))
              (kosher-ok (is-some (get-valid-certification product-id cert-type-kosher)))
              (non-gmo-ok (is-some (get-valid-certification product-id cert-type-non-gmo)))
              (fair-trade-ok (is-some (get-valid-certification product-id cert-type-fair-trade)))
              (gluten-free-ok (is-some (get-valid-certification product-id cert-type-gluten-free)))
              (vegan-ok (is-some (get-valid-certification product-id cert-type-vegan))))
            (ok {
                product-id: product-id,
                organic: organic-ok,
                halal: halal-ok,
                kosher: kosher-ok,
                non-gmo: non-gmo-ok,
                fair-trade: fair-trade-ok,
                gluten-free: gluten-free-ok,
                vegan: vegan-ok,
                all-valid: (and organic-ok (and halal-ok (and kosher-ok (and non-gmo-ok (and fair-trade-ok (and gluten-free-ok vegan-ok))))))
            })
        )
    )
)

;; Verifies both organic and non-GMO certifications simultaneously
(define-public (verify-organic-non-gmo (product-id (string-ascii 64)))
    (begin
        (asserts! (product-exists product-id) ERR-PRODUCT-NOT-FOUND)
        
        (let ((organic-ok (is-some (get-valid-certification product-id cert-type-organic)))
              (non-gmo-ok (is-some (get-valid-certification product-id cert-type-non-gmo))))
            (ok {
                product-id: product-id,
                has-organic: organic-ok,
                has-non-gmo: non-gmo-ok,
                both-valid: (and organic-ok non-gmo-ok)
            })
        )
    )
)

;; Verifies religious dietary certifications (halal and kosher)
(define-public (verify-religious-certs (product-id (string-ascii 64)))
    (begin
        (asserts! (product-exists product-id) ERR-PRODUCT-NOT-FOUND)
        
        (let ((halal-ok (is-some (get-valid-certification product-id cert-type-halal)))
              (kosher-ok (is-some (get-valid-certification product-id cert-type-kosher))))
            (ok {
                product-id: product-id,
                has-halal: halal-ok,
                has-kosher: kosher-ok,
                has-religious-cert: (or halal-ok kosher-ok)
            })
        )
    )
)

;; Helper function for fold operation on certification verification
(define-private (verify-cert-fold (cert-type uint) (acc (list 7 bool)))
    (unwrap-panic (as-max-len? 
        (append acc (is-some (get-valid-certification "TEMP-ID" cert-type))) 
        u7))
)

;; Combines boolean results for verification operations
(define-private (combine-bools (current bool) (acc bool))
    (and current acc)
)

;; Single certification verification for analysis purposes
(define-private (verify-for-analysis (product-id (string-ascii 64)) (cert-type uint))
    (is-some (get-valid-certification product-id cert-type))
)

;; Initializes contract with default administrator inspector authorization
(define-public (init-admin-inspector)
    (begin
        (asserts! (is-eq tx-sender contract-admin) ERR-UNAUTHORIZED-ACCESS)
        
        (map-set inspector-authorizations
            { inspector: contract-admin, cert-type: cert-type-organic }
            {
                authorized-by: contract-admin,
                authorized-at-block: block-height,
                is-active: true,
                inspector-full-name: u"Contract Administrator - Default Inspector"
            }
        )
        
        (ok true)
    )
)