# Food Safety Certification and Supply Chain Traceability Platform

## Overview

This smart contract provides a comprehensive blockchain-based system for managing food safety certifications, inspector credentials, supply chain tracking with environmental monitoring, and immutable audit trails. The platform ensures full transparency throughout the entire product lifecycle from manufacturing to distribution.

## Features

### Core Functionality

- **Product Registration**: Register food products with complete manufacturing metadata including batch numbers, production dates, and origin information
- **Certification Management**: Issue, renew, and revoke multiple types of food safety certifications
- **Inspector Authorization**: Manage authorized inspectors with specific certification type permissions
- **Supply Chain Tracking**: Record supply chain events with location and environmental data (temperature, humidity)
- **Audit Trail**: Maintain immutable records of all certification actions
- **Batch Operations**: Verify certifications for multiple products simultaneously

### Supported Certification Types

1. Organic (cert-type-organic)
2. Halal (cert-type-halal)
3. Kosher (cert-type-kosher)
4. Non-GMO (cert-type-non-gmo)
5. Fair Trade (cert-type-fair-trade)
6. Gluten-Free (cert-type-gluten-free)
7. Vegan (cert-type-vegan)

## Contract Architecture

### Data Structures

**registered-products**: Stores complete product information including manufacturer, name, category, origin, production date, and batch number

**product-certifications**: Tracks issued certifications with inspector information, expiration dates, document hashes, and validity status

**inspector-authorizations**: Maps inspectors to their authorized certification types with activation status

**chain-events**: Records supply chain events with environmental monitoring data

**audit-records**: Maintains comprehensive audit trail for all certification actions

### Error Codes

- `ERR-UNAUTHORIZED-ACCESS (u1001)`: Caller lacks required permissions
- `ERR-PRODUCT-NOT-FOUND (u1002)`: Product does not exist in registry
- `ERR-CERTIFICATE-NOT-FOUND (u1003)`: Certificate does not exist
- `ERR-INVALID-CERTIFICATE-TYPE (u1004)`: Invalid certification type specified
- `ERR-PRODUCT-ALREADY-EXISTS (u1005)`: Product ID already registered
- `ERR-CERTIFICATE-EXPIRED (u1006)`: Certificate has expired
- `ERR-INSPECTOR-NOT-AUTHORIZED (u1007)`: Inspector not authorized for certification type
- `ERR-INVALID-INPUT (u1008)`: Invalid input parameters
- `ERR-CERTIFICATE-ALREADY-ISSUED (u1009)`: Valid certificate already exists
- `ERR-SUPPLY-CHAIN-EVENT-NOT-FOUND (u1010)`: Supply chain event does not exist

## Public Functions

### Product Management

**register-product**
```clarity
(register-product 
    (product-id (string-ascii 64))
    (name (string-utf8 256))
    (category (string-ascii 32))
    (origin (string-utf8 128))
    (production-date uint)
    (batch-number (string-ascii 32)))
```
Registers a new food product with manufacturing details. Only callable when contract is active.

**set-product-status**
```clarity
(set-product-status (product-id (string-ascii 64)) (new-status bool))
```
Updates product active status. Only callable by product manufacturer.

**transfer-ownership**
```clarity
(transfer-ownership 
    (product-id (string-ascii 64))
    (new-owner principal))
```
Transfers product ownership to a different manufacturer. Records transfer in supply chain events.

### Inspector Management

**authorize-inspector**
```clarity
(authorize-inspector 
    (inspector principal)
    (cert-type uint)
    (inspector-name (string-utf8 128)))
```
Grants inspector authorization for specific certification type. Admin only.

**revoke-inspector**
```clarity
(revoke-inspector (inspector principal) (cert-type uint))
```
Revokes inspector authorization for specified certification type. Admin only.

### Certification Operations

**issue-certification**
```clarity
(issue-certification
    (product-id (string-ascii 64))
    (cert-type uint)
    (expires-at-block uint)
    (document-hash (buff 32))
    (notes (string-utf8 512)))
```
Issues new food safety certification. Only callable by authorized inspectors. Creates audit record.

**renew-certification**
```clarity
(renew-certification
    (product-id (string-ascii 64))
    (cert-type uint)
    (new-expiry uint)
    (new-hash (buff 32))
    (notes (string-utf8 512)))
```
Renews existing certification with updated expiration and documentation. Creates audit record.

**revoke-certification**
```clarity
(revoke-certification
    (product-id (string-ascii 64))
    (cert-type uint)
    (reason (string-utf8 256)))
```
Revokes product certification due to violations or non-compliance. Creates audit record.

**admin-revoke-cert**
```clarity
(admin-revoke-cert
    (product-id (string-ascii 64))
    (cert-type uint)
    (reason (string-utf8 256)))
```
Emergency revocation of certificate by contract administrator. Creates audit record with "EMERGENCY-REVOKED" action.

### Supply Chain Tracking

