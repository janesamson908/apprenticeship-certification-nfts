;; Apprenticeship Registry Contract
;; Central registry for managing training organizations, programs, standards, and verification services
;; Provides authoritative lookup and validation for the apprenticeship certification ecosystem

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-invalid-data (err u203))
(define-constant err-already-exists (err u204))
(define-constant err-inactive-organization (err u205))
(define-constant err-program-not-approved (err u206))

;; Organization status constants
(define-constant org-status-pending u1)
(define-constant org-status-active u2)
(define-constant org-status-suspended u3)
(define-constant org-status-revoked u4)

;; Program approval status constants
(define-constant program-pending u1)
(define-constant program-approved u2)
(define-constant program-rejected u3)
(define-constant program-suspended u4)

;; Industry category constants
(define-constant industry-technology u1)
(define-constant industry-healthcare u2)
(define-constant industry-construction u3)
(define-constant industry-manufacturing u4)
(define-constant industry-finance u5)
(define-constant industry-hospitality u6)
(define-constant industry-other u7)

;; Data Variables
(define-data-var next-organization-id uint u1)
(define-data-var next-program-id uint u1)
(define-data-var next-standard-id uint u1)
(define-data-var total-organizations uint u0)
(define-data-var total-programs uint u0)
(define-data-var registry-active bool true)

;; Data Maps

;; Comprehensive organization registry
(define-map organization-registry
    { org-id: uint }
    {
        organization-address: principal,
        organization-name: (string-ascii 100),
        registration-number: (string-ascii 50),
        industry-category: uint,
        accreditation-level: (string-ascii 50),
        contact-person: (string-ascii 100),
        email: (string-ascii 100),
        phone: (string-ascii 20),
        website: (optional (string-ascii 100)),
        address: (string-ascii 200),
        status: uint,
        registration-date: uint,
        last-audit-date: (optional uint),
        compliance-score: uint
    }
)

;; Program registry with detailed information
(define-map program-registry
    { program-id: uint }
    {
        organization-id: uint,
        program-name: (string-ascii 100),
        program-code: (string-ascii 20),
        industry-category: uint,
        skill-level: uint,
        duration-months: uint,
        credit-hours: uint,
        prerequisites: (string-ascii 200),
        learning-outcomes: (string-ascii 500),
        assessment-methods: (string-ascii 300),
        certification-type: (string-ascii 50),
        approval-status: uint,
        approval-date: (optional uint),
        expiry-date: (optional uint),
        enrollment-capacity: uint,
        fees: uint
    }
)

;; Skill standards and requirements
(define-map skill-standards
    { standard-id: uint }
    {
        skill-name: (string-ascii 100),
        industry-category: uint,
        competency-level: uint,
        required-hours: uint,
        assessment-criteria: (string-ascii 400),
        validity-period: uint,
        created-by: principal,
        creation-date: uint,
        version: uint,
        active: bool
    }
)

;; Organization authorization mapping
(define-map organization-authorization
    { organization: principal }
    {
        org-id: uint,
        authorized: bool,
        authorization-date: uint,
        authorized-programs: (list 50 uint),
        restrictions: (optional (string-ascii 200))
    }
)

;; Program approval tracking
(define-map program-approvals
    { program-id: uint }
    {
        submitted-by: principal,
        reviewed-by: (optional principal),
        submission-date: uint,
        review-date: (optional uint),
        approval-notes: (string-ascii 300),
        conditions: (optional (string-ascii 200))
    }
)

;; Industry statistics and metrics
(define-map industry-metrics
    { industry-category: uint }
    {
        total-organizations: uint,
        total-programs: uint,
        active-apprentices: uint,
        completed-certifications: uint,
        average-completion-rate: uint,
        last-updated: uint
    }
)

;; Compliance and audit records
(define-map compliance-records
    { org-id: uint, audit-date: uint }
    {
        auditor: principal,
        compliance-score: uint,
        violations: (list 10 (string-ascii 100)),
        recommendations: (string-ascii 400),
        next-audit-date: uint,
        certificate-valid: bool
    }
)

;; Registry administrators
(define-map registry-admins
    { admin: principal }
    {
        authorized: bool,
        permissions: (list 10 (string-ascii 50)),
        assigned-date: uint,
        assigned-by: principal
    }
)

;; Private Functions

;; Check if sender is contract owner
(define-private (is-owner (sender principal))
    (is-eq sender contract-owner)
)

;; Check if sender is authorized admin
(define-private (is-authorized-admin (sender principal))
    (match (map-get? registry-admins { admin: sender })
        admin-data (get authorized admin-data)
        false
    )
)

;; Check if organization is active
(define-private (is-organization-active (org-id uint))
    (match (map-get? organization-registry { org-id: org-id })
        org-data (is-eq (get status org-data) org-status-active)
        false
    )
)

;; Validate industry category
(define-private (is-valid-industry (category uint))
    (and (>= category industry-technology) (<= category industry-other))
)

