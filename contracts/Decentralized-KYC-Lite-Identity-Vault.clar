(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-consent (err u104))
(define-constant err-claim-revoked (err u105))

(define-map identity-vaults
  { user: principal }
  {
    created-at: uint,
    active: bool,
    consent-expiry: uint
  }
)

(define-map verifiable-claims
  { user: principal, claim-type: (string-ascii 50) }
  {
    claim-data: (string-ascii 500),
    verified-by: principal,
    created-at: uint,
    expires-at: uint,
    revoked: bool
  }
)

(define-map access-permissions
  { user: principal, requester: principal, claim-type: (string-ascii 50) }
  {
    granted: bool,
    expires-at: uint,
    purpose: (string-ascii 200)
  }
)

(define-map trusted-verifiers
  { verifier: principal }
  { active: bool, added-at: uint }
)

(define-data-var total-vaults uint u0)
(define-data-var total-claims uint u0)

(define-public (create-identity-vault (consent-duration uint))
  (let
    (
      (current-height stacks-block-height)
      (user tx-sender)
    )
    (asserts! (is-none (map-get? identity-vaults { user: user })) err-already-exists)
    (map-set identity-vaults
      { user: user }
      {
        created-at: current-height,
        active: true,
        consent-expiry: (+ current-height consent-duration)
      }
    )
    (var-set total-vaults (+ (var-get total-vaults) u1))
    (ok true)
  )
)

(define-public (add-verifiable-claim (claim-type (string-ascii 50)) (claim-data (string-ascii 500)) (expires-in uint))
  (let
    (
      (user tx-sender)
      (current-height stacks-block-height)
      (vault (unwrap! (map-get? identity-vaults { user: user }) err-not-found))
    )
    (asserts! (get active vault) err-unauthorized)
    (asserts! (>= (get consent-expiry vault) current-height) err-invalid-consent)
    (asserts! (is-none (map-get? verifiable-claims { user: user, claim-type: claim-type })) err-already-exists)
    (map-set verifiable-claims
      { user: user, claim-type: claim-type }
      {
        claim-data: claim-data,
        verified-by: user,
        created-at: current-height,
        expires-at: (+ current-height expires-in),
        revoked: false
      }
    )
    (var-set total-claims (+ (var-get total-claims) u1))
    (ok true)
  )
)

(define-public (verify-claim (user principal) (claim-type (string-ascii 50)))
  (let
    (
      (verifier tx-sender)
      (current-height stacks-block-height)
    )
    (asserts! (default-to false (get active (map-get? trusted-verifiers { verifier: verifier }))) err-unauthorized)
    (let
      (
        (claim (unwrap! (map-get? verifiable-claims { user: user, claim-type: claim-type }) err-not-found))
      )
      (asserts! (not (get revoked claim)) err-claim-revoked)
      (map-set verifiable-claims
        { user: user, claim-type: claim-type }
        (merge claim { verified-by: verifier })
      )
      (ok true)
    )
  )
)

(define-public (grant-access (requester principal) (claim-type (string-ascii 50)) (duration uint) (purpose (string-ascii 200)))
  (let
    (
      (user tx-sender)
      (current-height stacks-block-height)
      (vault (unwrap! (map-get? identity-vaults { user: user }) err-not-found))
    )
    (asserts! (get active vault) err-unauthorized)
    (asserts! (>= (get consent-expiry vault) current-height) err-invalid-consent)
    (map-set access-permissions
      { user: user, requester: requester, claim-type: claim-type }
      {
        granted: true,
        expires-at: (+ current-height duration),
        purpose: purpose
      }
    )
    (ok true)
  )
)

(define-public (revoke-access (requester principal) (claim-type (string-ascii 50)))
  (let
    (
      (user tx-sender)
      (permission (unwrap! (map-get? access-permissions { user: user, requester: requester, claim-type: claim-type }) err-not-found))
    )
    (map-set access-permissions
      { user: user, requester: requester, claim-type: claim-type }
      (merge permission { granted: false })
    )
    (ok true)
  )
)

(define-public (revoke-claim (claim-type (string-ascii 50)))
  (let
    (
      (user tx-sender)
      (claim (unwrap! (map-get? verifiable-claims { user: user, claim-type: claim-type }) err-not-found))
    )
    (map-set verifiable-claims
      { user: user, claim-type: claim-type }
      (merge claim { revoked: true })
    )
    (ok true)
  )
)

(define-public (renew-consent (additional-duration uint))
  (let
    (
      (user tx-sender)
      (vault (unwrap! (map-get? identity-vaults { user: user }) err-not-found))
    )
    (map-set identity-vaults
      { user: user }
      (merge vault { consent-expiry: (+ (get consent-expiry vault) additional-duration) })
    )
    (ok true)
  )
)

(define-public (add-trusted-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set trusted-verifiers
      { verifier: verifier }
      { active: true, added-at: stacks-block-height }
    )
    (ok true)
  )
)

(define-public (remove-trusted-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set trusted-verifiers
      { verifier: verifier }
      { active: false, added-at: stacks-block-height }
    )
    (ok true)
  )
)

(define-read-only (get-identity-vault (user principal))
  (map-get? identity-vaults { user: user })
)

(define-read-only (get-claim (user principal) (claim-type (string-ascii 50)))
  (map-get? verifiable-claims { user: user, claim-type: claim-type })
)

(define-read-only (check-access (user principal) (requester principal) (claim-type (string-ascii 50)))
  (let
    (
      (permission (map-get? access-permissions { user: user, requester: requester, claim-type: claim-type }))
      (current-height stacks-block-height)
    )
    (match permission
      perm (and (get granted perm) (>= (get expires-at perm) current-height))
      false
    )
  )
)

(define-read-only (is-trusted-verifier (verifier principal))
  (default-to false (get active (map-get? trusted-verifiers { verifier: verifier })))
)

(define-read-only (get-contract-stats)
  {
    total-vaults: (var-get total-vaults),
    total-claims: (var-get total-claims),
    contract-owner: contract-owner
  }
)
