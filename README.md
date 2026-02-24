# VintageLock

VintageLock is a Stacks smart contract that issues collectible NFTs for fine wine vintages. Each token permanently locks authenticated provenance metadata on-chain, providing an immutable record of a wine's producer, region, varietal, vintage year, and authentication details. The contract is SIP-009 compliant and includes a built-in marketplace with royalty enforcement.

---

## Features

- **SIP-009 NFT standard** — fully compliant transfer, ownership, and URI interface
- **Immutable provenance metadata** — producer, region, appellation, varietal, vintage year, bottle details, authentication code, and cellar notes are written once at mint and can never be changed
- **Transfer lock** — token owners can lock their NFT to prevent any transfer or burn
- **Built-in marketplace** — owners list tokens for sale in STX; buyers pay in a single transaction
- **Royalty enforcement** — 5% of every marketplace sale is automatically routed to the contract owner
- **Admin pause** — the contract owner can pause all public operations in an emergency
- **Controlled minting** — only the contract owner can mint, ensuring authenticated issuance
- **Vintage year validation** — only years between 1800 and 2026 are accepted

---

## Contract Functions

### Read-Only

#### `get-last-token-id`
Returns the ID of the most recently minted token.

| Parameter | Type | Description |
|-----------|------|-------------|
| — | — | No parameters |

---

#### `get-token-uri`
Returns the off-chain metadata URI for a given token.

| Parameter | Type | Description |
|-----------|------|-------------|
| `token-id` | `uint` | The token ID to query |

---

#### `get-owner`
Returns the current owner principal of a token.

| Parameter | Type | Description |
|-----------|------|-------------|
| `token-id` | `uint` | The token ID to query |

---

#### `get-vintage-metadata`
Returns the full on-chain provenance record for a token, including producer, region, appellation, varietal, vintage year, bottle size, bottle count, authentication code, cellar notes, mint block height, and minting principal.

| Parameter | Type | Description |
|-----------|------|-------------|
| `token-id` | `uint` | The token ID to query |

---

#### `is-transfer-locked`
Returns `true` if the token's transfer lock is enabled.

| Parameter | Type | Description |
|-----------|------|-------------|
| `token-id` | `uint` | The token ID to query |

---

#### `get-listing`
Returns the active marketplace listing for a token, including price and seller, or `none` if not listed.

| Parameter | Type | Description |
|-----------|------|-------------|
| `token-id` | `uint` | The token ID to query |

---

#### `get-contract-owner`
Returns the principal of the contract owner.

---

#### `is-paused`
Returns `true` if the contract is currently paused.

---

### Public

#### `mint`
Mints a new vintage NFT. Restricted to the contract owner. Provenance metadata is written once and is permanently immutable. The token is minted unlocked by default.

| Parameter | Type | Description |
|-----------|------|-------------|
| `recipient` | `principal` | Address that will receive the minted NFT |
| `producer` | `(string-ascii 64)` | Name of the wine producer or estate |
| `region` | `(string-ascii 64)` | Wine-producing region |
| `appellation` | `(string-ascii 64)` | Specific appellation or sub-region |
| `varietal` | `(string-ascii 64)` | Grape varietal or blend name |
| `vintage-year` | `uint` | Harvest year (1800–2026) |
| `bottle-size` | `(string-ascii 32)` | Bottle format (e.g., "750ml", "Magnum") |
| `bottle-count` | `uint` | Number of bottles represented by the token |
| `auth-code` | `(string-ascii 128)` | Authentication or certificate code |
| `cellar-notes` | `(string-ascii 256)` | Optional cellar or tasting notes |
| `metadata-uri` | `(string-ascii 256)` | URI pointing to extended off-chain metadata |

Returns `(ok uint)` with the new token ID on success.

---

#### `transfer`
Transfers a token from sender to recipient. The caller must be the sender. The token must not be transfer-locked. Any active marketplace listing is cancelled automatically.

| Parameter | Type | Description |
|-----------|------|-------------|
| `token-id` | `uint` | The token ID to transfer |
| `sender` | `principal` | Current owner (must equal `tx-sender`) |
| `recipient` | `principal` | Destination address |

---

#### `set-transfer-lock`
Enables or disables the transfer lock on a token. Only the token owner may call this. A locked token cannot be transferred, listed, or burned until unlocked.

| Parameter | Type | Description |
|-----------|------|-------------|
| `token-id` | `uint` | The token ID to lock or unlock |
| `locked` | `bool` | `true` to lock, `false` to unlock |

---

#### `list-for-sale`
Creates a marketplace listing for a token at a specified STX price. The caller must be the token owner, the token must be unlocked, and the price must be greater than zero.

| Parameter | Type | Description |
|-----------|------|-------------|
| `token-id` | `uint` | The token ID to list |
| `price` | `uint` | Sale price in microSTX |

---