;; Update industry metrics
(define-private (update-industry-metrics (industry-category uint) (increment-orgs bool) (increment-programs bool))
    (let
        (
            (current-metrics (default-to
                {
                    total-organizations: u0,
                    total-programs: u0,
                    active-apprentices: u0,
                    completed-certifications: u0,
                    average-completion-rate: u0,
                    last-updated: u0
                }
                (map-get? industry-metrics { industry-category: industry-category })
            ))
        )
        (map-set industry-metrics
            { industry-category: industry-category }
            {
                total-organizations: (if increment-orgs 
                    (+ (get total-organizations current-metrics) u1)
                    (get total-organizations current-metrics)
                ),
                total-programs: (if increment-programs
                    (+ (get total-programs current-metrics) u1)
                    (get total-programs current-metrics)
                ),
                active-apprentices: (get active-apprentices current-metrics),
                completed-certifications: (get completed-certifications current-metrics),
                average-completion-rate: (get average-completion-rate current-metrics),
                last-updated: stacks-block-height
            }
        )
    )
)

;; Public Functions

;; Initialize registry (owner only)
(define-public (initialize-registry)
    (begin
        (asserts! (is-owner tx-sender) err-owner-only)
        (map-set registry-admins
            { admin: contract-owner }
            {
                authorized: true,
                permissions: (list "all"),
                assigned-date: stacks-block-height,
                assigned-by: contract-owner
            }
        )
        (ok true)
    )
)

;; Add registry administrator (owner only)
(define-public (add-admin
    (admin principal)
    (permissions (list 10 (string-ascii 50)))
)
    (begin
        (asserts! (is-owner tx-sender) err-owner-only)
        (map-set registry-admins
            { admin: admin }
            {
                authorized: true,
                permissions: permissions,
                assigned-date: stacks-block-height,
                assigned-by: tx-sender
            }
        )
        (ok true)
    )
)

;; Register training organization (admin only)
(define-public (register-training-organization
    (organization-address principal)
    (organization-name (string-ascii 100))
    (registration-number (string-ascii 50))
    (industry-category uint)
    (accreditation-level (string-ascii 50))
    (contact-person (string-ascii 100))
    (email (string-ascii 100))
    (phone (string-ascii 20))
    (website (optional (string-ascii 100)))
    (address (string-ascii 200))
)
    (begin
        (asserts! (or (is-owner tx-sender) (is-authorized-admin tx-sender)) err-unauthorized)
        (asserts! (is-valid-industry industry-category) err-invalid-data)
        (asserts! (var-get registry-active) err-unauthorized)
        
        (let
            (
                (org-id (var-get next-organization-id))
            )
            ;; Register organization
            (map-set organization-registry
                { org-id: org-id }
                {
                    organization-address: organization-address,
                    organization-name: organization-name,
                    registration-number: registration-number,
                    industry-category: industry-category,
                    accreditation-level: accreditation-level,
                    contact-person: contact-person,
                    email: email,
                    phone: phone,
                    website: website,
                    address: address,
                    status: org-status-pending,
                    registration-date: stacks-block-height,
                    last-audit-date: none,
                    compliance-score: u0
                }
            )
            
            ;; Create authorization record
            (map-set organization-authorization
                { organization: organization-address }
                {
                    org-id: org-id,
                    authorized: false,
                    authorization-date: stacks-block-height,
                    authorized-programs: (list),
                    restrictions: none
                }
            )
            
            ;; Update counters
            (var-set next-organization-id (+ org-id u1))
            (var-set total-organizations (+ (var-get total-organizations) u1))
            (update-industry-metrics industry-category true false)
            
            (ok org-id)
        )
    )
)

;; Approve organization (admin only)
(define-public (approve-organization (org-id uint) (authorized-programs (list 50 uint)))
    (begin
        (asserts! (or (is-owner tx-sender) (is-authorized-admin tx-sender)) err-unauthorized)
        
        (let
            (
                (org-data (unwrap! (map-get? organization-registry { org-id: org-id }) err-not-found))
            )
            ;; Update organization status
            (map-set organization-registry
                { org-id: org-id }
                (merge org-data { status: org-status-active, compliance-score: u100 })
            )
            
            ;; Update authorization
            (map-set organization-authorization
                { organization: (get organization-address org-data) }
                {
                    org-id: org-id,
                    authorized: true,
                    authorization-date: stacks-block-height,
                    authorized-programs: authorized-programs,
                    restrictions: none
                }
            )
            
            (ok true)
        )
    )
)

