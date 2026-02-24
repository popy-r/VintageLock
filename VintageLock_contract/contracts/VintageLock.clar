;; VintageLock - Collectible NFTs for fine wine vintages
;; Issues NFTs with immutable provenance metadata locked on-chain.
;; Each token represents a unique authenticated wine vintage.

;; -------------------------------------------------------
;; SIP-009 NFT Trait
;; -------------------------------------------------------
(define-trait nft-trait
  (
    (get-last-token-id () (response uint uint))
    (get-token-uri (uint) (response (optional (string-ascii 256)) uint))
    (get-owner (uint) (response (optional principal) uint))
    (transfer (uint principal principal) (response bool uint))
  )
)

;; -------------------------------------------------------
;; Constants
;; -------------------------------------------------------
(define-constant CONTRACT-OWNER tx-sender)

;; Error codes
(define-constant ERR-NOT-AUTHORIZED       (err u100))
(define-constant ERR-NOT-FOUND            (err u101))
(define-constant ERR-ALREADY-MINTED       (err u102))
(define-constant ERR-INVALID-VINTAGE-YEAR (err u103))
(define-constant ERR-INVALID-PARAMS       (err u104))
(define-constant ERR-NOT-TOKEN-OWNER      (err u105))
(define-constant ERR-TOKEN-LOCKED         (err u106))
(define-constant ERR-ZERO-PRICE           (err u107))
(define-constant ERR-INSUFFICIENT-FUNDS   (err u108))
(define-constant ERR-NOT-FOR-SALE         (err u109))

;; Minimum valid vintage year (oldest plausible fine wine year on-chain)
(define-constant MIN-VINTAGE-YEAR u1800)
;; Maximum vintage year - no future vintages allowed
(define-constant MAX-VINTAGE-YEAR u2026)

;; Royalty basis points (5% = 500 bps) paid to contract owner on marketplace sales
(define-constant ROYALTY-BPS u500)
(define-constant BPS-DENOMINATOR u10000)

;; -------------------------------------------------------
;; NFT Definition
;; -------------------------------------------------------
(define-non-fungible-token vintage-lock uint)

;; -------------------------------------------------------
;; Data Variables
;; -------------------------------------------------------
(define-data-var last-token-id uint u0)
(define-data-var contract-paused bool false)

;; -------------------------------------------------------
;; Provenance Metadata (immutable once set)
;; -------------------------------------------------------
;; Core wine metadata stored permanently per token
(define-map vintage-metadata
  { token-id: uint }
  {
    ;; Wine identification
    producer:      (string-ascii 64),
    region:        (string-ascii 64),
    appellation:   (string-ascii 64),
    varietal:      (string-ascii 64),
    vintage-year:  uint,
    ;; Bottle details
    bottle-size:   (string-ascii 32),
    bottle-count:  uint,
    ;; Authentication
    auth-code:     (string-ascii 128),
    cellar-notes:  (string-ascii 256),
    ;; Provenance timestamps
    minted-at:     uint,
    minted-by:     principal
  }
)

;; Off-chain metadata URI (immutable after mint)
(define-map token-uri
  { token-id: uint }
  { uri: (string-ascii 256) }
)

;; -------------------------------------------------------
;; Transfer Lock
;; Owners may lock their token to prevent any transfer
;; -------------------------------------------------------
(define-map transfer-lock
  { token-id: uint }
  { locked: bool }
)

;; -------------------------------------------------------
;; Marketplace Listings
;; -------------------------------------------------------
(define-map listings
  { token-id: uint }
  {
    price:  uint,
    seller: principal
  }
)

;; -------------------------------------------------------
;; Read-only: SIP-009 interface
;; -------------------------------------------------------
(define-read-only (get-last-token-id)
  (ok (var-get last-token-id))
)

(define-read-only (get-token-uri (token-id uint))
  (match (map-get? token-uri { token-id: token-id })
    entry (ok (some (get uri entry)))
    (ok none)
  )
)

(define-read-only (get-owner (token-id uint))
  (ok (nft-get-owner? vintage-lock token-id))
)

;; -------------------------------------------------------
;; Read-only: Provenance and metadata
;; -------------------------------------------------------
(define-read-only (get-vintage-metadata (token-id uint))
  (map-get? vintage-metadata { token-id: token-id })
)

(define-read-only (is-transfer-locked (token-id uint))
  (default-to false
    (get locked (map-get? transfer-lock { token-id: token-id }))
  )
)

(define-read-only (get-listing (token-id uint))
  (map-get? listings { token-id: token-id })
)

(define-read-only (get-contract-owner)
  CONTRACT-OWNER
)

(define-read-only (is-paused)
  (var-get contract-paused)
)

;; -------------------------------------------------------
;; Private helpers
;; -------------------------------------------------------
(define-private (is-owner (token-id uint) (caller principal))
  (match (nft-get-owner? vintage-lock token-id)
    owner (is-eq owner caller)
    false
  )
)

(define-private (assert-not-paused)
  (if (var-get contract-paused)
    ERR-NOT-AUTHORIZED
    (ok true)
  )
)

