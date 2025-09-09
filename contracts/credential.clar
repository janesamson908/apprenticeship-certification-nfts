;; Apprenticeship Certification NFT Contract
;; A comprehensive system for issuing, managing, and verifying apprenticeship certificates as NFTs
;; Implements SIP-009 NFT standard with enhanced metadata for skill validation

;; Note: No external traits used to meet project requirement

;; Define NFT token
(define-non-fungible-token apprenticeship-certificate uint)

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-token-owner (err u101))
(define-constant err-not-found (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-data (err u104))
(define-constant err-already-exists (err u105))
(define-constant err-expired-certificate (err u106))
(define-constant err-invalid-organization (err u107))

;; Certificate status constants
(define-constant status-active u1)
(define-constant status-suspended u2)
(define-constant status-revoked u3)
(define-constant status-expired u4)

;; Skill level constants
(define-constant level-beginner u1)
(define-constant level-intermediate u2)
(define-constant level-advanced u3)
(define-constant level-expert u4)

;; Data Variables
(define-data-var last-token-id uint u0)
(define-data-var total-certificates uint u0)
(define-data-var contract-uri (optional (string-utf8 256)) none)

;; Data Maps

;; Certificate metadata and details
(define-map certificate-data
    { token-id: uint }
    {
        apprentice: principal,
        organization: principal,
        program-id: uint,
        skill-category: (string-ascii 50),
        skill-level: uint,
        completion-date: uint,
        expiry-date: uint,
        certificate-hash: (buff 32),
        status: uint,
        metadata-uri: (optional (string-utf8 256))
    }
)

;; Detailed skill information
(define-map skill-details
    { token-id: uint }
    {
        skills-acquired: (list 10 (string-ascii 100)),
        competencies: (list 5 (string-ascii 100)),
        assessment-scores: (list 10 uint),
        practical-hours: uint,
        theory-hours: uint,
        mentor: (optional principal),
        verification-notes: (string-ascii 500)
    }
)

;; Program information
(define-map apprenticeship-programs
    { program-id: uint }
    {
        program-name: (string-ascii 100),
        duration-weeks: uint,
        skill-category: (string-ascii 50),
        required-level: uint,
        accreditation: (string-ascii 100),
        active: bool
    }
)

;; Authorized training organizations
(define-map training-organizations
    { organization: principal }
    {
        name: (string-ascii 100),
        certification: (string-ascii 100),
        active: bool,
        authorized-programs: (list 20 uint),
        contact-info: (string-ascii 200)
    }
)

;; Certificate verification tracking
(define-map verification-log
    { token-id: uint, verifier: principal }
    { verification-date: uint, verification-purpose: (string-ascii 100) }
)

;; Apprentice profiles
(define-map apprentice-profiles
    { apprentice: principal }
    {
        total-certificates: uint,
        active-certificates: uint,
        skill-categories: (list 10 (string-ascii 50)),
        latest-certificate: (optional uint)
    }
)

;; Organization statistics
(define-map organization-stats
    { organization: principal }
    {
        certificates-issued: uint,
        active-programs: uint,
        reputation-score: uint,
        last-activity: uint
    }
)

;; Private Functions

;; Check if sender is contract owner
(define-private (is-owner (sender principal))
    (is-eq sender contract-owner)
)

;; Check if sender is authorized organization
(define-private (is-authorized-organization (sender principal))
    (match (map-get? training-organizations { organization: sender })
        org-data (get active org-data)
        false
    )
)

;; Validate certificate data
(define-private (is-valid-certificate-data 
    (skill-category (string-ascii 50))
    (skill-level uint)
    (program-id uint)
    (completion-date uint)
    (expiry-date uint))
    (and
        (> (len skill-category) u0)
        (and (>= skill-level level-beginner) (<= skill-level level-expert))
        (> program-id u0)
        (> completion-date u0)
        (> expiry-date completion-date)
    )
)

;; Update apprentice profile
(define-private (update-apprentice-profile (apprentice principal) (token-id uint) (skill-category (string-ascii 50)))
    (let
        (
            (current-profile (default-to
                {
                    total-certificates: u0,
                    active-certificates: u0,
                    skill-categories: (list),
                    latest-certificate: none
                }
                (map-get? apprentice-profiles { apprentice: apprentice })
            ))
            (updated-skills (unwrap-panic (as-max-len? (append (get skill-categories current-profile) skill-category) u10)))
        )
        (map-set apprentice-profiles
            { apprentice: apprentice }
            {
                total-certificates: (+ (get total-certificates current-profile) u1),
                active-certificates: (+ (get active-certificates current-profile) u1),
                skill-categories: updated-skills,
                latest-certificate: (some token-id)
            }
        )
    )
)

;; Update organization statistics
(define-private (update-organization-stats (organization principal))
    (let
        (
            (current-stats (default-to
                {
                    certificates-issued: u0,
                    active-programs: u0,
                    reputation-score: u100,
                    last-activity: u0
                }
                (map-get? organization-stats { organization: organization })
            ))
        )
        (map-set organization-stats
            { organization: organization }
            {
                certificates-issued: (+ (get certificates-issued current-stats) u1),
                active-programs: (get active-programs current-stats),
                reputation-score: (get reputation-score current-stats),
                last-activity: stacks-block-height
            }
        )
    )
)

;; SIP-009 Implementation

;; Get last token ID
(define-read-only (get-last-token-id)
    (ok (var-get last-token-id))
)

;; Get token URI
(define-read-only (get-token-uri (token-id uint))
    (match (map-get? certificate-data { token-id: token-id })
        certificate-info (ok (get metadata-uri certificate-info))
        (err err-not-found)
    )
)

;; Get owner of token
(define-read-only (get-owner (token-id uint))
    (ok (nft-get-owner? apprenticeship-certificate token-id))
)

;; Transfer function
(define-public (transfer (token-id uint) (sender principal) (recipient principal))
    (begin
        (asserts! (is-eq tx-sender sender) err-not-token-owner)
        (asserts! (is-some (nft-get-owner? apprenticeship-certificate token-id)) err-not-found)
        (nft-transfer? apprenticeship-certificate token-id sender recipient)
    )
)

;; Public Functions

;; Initialize contract (owner only)
(define-public (initialize (contract-metadata-uri (string-utf8 256)))
    (begin
        (asserts! (is-owner tx-sender) err-owner-only)
        (var-set contract-uri (some contract-metadata-uri))
        (ok true)
    )
)

;; Register training organization (owner only)
(define-public (register-organization
    (organization principal)
    (name (string-ascii 100))
    (certification (string-ascii 100))
    (contact-info (string-ascii 200))
    (authorized-programs (list 20 uint))
)
    (begin
        (asserts! (is-owner tx-sender) err-owner-only)
        (asserts! (is-none (map-get? training-organizations { organization: organization })) err-already-exists)
        
        (map-set training-organizations
            { organization: organization }
            {
                name: name,
                certification: certification,
                active: true,
                authorized-programs: authorized-programs,
                contact-info: contact-info
            }
        )
        
        ;; Initialize organization stats
        (map-set organization-stats
            { organization: organization }
            {
                certificates-issued: u0,
                active-programs: u0,
                reputation-score: u100,
                last-activity: stacks-block-height
            }
        )
        
        (ok true)
    )
)

;; Add apprenticeship program (authorized organization only)
(define-public (add-program
    (program-id uint)
    (program-name (string-ascii 100))
    (duration-weeks uint)
    (skill-category (string-ascii 50))
    (required-level uint)
    (accreditation (string-ascii 100))
)
    (begin
        (asserts! (is-authorized-organization tx-sender) err-unauthorized)
        (asserts! (is-none (map-get? apprenticeship-programs { program-id: program-id })) err-already-exists)
        (asserts! (and (>= required-level level-beginner) (<= required-level level-expert)) err-invalid-data)
        
        (map-set apprenticeship-programs
            { program-id: program-id }
            {
                program-name: program-name,
                duration-weeks: duration-weeks,
                skill-category: skill-category,
                required-level: required-level,
                accreditation: accreditation,
                active: true
            }
        )
        
        (ok program-id)
    )
)

;; Mint apprenticeship certificate (authorized organization only)
(define-public (mint-certificate
    (recipient principal)
    (program-id uint)
    (skill-category (string-ascii 50))
    (skill-level uint)
    (completion-date uint)
    (expiry-date uint)
    (certificate-hash (buff 32))
    (metadata-uri (optional (string-utf8 256)))
    (skills-acquired (list 10 (string-ascii 100)))
    (competencies (list 5 (string-ascii 100)))
    (assessment-scores (list 10 uint))
    (practical-hours uint)
    (theory-hours uint)
    (mentor (optional principal))
    (verification-notes (string-ascii 500))
)
    (let
        (
            (token-id (+ (var-get last-token-id) u1))
        )
        (asserts! (is-authorized-organization tx-sender) err-unauthorized)
        (asserts! (is-valid-certificate-data skill-category skill-level program-id completion-date expiry-date) err-invalid-data)
        
        ;; Mint the NFT
        (try! (nft-mint? apprenticeship-certificate token-id recipient))
        
        ;; Store certificate metadata
        (map-set certificate-data
            { token-id: token-id }
            {
                apprentice: recipient,
                organization: tx-sender,
                program-id: program-id,
                skill-category: skill-category,
                skill-level: skill-level,
                completion-date: completion-date,
                expiry-date: expiry-date,
                certificate-hash: certificate-hash,
                status: status-active,
                metadata-uri: metadata-uri
            }
        )
        
        ;; Store detailed skill information
        (map-set skill-details
            { token-id: token-id }
            {
                skills-acquired: skills-acquired,
                competencies: competencies,
                assessment-scores: assessment-scores,
                practical-hours: practical-hours,
                theory-hours: theory-hours,
                mentor: mentor,
                verification-notes: verification-notes
            }
        )
        
        ;; Update counters and profiles
        (var-set last-token-id token-id)
        (var-set total-certificates (+ (var-get total-certificates) u1))
        (update-apprentice-profile recipient token-id skill-category)
        (update-organization-stats tx-sender)
        
        (ok token-id)
    )
)

;; Revoke certificate (owner or issuing organization only)
(define-public (revoke-certificate (token-id uint) (reason (string-ascii 200)))
    (let
        (
            (certificate (unwrap! (map-get? certificate-data { token-id: token-id }) err-not-found))
        )
        (asserts! (or (is-owner tx-sender) (is-eq tx-sender (get organization certificate))) err-unauthorized)
        
        ;; Update certificate status
        (map-set certificate-data
            { token-id: token-id }
            (merge certificate { status: status-revoked })
        )
        
        (ok true)
    )
)

;; Verify certificate (public function for verification tracking)
(define-public (verify-certificate (token-id uint) (verification-purpose (string-ascii 100)))
    (let
        (
            (certificate (unwrap! (map-get? certificate-data { token-id: token-id }) err-not-found))
        )
        ;; Log verification
        (map-set verification-log
            { token-id: token-id, verifier: tx-sender }
            { verification-date: stacks-block-height, verification-purpose: verification-purpose }
        )
        
        (ok {
            valid: (is-eq (get status certificate) status-active),
            certificate: certificate
        })
    )
)

;; Read-Only Functions

;; Get certificate information
(define-read-only (get-certificate-info (token-id uint))
    (map-get? certificate-data { token-id: token-id })
)

;; Get skill details
(define-read-only (get-skill-details (token-id uint))
    (map-get? skill-details { token-id: token-id })
)

;; Get program information
(define-read-only (get-program-info (program-id uint))
    (map-get? apprenticeship-programs { program-id: program-id })
)

;; Get organization information
(define-read-only (get-organization-info (organization principal))
    (map-get? training-organizations { organization: organization })
)

;; Get apprentice profile
(define-read-only (get-apprentice-profile (apprentice principal))
    (map-get? apprentice-profiles { apprentice: apprentice })
)

;; Check if certificate is valid and active
(define-read-only (is-certificate-valid (token-id uint))
    (match (map-get? certificate-data { token-id: token-id })
        certificate
        (and
            (is-eq (get status certificate) status-active)
            (> (get expiry-date certificate) stacks-block-height)
        )
        false
    )
)

;; Get organization statistics
(define-read-only (get-organization-stats (organization principal))
    (map-get? organization-stats { organization: organization })
)

;; Get contract statistics
(define-read-only (get-contract-stats)
    {
        total-certificates: (var-get total-certificates),
        last-token-id: (var-get last-token-id)
    }
)

