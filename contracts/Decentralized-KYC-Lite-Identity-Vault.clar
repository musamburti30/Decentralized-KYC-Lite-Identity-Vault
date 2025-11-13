(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-consent (err u104))
(define-constant err-claim-revoked (err u105))


(define-constant err-insufficient-payment (err u106))
(define-constant err-already-paid (err u107))
(define-constant err-withdrawal-failed (err u108))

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

(define-map claim-pricing
  { user: principal, claim-type: (string-ascii 50) }
  { price-microstx: uint, purchasable: bool }
)

(define-map claim-purchases
  { user: principal, requester: principal, claim-type: (string-ascii 50) }
  { paid-amount: uint, purchased-at: uint }
)

(define-map user-earnings
  { user: principal }
  { total-earned: uint, withdrawn: uint }
)

(define-public (set-claim-price (claim-type (string-ascii 50)) (price-microstx uint) (purchasable bool))
  (let
    (
      (user tx-sender)
      (vault (unwrap! (map-get? identity-vaults { user: user }) err-not-found))
    )
    (asserts! (get active vault) err-unauthorized)
    (map-set claim-pricing
      { user: user, claim-type: claim-type }
      { price-microstx: price-microstx, purchasable: purchasable }
    )
    (ok true)
  )
)

(define-public (purchase-claim-access (claim-owner principal) (claim-type (string-ascii 50)) (access-duration uint) (purpose (string-ascii 200)))
  (let
    (
      (requester tx-sender)
      (current-height stacks-block-height)
      (pricing (unwrap! (map-get? claim-pricing { user: claim-owner, claim-type: claim-type }) err-not-found))
      (claim (unwrap! (map-get? verifiable-claims { user: claim-owner, claim-type: claim-type }) err-not-found))
    )
    (asserts! (get purchasable pricing) err-unauthorized)
    (asserts! (not (get revoked claim)) err-claim-revoked)
    (asserts! (is-none (map-get? claim-purchases { user: claim-owner, requester: requester, claim-type: claim-type })) err-already-paid)
    
    (try! (stx-transfer? (get price-microstx pricing) requester claim-owner))
    
    (map-set claim-purchases
      { user: claim-owner, requester: requester, claim-type: claim-type }
      { paid-amount: (get price-microstx pricing), purchased-at: current-height }
    )
    
    (map-set user-earnings
      { user: claim-owner }
      { 
        total-earned: (+ (default-to u0 (get total-earned (map-get? user-earnings { user: claim-owner }))) (get price-microstx pricing)),
        withdrawn: (default-to u0 (get withdrawn (map-get? user-earnings { user: claim-owner })))
      }
    )
    
    (map-set access-permissions
      { user: claim-owner, requester: requester, claim-type: claim-type }
      {
        granted: true,
        expires-at: (+ current-height access-duration),
        purpose: purpose
      }
    )
    (ok true)
  )
)

(define-read-only (get-claim-price (user principal) (claim-type (string-ascii 50)))
  (map-get? claim-pricing { user: user, claim-type: claim-type })
)

(define-read-only (get-user-earnings (user principal))
  (default-to { total-earned: u0, withdrawn: u0 } (map-get? user-earnings { user: user }))
)

(define-read-only (check-purchase-status (user principal) (requester principal) (claim-type (string-ascii 50)))
  (map-get? claim-purchases { user: user, requester: requester, claim-type: claim-type })
)


(define-map sharing-history
  { user: principal, requester: principal, claim-type: (string-ascii 50), share-id: uint }
  { shared-at: uint, purpose: (string-ascii 200), access-duration: uint, was-purchased: bool }
)

(define-map user-reputation
  { user: principal }
  { total-shares: uint, total-received: uint, reputation-score: uint, last-updated: uint }
)

(define-data-var next-share-id uint u1)

(define-public (record-sharing-event (claim-owner principal) (requester principal) (claim-type (string-ascii 50)) (access-duration uint) (purpose (string-ascii 200)) (was-purchased bool))
  (let
    (
      (current-height stacks-block-height)
      (share-id (var-get next-share-id))
      (owner-rep (default-to { total-shares: u0, total-received: u0, reputation-score: u0, last-updated: u0 } (map-get? user-reputation { user: claim-owner })))
      (requester-rep (default-to { total-shares: u0, total-received: u0, reputation-score: u0, last-updated: u0 } (map-get? user-reputation { user: requester })))
    )
    (map-set sharing-history
      { user: claim-owner, requester: requester, claim-type: claim-type, share-id: share-id }
      { shared-at: current-height, purpose: purpose, access-duration: access-duration, was-purchased: was-purchased }
    )
    (map-set user-reputation
      { user: claim-owner }
      { 
        total-shares: (+ (get total-shares owner-rep) u1),
        total-received: (get total-received owner-rep),
        reputation-score: (+ (get reputation-score owner-rep) u10),
        last-updated: current-height
      }
    )
    (map-set user-reputation
      { user: requester }
      { 
        total-shares: (get total-shares requester-rep),
        total-received: (+ (get total-received requester-rep) u1),
        reputation-score: (+ (get reputation-score requester-rep) u5),
        last-updated: current-height
      }
    )
    (var-set next-share-id (+ share-id u1))
    (ok share-id)
  )
)

(define-read-only (get-sharing-event (claim-owner principal) (requester principal) (claim-type (string-ascii 50)) (share-id uint))
  (map-get? sharing-history { user: claim-owner, requester: requester, claim-type: claim-type, share-id: share-id })
)

(define-read-only (get-user-reputation (user principal))
  (default-to { total-shares: u0, total-received: u0, reputation-score: u0, last-updated: u0 } (map-get? user-reputation { user: user }))
)

(define-read-only (calculate-trust-score (user principal))
  (let
    (
      (reputation (get-user-reputation user))
      (shares (get total-shares reputation))
      (received (get total-received reputation))
      (base-score (get reputation-score reputation))
    )
    (if (> shares u0)
      (+ base-score (* shares u5))
      base-score
    )
  )
)