;; Submit program for approval (authorized organization only)
(define-public (submit-program-for-approval
    (program-name (string-ascii 100))
    (program-code (string-ascii 20))
    (industry-category uint)
    (skill-level uint)
    (duration-months uint)
    (credit-hours uint)
    (prerequisites (string-ascii 200))
    (learning-outcomes (string-ascii 500))
    (assessment-methods (string-ascii 300))
    (certification-type (string-ascii 50))
    (enrollment-capacity uint)
    (fees uint)
)
    (let
        (
            (program-id (var-get next-program-id))
            (auth-data (unwrap! (map-get? organization-authorization { organization: tx-sender }) err-unauthorized))
        )
        (asserts! (get authorized auth-data) err-unauthorized)
        (asserts! (is-valid-industry industry-category) err-invalid-data)
        
        ;; Create program record
        (map-set program-registry
            { program-id: program-id }
            {
                organization-id: (get org-id auth-data),
                program-name: program-name,
                program-code: program-code,
                industry-category: industry-category,
                skill-level: skill-level,
                duration-months: duration-months,
                credit-hours: credit-hours,
                prerequisites: prerequisites,
                learning-outcomes: learning-outcomes,
                assessment-methods: assessment-methods,
                certification-type: certification-type,
                approval-status: program-pending,
                approval-date: none,
                expiry-date: none,
                enrollment-capacity: enrollment-capacity,
                fees: fees
            }
        )
        
        ;; Create approval tracking record
        (map-set program-approvals
            { program-id: program-id }
            {
                submitted-by: tx-sender,
                reviewed-by: none,
                submission-date: stacks-block-height,
                review-date: none,
                approval-notes: "",
                conditions: none
            }
        )
        
        (var-set next-program-id (+ program-id u1))
        (ok program-id)
    )
)

;; Approve program (admin only)
(define-public (approve-program (program-id uint) (approval-notes (string-ascii 300)) (validity-years uint))
    (begin
        (asserts! (or (is-owner tx-sender) (is-authorized-admin tx-sender)) err-unauthorized)
        
        (let
            (
                (program-data (unwrap! (map-get? program-registry { program-id: program-id }) err-not-found))
                (expiry-date (+ stacks-block-height (* validity-years u52560))) ;; Approximate blocks per year
            )
            ;; Update program status
            (map-set program-registry
                { program-id: program-id }
                (merge program-data {
                    approval-status: program-approved,
                    approval-date: (some stacks-block-height),
                    expiry-date: (some expiry-date)
                })
            )
            
            ;; Update approval tracking
            (let
                (
                    (approval-data (unwrap! (map-get? program-approvals { program-id: program-id }) err-not-found))
                )
                (map-set program-approvals
                    { program-id: program-id }
                    (merge approval-data {
                        reviewed-by: (some tx-sender),
                        review-date: (some stacks-block-height),
                        approval-notes: approval-notes
                    })
                )
            )
            
            ;; Update counters and metrics
            (var-set total-programs (+ (var-get total-programs) u1))
            (update-industry-metrics (get industry-category program-data) false true)
            
            (ok true)
        )
    )
)

;; Create skill standard (admin only)
(define-public (create-skill-standard
    (skill-name (string-ascii 100))
    (industry-category uint)
    (competency-level uint)
    (required-hours uint)
    (assessment-criteria (string-ascii 400))
    (validity-period uint)
)
    (begin
        (asserts! (or (is-owner tx-sender) (is-authorized-admin tx-sender)) err-unauthorized)
        (asserts! (is-valid-industry industry-category) err-invalid-data)
        
        (let
            (
                (standard-id (var-get next-standard-id))
            )
            (map-set skill-standards
                { standard-id: standard-id }
                {
                    skill-name: skill-name,
                    industry-category: industry-category,
                    competency-level: competency-level,
                    required-hours: required-hours,
                    assessment-criteria: assessment-criteria,
                    validity-period: validity-period,
                    created-by: tx-sender,
                    creation-date: stacks-block-height,
                    version: u1,
                    active: true
                }
            )
            
            (var-set next-standard-id (+ standard-id u1))
            (ok standard-id)
        )
    )
)

;; Read-Only Functions

;; Get organization information
(define-read-only (get-organization-info (org-id uint))
    (map-get? organization-registry { org-id: org-id })
)

;; Get program information
(define-read-only (get-program-info (program-id uint))
    (map-get? program-registry { program-id: program-id })
)

;; Get skill standard information
(define-read-only (get-skill-standard (standard-id uint))
    (map-get? skill-standards { standard-id: standard-id })
)

;; Check organization authorization
(define-read-only (check-organization-authorization (organization principal))
    (map-get? organization-authorization { organization: organization })
)

;; Get industry metrics
(define-read-only (get-industry-metrics (industry-category uint))
    (map-get? industry-metrics { industry-category: industry-category })
)

;; Get registry statistics
(define-read-only (get-registry-stats)
    {
        total-organizations: (var-get total-organizations),
        total-programs: (var-get total-programs),
        next-organization-id: (var-get next-organization-id),
        next-program-id: (var-get next-program-id),
        registry-active: (var-get registry-active)
    }
)

;; Verify program approval status
(define-read-only (is-program-approved (program-id uint))
    (match (map-get? program-registry { program-id: program-id })
        program-data
        (and
            (is-eq (get approval-status program-data) program-approved)
            (match (get expiry-date program-data)
                expiry (> expiry stacks-block-height)
                false
            )
        )
        false
    )
)

;; Get compliance record
(define-read-only (get-compliance-record (org-id uint) (audit-date uint))
    (map-get? compliance-records { org-id: org-id, audit-date: audit-date })
)

