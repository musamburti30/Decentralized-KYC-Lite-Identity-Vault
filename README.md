# 🔐 Decentralized KYC-Lite Identity Vault

A privacy-preserving smart contract for managing verifiable identity claims with user consent and selective disclosure on the Stacks blockchain.

## ✨ Features

- 🏦 **Identity Vault Creation** - Users create secure vaults with consent expiry
- 📋 **Verifiable Claims** - Store age, certifications, and other identity data
- 🔒 **Selective Disclosure** - Grant/revoke access to specific claims
- ⚡ **Trusted Verifiers** - Authorized entities can verify claims
- 🕐 **Consent Management** - Time-bound consent with renewal options
- 🛡️ **Privacy-First** - Users control who accesses their data

## 🚀 Quick Start

### Deploy Contract
```bash
clarinet deploy
```

### Create Identity Vault
```clarity
(contract-call? .Decentralized-KYC-Lite-Identity-Vault create-identity-vault u1000)
```

### Add Verifiable Claim
```clarity
(contract-call? .Decentralized-KYC-Lite-Identity-Vault add-verifiable-claim "age-verification" "over-18" u500)
```

### Grant Access
```clarity
(contract-call? .Decentralized-KYC-Lite-Identity-Vault grant-access 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 "age-verification" u100 "service-access")
```

## 📖 Contract Functions

### Public Functions

#### `create-identity-vault`
Creates a new identity vault for the caller.
- **Parameters**: `consent-duration` (uint) - blocks until consent expires
- **Returns**: `(response bool uint)`

#### `add-verifiable-claim`
Adds a verifiable claim to user's vault.
- **Parameters**: 
  - `claim-type` (string-ascii 50) - type of claim
  - `claim-data` (string-ascii 500) - claim data
  - `expires-in` (uint) - blocks until expiration
- **Returns**: `(response bool uint)`

#### `verify-claim`
Verifies a claim (trusted verifiers only).
- **Parameters**: 
  - `user` (principal) - claim owner
  - `claim-type` (string-ascii 50) - claim to verify
- **Returns**: `(response bool uint)`

#### `grant-access`
Grants access to a specific claim.
- **Parameters**:
  - `requester` (principal) - who gets access
  - `claim-type` (string-ascii 50) - claim type
  - `duration` (uint) - access duration in blocks
  - `purpose` (string-ascii 200) - access purpose
- **Returns**: `(response bool uint)`

#### `revoke-access`
Revokes access to a claim.
- **Parameters**:
  - `requester` (principal) - who loses access
  - `claim-type` (string-ascii 50) - claim type
- **Returns**: `(response bool uint)`

#### `revoke-claim`
Revokes own claim permanently.
- **Parameters**: `claim-type` (string-ascii 50)
- **Returns**: `(response bool uint)`

#### `renew-consent`
Extends consent duration.
- **Parameters**: `additional-duration` (uint)
- **Returns**: `(response bool uint)`

### Read-Only Functions

#### `get-identity-vault`
Gets vault info for a user.
- **Parameters**: `user` (principal)
- **Returns**: `(optional {created-at: uint, active: bool, consent-expiry: uint})`

#### `get-claim`
Gets claim details.
- **Parameters**: `user` (principal), `claim-type` (string-ascii 50)
- **Returns**: claim data or none

#### `check-access`
Checks if requester has access to claim.
- **Parameters**: `user` (principal), `requester` (principal), `claim-type` (string-ascii 50)
- **Returns**: `bool`

#### `is-trusted-verifier`
Checks if address is trusted verifier.
- **Parameters**: `verifier` (principal)
- **Returns**: `bool`

#### `get-contract-stats`
Returns contract statistics.
- **Returns**: `{total-vaults: uint, total-claims: uint, contract-owner: principal}`

## 🔧 Admin Functions

#### `add-trusted-verifier`
Adds trusted verifier (owner only).
- **Parameters**: `verifier` (principal)

#### `remove-trusted-verifier`
Removes trusted verifier (owner only).
- **Parameters**: `verifier` (principal)

## 🎯 Use Cases

### 🏥 Healthcare
Store medical certifications and allow selective disclosure to healthcare providers.

### 🎓 Education
Verify educational credentials and share with potential employers.

### 💼 Employment
Manage professional certifications and background checks.

### 🏛️ Government Services
Age verification for restricted services without revealing exact age.

## 🛠️ Development

### Testing
```bash
clarinet test
```

### Console
```bash
clarinet console
```

### Check
```bash
clarinet check
```

## 📊 Error Codes

| Code | Description |
|------|-------------|
| `u100` | Owner only action |
| `u101` | Resource not found |
| `u102` | Unauthorized access |
| `u103` | Already exists |
| `u104` | Invalid consent |
| `u105` | Claim revoked |

## 🤝 Contributing

1. Fork the repository
2. Create feature branch
3. Add tests
4. Submit pull request

## 📄 License

MIT License - see LICENSE file for details

## 🌟 Support

If you find this project helpful, please give it a star! ⭐