**record-event**
```clarity
(record-event
    (product-id (string-ascii 64))
    (event-type (string-ascii 32))
    (location (string-utf8 128))
    (description (string-utf8 256))
    (temperature (optional int))
    (humidity (optional uint)))
```
Records supply chain event with location and environmental data. Callable by manufacturer or authorized inspectors.

### Verification Functions

**batch-verify-organic**
```clarity
(batch-verify-organic (product-ids (list 10 (string-ascii 64))))
```
Batch verification of organic certifications for up to 10 products.

**batch-verify-halal**
```clarity
(batch-verify-halal (product-ids (list 10 (string-ascii 64))))
```
Batch verification of halal certifications for up to 10 products.

**batch-verify-kosher**
```clarity
(batch-verify-kosher (product-ids (list 10 (string-ascii 64))))
```
Batch verification of kosher certifications for up to 10 products.

**verify-all-certs**
```clarity
(verify-all-certs (product-id (string-ascii 64)))
```
Verifies all certification types for specified product.

**verify-organic-non-gmo**
```clarity
(verify-organic-non-gmo (product-id (string-ascii 64)))
```
Verifies both organic and non-GMO certifications simultaneously.

**verify-religious-certs**
```clarity
(verify-religious-certs (product-id (string-ascii 64)))
```
Verifies religious dietary certifications (halal and kosher).

**verify-hash**
```clarity
(verify-hash 
    (product-id (string-ascii 64))
    (cert-type uint)
    (hash (buff 32)))
```
Verifies certificate document hash matches stored hash.

### Emergency Operations

**emergency-pause**
```clarity
(emergency-pause)
```
Emergency suspension of all contract operations. Admin only.

**resume-operations**
```clarity
(resume-operations)
```
Resumes normal contract operations after emergency suspension. Admin only.

## Read-Only Functions

**get-product**
```clarity
(get-product (product-id (string-ascii 64)))
```
Retrieves complete product information by identifier.

**get-valid-certification**
```clarity
(get-valid-certification (product-id (string-ascii 64)) (cert-type uint))
```
Retrieves active certification if valid and not expired.

**get-all-certifications**
```clarity
(get-all-certifications (product-id (string-ascii 64)))
```
Retrieves all valid certifications for a product.

**get-chain-event**
```clarity
(get-chain-event (product-id (string-ascii 64)) (event-number uint))
```
Retrieves specific supply chain event by sequence number.

**get-audit-record**
```clarity
(get-audit-record (product-id (string-ascii 64)) (record-number uint))
```
Retrieves specific audit trail entry by sequence number.

**is-inspector-authorized**
```clarity
(is-inspector-authorized (inspector principal) (cert-type uint))
```
Verifies inspector has active authorization for certification type.

**is-valid-cert-type**
```clarity
(is-valid-cert-type (cert-type uint))
```
Validates certification type is within supported range (1-7).

**product-exists**
```clarity
(product-exists (product-id (string-ascii 64)))
```
Checks if product exists in registry.

**is-cert-expired**
```clarity
(is-cert-expired (product-id (string-ascii 64)) (cert-type uint))
```
Checks whether certification has expired based on block height.

**get-stats**
```clarity
(get-stats)
```
Returns current contract operational statistics and state.

**validate-product**
```clarity
(validate-product (product-id (string-ascii 64)))
```
Validates product data integrity and returns status information.

## Input Validation

The contract implements comprehensive input validation:

- Product IDs: 1-64 ASCII characters
- Product names: Minimum 1 UTF-8 character, maximum 256
- Categories: Minimum 1 ASCII character, maximum 32
- Origins: Minimum 1 UTF-8 character, maximum 128
- Batch numbers: Valid format, maximum 32 characters
- Temperature: Range -100 to 100
- Humidity: Range 0 to 100 percent
- Document hashes: Must be valid 32-byte buffer

## Usage Example

```clarity
;; Register a product
(contract-call? .food-safety register-product 
    "PROD-001" 
    u"Organic Apples" 
    "FRUIT" 
    u"Washington State, USA" 
    u1234567890 
    "BATCH-2024-001")

;; Authorize an inspector
(contract-call? .food-safety authorize-inspector 
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
    u1
    u"John Smith - Certified Organic Inspector")

;; Issue organic certification
(contract-call? .food-safety issue-certification
    "PROD-001"
    u1
    u2000000
    0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef
    u"Passed all organic certification requirements")

;; Record supply chain event
(contract-call? .food-safety record-event
    "PROD-001"
    "TRANSPORT"
    u"Distribution Center, Seattle"
    u"Product received at distribution center"
    (some 4)
    (some u65))
```

## Security Considerations

- Contract admin is set at deployment and cannot be changed
- Inspector authorizations can only be granted/revoked by admin
- Product manufacturers can only modify their own products
- Certifications can only be issued by authorized inspectors
- Emergency pause functionality allows admin to halt operations
- All certification actions create immutable audit records
- Document hashes provide cryptographic proof of certification documents