;; -------------------------------------------------------
;; Mint
;; Only the contract owner may mint new vintage NFTs.
;; Metadata is written once and never updated.
;; -------------------------------------------------------
(define-public (mint
    (recipient       principal)
    (producer        (string-ascii 64))
    (region          (string-ascii 64))
    (appellation     (string-ascii 64))
    (varietal        (string-ascii 64))
    (vintage-year    uint)
    (bottle-size     (string-ascii 32))
    (bottle-count    uint)
    (auth-code       (string-ascii 128))
    (cellar-notes    (string-ascii 256))
    (metadata-uri    (string-ascii 256))
  )
  (begin
    (try! (assert-not-paused))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (>= vintage-year MIN-VINTAGE-YEAR) ERR-INVALID-VINTAGE-YEAR)
    (asserts! (<= vintage-year MAX-VINTAGE-YEAR) ERR-INVALID-VINTAGE-YEAR)
    (asserts! (> bottle-count u0) ERR-INVALID-PARAMS)
    (asserts! (> (len producer) u0) ERR-INVALID-PARAMS)
    (asserts! (> (len auth-code) u0) ERR-INVALID-PARAMS)

    (let
      (
        (new-id (+ (var-get last-token-id) u1))
      )
      ;; Mint the NFT to recipient
      (try! (nft-mint? vintage-lock new-id recipient))

      ;; Store immutable provenance metadata
      (map-set vintage-metadata
        { token-id: new-id }
        {
          producer:     producer,
          region:       region,
          appellation:  appellation,
          varietal:     varietal,
          vintage-year: vintage-year,
          bottle-size:  bottle-size,
          bottle-count: bottle-count,
          auth-code:    auth-code,
          cellar-notes: cellar-notes,
          minted-at:    stacks-block-height,
          minted-by:    tx-sender
        }
      )

      ;; Store off-chain URI
      (map-set token-uri
        { token-id: new-id }
        { uri: metadata-uri }
      )

      ;; Default: transfer unlocked
      (map-set transfer-lock { token-id: new-id } { locked: false })

      ;; Advance token counter
      (var-set last-token-id new-id)

      (ok new-id)
    )
  )
)

;; -------------------------------------------------------
;; Transfer (SIP-009)
;; Caller must be the current owner.
;; Token must not be transfer-locked.
;; Any active listing is cancelled on transfer.
;; -------------------------------------------------------
(define-public (transfer (token-id uint) (sender principal) (recipient principal))
  (begin
    (try! (assert-not-paused))
    (asserts! (is-eq tx-sender sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-owner token-id sender) ERR-NOT-TOKEN-OWNER)
    (asserts! (not (is-transfer-locked token-id)) ERR-TOKEN-LOCKED)

    ;; Cancel any active listing on transfer
    (map-delete listings { token-id: token-id })

    (nft-transfer? vintage-lock token-id sender recipient)
  )
)

;; -------------------------------------------------------
;; Lock / Unlock transfer
;; Only the token owner may lock or unlock their token.
;; -------------------------------------------------------
(define-public (set-transfer-lock (token-id uint) (locked bool))
  (begin
    (asserts! (is-owner token-id tx-sender) ERR-NOT-TOKEN-OWNER)
    (map-set transfer-lock { token-id: token-id } { locked: locked })
    (ok locked)
  )
)

;; -------------------------------------------------------
;; Marketplace: List for sale
;; -------------------------------------------------------
(define-public (list-for-sale (token-id uint) (price uint))
  (begin
    (try! (assert-not-paused))
    (asserts! (is-owner token-id tx-sender) ERR-NOT-TOKEN-OWNER)
    (asserts! (not (is-transfer-locked token-id)) ERR-TOKEN-LOCKED)
    (asserts! (> price u0) ERR-ZERO-PRICE)

    (map-set listings
      { token-id: token-id }
      { price: price, seller: tx-sender }
    )
    (ok true)
  )
)

;; -------------------------------------------------------
;; Marketplace: Cancel listing
;; -------------------------------------------------------
(define-public (cancel-listing (token-id uint))
  (begin
    (asserts! (is-owner token-id tx-sender) ERR-NOT-TOKEN-OWNER)
    (map-delete listings { token-id: token-id })
    (ok true)
  )
)

;; -------------------------------------------------------
;; Marketplace: Buy
;; Buyer sends STX; royalty goes to contract owner,
;; remainder goes to seller.
;; -------------------------------------------------------
(define-public (buy (token-id uint))
  (let
    (
      (listing  (unwrap! (map-get? listings { token-id: token-id }) ERR-NOT-FOR-SALE))
      (price    (get price  listing))
      (seller   (get seller listing))
      (royalty  (/ (* price ROYALTY-BPS) BPS-DENOMINATOR))
      (proceeds (- price royalty))
    )
    (try! (assert-not-paused))
    (asserts! (not (is-eq tx-sender seller)) ERR-NOT-AUTHORIZED)

    ;; Royalty to contract owner
    (try! (stx-transfer? royalty tx-sender CONTRACT-OWNER))
    ;; Sale proceeds to seller
    (try! (stx-transfer? proceeds tx-sender seller))

    ;; Remove listing
    (map-delete listings { token-id: token-id })

    ;; Transfer NFT to buyer
    (nft-transfer? vintage-lock token-id seller tx-sender)
  )
)

;; -------------------------------------------------------
;; Admin: Pause / Unpause
;; -------------------------------------------------------
(define-public (set-paused (paused bool))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set contract-paused paused)
    (ok paused)
  )
)

;; -------------------------------------------------------
;; Burn
;; Only the token owner may burn their own token.
;; Burning a locked token is prevented.
;; -------------------------------------------------------
(define-public (burn (token-id uint))
  (begin
    (asserts! (is-owner token-id tx-sender) ERR-NOT-TOKEN-OWNER)
    (asserts! (not (is-transfer-locked token-id)) ERR-TOKEN-LOCKED)

    ;; Clean up ancillary maps
    (map-delete listings      { token-id: token-id })
    (map-delete transfer-lock { token-id: token-id })

    (nft-burn? vintage-lock token-id tx-sender)
  )
)