#### `cancel-listing`
Removes an active marketplace listing. Only the token owner may cancel a listing.

| Parameter | Type | Description |
|-----------|------|-------------|
| `token-id` | `uint` | The token ID whose listing should be removed |

---

#### `buy`
Purchases a listed token. The buyer sends the full listing price in STX. 5% of the price is paid as a royalty to the contract owner; the remaining 95% is paid to the seller. The listing is removed and the NFT is transferred to the buyer in a single atomic transaction. The buyer cannot be the seller.

| Parameter | Type | Description |
|-----------|------|-------------|
| `token-id` | `uint` | The token ID to purchase |

---

#### `set-paused`
Pauses or unpauses the contract. When paused, `mint`, `transfer`, `list-for-sale`, and `buy` are all blocked. Restricted to the contract owner.

| Parameter | Type | Description |
|-----------|------|-------------|
| `paused` | `bool` | `true` to pause, `false` to unpause |

---

#### `burn`
Permanently destroys a token. The caller must be the token owner and the token must not be transfer-locked. All associated listing and lock map entries are cleaned up.

| Parameter | Type | Description |
|-----------|------|-------------|
| `token-id` | `uint` | The token ID to burn |

---

## Error Codes

| Constant | Code | Meaning |
|----------|------|---------|
| `ERR-NOT-AUTHORIZED` | `u100` | Caller is not permitted to perform this action |
| `ERR-NOT-FOUND` | `u101` | Token or record does not exist |
| `ERR-ALREADY-MINTED` | `u102` | Token has already been minted |
| `ERR-INVALID-VINTAGE-YEAR` | `u103` | Vintage year is outside the allowed range (1800–2026) |
| `ERR-INVALID-PARAMS` | `u104` | One or more required parameters are empty or invalid |
| `ERR-NOT-TOKEN-OWNER` | `u105` | Caller does not own the token |
| `ERR-TOKEN-LOCKED` | `u106` | Token is transfer-locked |
| `ERR-ZERO-PRICE` | `u107` | Listing price must be greater than zero |
| `ERR-INSUFFICIENT-FUNDS` | `u108` | Buyer does not have enough STX |
| `ERR-NOT-FOR-SALE` | `u109` | Token has no active marketplace listing |

---

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2 or later
- [Node.js](https://nodejs.org/) 18 or later (optional, for testing scripts)
- [Stacks CLI](https://github.com/hirosystems/stacks.js) (for mainnet/testnet deployment)

### Setup

1. Clone the repository:

```
git clone https://github.com/your-org/vintagelock.git
cd vintagelock
```

2. Install Clarinet if not already installed:

```
brew install clarinet
```

Or via the Hiro installer:

```
curl -L https://install.clarinet.dev | sh
```

3. Verify installation:

```
clarinet --version
```

4. Check the project:

```
clarinet check
```

This validates all Clarity syntax and contract configuration in `Clarinet.toml`.

---

## Running Tests

```
clarinet test
```

To run a specific test file:

```
clarinet test tests/vintagelock_test.ts
```

---

## Local Development

Start a local Devnet with a sandboxed Stacks node and explorer:

```
clarinet devnet start
```

Open the Clarinet console to interact with the contract directly:

```
clarinet console
```

Example: mint a token in the console:

```clarity
(contract-call? .vintagelock mint
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
  "Chateau Margaux"
  "Bordeaux"
  "Margaux AOC"
  "Cabernet Sauvignon"
  u2015
  "750ml"
  u6
  "CM-2015-AUTH-00421"
  "Stored at 13C, 70% humidity since release."
  "ipfs://bafybeigdyrzt5sfp7udm7hu76uh7y26nf3efuylqabf3oclgtqy55fbzdi"
)
```

---

## Deployment

### Testnet

1. Configure your testnet account in `settings/Testnet.toml` with a funded STX address.

2. Deploy with Clarinet:

```
clarinet deployments apply --testnet
```

3. Confirm the deployment on the [Stacks Testnet Explorer](https://explorer.hiro.so/?chain=testnet).

### Mainnet

1. Ensure your mainnet wallet is funded with sufficient STX for deployment fees.

2. Review and update `settings/Mainnet.toml` with your deployer address.

3. Generate the deployment plan:

```
clarinet deployments generate --mainnet
```

4. Apply the deployment:

```
clarinet deployments apply --mainnet
```

5. Confirm the contract on the [Stacks Mainnet Explorer](https://explorer.hiro.so/).

---

## Royalty Schedule

All marketplace sales processed through `buy` apply an automatic royalty:

| Recipient | Basis Points | Percentage |
|-----------|-------------|------------|
| Contract owner | 500 | 5% |
| Seller | 9500 | 95% |

Royalties are enforced on-chain and cannot be bypassed for any sale routed through the contract marketplace. Peer-to-peer transfers via `transfer` do not carry a royalty.

---

## License

MIT