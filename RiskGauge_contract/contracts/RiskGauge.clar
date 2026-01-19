;; title: RiskGauge
;; version: 1.0.0
;; summary: Oracle-fed protocol for tokenizing financial risk assessment accuracy
;; description: Allows users to derive synthetic risk exposure through tokenized risk assessments

;; traits
;;

;; token definitions
;; Risk Assessment Token (RAT) - represents tokenized risk assessment accuracy
(define-fungible-token risk-assessment-token)

;; Synthetic Risk Token (SRT) - represents derived synthetic risk exposure
(define-fungible-token synthetic-risk-token)

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-NOT-ORACLE (err u101))
(define-constant ERR-INVALID-RISK-SCORE (err u102))
(define-constant ERR-ASSESSMENT-NOT-FOUND (err u103))
(define-constant ERR-INSUFFICIENT-BALANCE (err u104))
(define-constant ERR-INVALID-AMOUNT (err u105))
(define-constant ERR-ASSESSMENT-EXPIRED (err u106))
(define-constant ERR-ALREADY-ORACLE (err u107))
(define-constant ERR-ORACLE-NOT-FOUND (err u108))
(define-constant ERR-POSITION-NOT-FOUND (err u109))
(define-constant ERR-INVALID-COLLATERAL (err u110))

;; Risk score bounds (0-1000, representing 0.0% to 100.0%)
(define-constant MIN-RISK-SCORE u0)
(define-constant MAX-RISK-SCORE u1000)

;; Assessment validity period (in blocks, ~7 days at 10 min/block)
(define-constant ASSESSMENT-VALIDITY-BLOCKS u1008)

;; Collateral ratio (150% = 1500 basis points)
(define-constant COLLATERAL-RATIO u1500)
(define-constant BASIS-POINTS u1000)

;; data vars
(define-data-var next-assessment-id uint u1)
(define-data-var next-position-id uint u1)
(define-data-var total-assessments uint u0)
(define-data-var protocol-fee-rate uint u25) ;; 2.5% fee (25 basis points)
(define-data-var protocol-treasury principal CONTRACT-OWNER)

;; data maps

;; Authorized oracles that can submit risk assessments
(define-map authorized-oracles principal bool)

;; Oracle performance tracking
(define-map oracle-stats principal {
    total-assessments: uint,
    accuracy-score: uint,  ;; Running accuracy score (0-1000)
    last-assessment-block: uint
})

;; Risk assessments submitted by oracles
(define-map risk-assessments uint {
    oracle: principal,
    asset-id: (string-ascii 32),
    risk-score: uint,
    confidence: uint,      ;; Confidence level (0-1000)
    created-at: uint,
    expires-at: uint,
    verified: bool
})

;; Asset risk history (latest assessment per asset)
(define-map asset-risk-data (string-ascii 32) {
    latest-assessment-id: uint,
    risk-score: uint,
    last-updated: uint
})

;; User synthetic risk positions
(define-map synthetic-positions uint {
    owner: principal,
    asset-id: (string-ascii 32),
    position-type: (string-ascii 8), ;; "LONG" or "SHORT"
    collateral: uint,
    synthetic-amount: uint,
    entry-risk-score: uint,
    created-at: uint,
    is-active: bool
})

;; User position index
(define-map user-positions principal (list 50 uint))

;; public functions

;; Oracle Management

;; Add a new authorized oracle (only contract owner)
(define-public (add-oracle (oracle principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
        (asserts! (not (default-to false (map-get? authorized-oracles oracle))) ERR-ALREADY-ORACLE)
        (map-set authorized-oracles oracle true)
        (map-set oracle-stats oracle {
            total-assessments: u0,
            accuracy-score: u500, ;; Start with neutral accuracy
            last-assessment-block: u0
        })
        (ok true)
    )
)

;; Remove an authorized oracle (only contract owner)
(define-public (remove-oracle (oracle principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
        (asserts! (default-to false (map-get? authorized-oracles oracle)) ERR-ORACLE-NOT-FOUND)
        (map-delete authorized-oracles oracle)
        (ok true)
    )
)

;; Risk Assessment Functions

;; Submit a new risk assessment (oracle only)
(define-public (submit-risk-assessment
    (asset-id (string-ascii 32))
    (risk-score uint)
    (confidence uint))
    (let (
        (assessment-id (var-get next-assessment-id))
        (current-block stacks-block-height)
        (expires-at (+ current-block ASSESSMENT-VALIDITY-BLOCKS))
    )
        ;; Validate oracle authorization
        (asserts! (default-to false (map-get? authorized-oracles tx-sender)) ERR-NOT-ORACLE)
        ;; Validate risk score bounds
        (asserts! (and (>= risk-score MIN-RISK-SCORE) (<= risk-score MAX-RISK-SCORE)) ERR-INVALID-RISK-SCORE)
        ;; Validate confidence bounds
        (asserts! (<= confidence MAX-RISK-SCORE) ERR-INVALID-RISK-SCORE)

        ;; Store the assessment
        (map-set risk-assessments assessment-id {
            oracle: tx-sender,
            asset-id: asset-id,
            risk-score: risk-score,
            confidence: confidence,
            created-at: current-block,
            expires-at: expires-at,
            verified: false
        })

        ;; Update asset risk data
        (map-set asset-risk-data asset-id {
            latest-assessment-id: assessment-id,
            risk-score: risk-score,
            last-updated: current-block
        })

        ;; Update oracle stats
        (match (map-get? oracle-stats tx-sender)
            stats (map-set oracle-stats tx-sender {
                total-assessments: (+ (get total-assessments stats) u1),
                accuracy-score: (get accuracy-score stats),
                last-assessment-block: current-block
            })
            false
        )

        ;; Mint RAT tokens to oracle based on confidence
        (try! (ft-mint? risk-assessment-token confidence tx-sender))

        ;; Update counters
        (var-set next-assessment-id (+ assessment-id u1))
        (var-set total-assessments (+ (var-get total-assessments) u1))

        (ok assessment-id)
    )
)

;; Verify an assessment and update oracle accuracy (owner only)
(define-public (verify-assessment (assessment-id uint) (actual-outcome uint))
    (let (
        (assessment (unwrap! (map-get? risk-assessments assessment-id) ERR-ASSESSMENT-NOT-FOUND))
        (oracle (get oracle assessment))
        (predicted-score (get risk-score assessment))
        (accuracy-delta (calculate-accuracy-delta predicted-score actual-outcome))
    )
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
        (asserts! (<= actual-outcome MAX-RISK-SCORE) ERR-INVALID-RISK-SCORE)

        ;; Update assessment as verified
        (map-set risk-assessments assessment-id (merge assessment { verified: true }))

        ;; Update oracle accuracy score
        (match (map-get? oracle-stats oracle)
            stats (map-set oracle-stats oracle (merge stats {
                accuracy-score: (calculate-new-accuracy (get accuracy-score stats) accuracy-delta)
            }))
            false
        )

        (ok true)
    )
)

;; Synthetic Risk Position Functions

;; Open a synthetic risk position
(define-public (open-synthetic-position
    (asset-id (string-ascii 32))
    (position-type (string-ascii 8))
    (collateral-amount uint))
    (let (
        (position-id (var-get next-position-id))
        (asset-data (unwrap! (map-get? asset-risk-data asset-id) ERR-ASSESSMENT-NOT-FOUND))
        (assessment (unwrap! (map-get? risk-assessments (get latest-assessment-id asset-data)) ERR-ASSESSMENT-NOT-FOUND))
        (current-block stacks-block-height)
        (synthetic-amount (calculate-synthetic-amount collateral-amount))
    )
        ;; Validate assessment is not expired
        (asserts! (< current-block (get expires-at assessment)) ERR-ASSESSMENT-EXPIRED)
        ;; Validate position type
        (asserts! (or (is-eq position-type "LONG") (is-eq position-type "SHORT")) ERR-INVALID-AMOUNT)
        ;; Validate collateral
        (asserts! (> collateral-amount u0) ERR-INVALID-COLLATERAL)

        ;; Burn RAT tokens as collateral
        (try! (ft-burn? risk-assessment-token collateral-amount tx-sender))

        ;; Store position
        (map-set synthetic-positions position-id {
            owner: tx-sender,
            asset-id: asset-id,
            position-type: position-type,
            collateral: collateral-amount,
            synthetic-amount: synthetic-amount,
            entry-risk-score: (get risk-score asset-data),
            created-at: current-block,
            is-active: true
        })

        ;; Mint synthetic risk tokens
        (try! (ft-mint? synthetic-risk-token synthetic-amount tx-sender))

        ;; Update user positions index
        (match (map-get? user-positions tx-sender)
            positions (map-set user-positions tx-sender (unwrap! (as-max-len? (append positions position-id) u50) ERR-INVALID-AMOUNT))
            (map-set user-positions tx-sender (list position-id))
        )

        ;; Increment position counter
        (var-set next-position-id (+ position-id u1))

        (ok position-id)
    )
)

;; Close a synthetic risk position
(define-public (close-synthetic-position (position-id uint))
    (let (
        (position (unwrap! (map-get? synthetic-positions position-id) ERR-POSITION-NOT-FOUND))
        (asset-data (unwrap! (map-get? asset-risk-data (get asset-id position)) ERR-ASSESSMENT-NOT-FOUND))
        (current-risk-score (get risk-score asset-data))
        (entry-risk-score (get entry-risk-score position))
        (pnl-result (calculate-pnl
            (get position-type position)
            entry-risk-score
            current-risk-score
            (get collateral position)))
    )
        ;; Validate ownership
        (asserts! (is-eq tx-sender (get owner position)) ERR-UNAUTHORIZED)
        ;; Validate position is active
        (asserts! (get is-active position) ERR-POSITION-NOT-FOUND)

        ;; Burn synthetic tokens
        (try! (ft-burn? synthetic-risk-token (get synthetic-amount position) tx-sender))

        ;; Return collateral +/- PnL (mint RAT tokens)
        (try! (ft-mint? risk-assessment-token pnl-result tx-sender))

        ;; Mark position as closed
        (map-set synthetic-positions position-id (merge position { is-active: false }))

        (ok pnl-result)
    )
)

;; Transfer RAT tokens
(define-public (transfer-rat (amount uint) (sender principal) (recipient principal) (memo (optional (buff 34))))
    (begin
        (asserts! (is-eq tx-sender sender) ERR-UNAUTHORIZED)
        (try! (ft-transfer? risk-assessment-token amount sender recipient))
        (match memo to-print (print to-print) 0x)
        (ok true)
    )
)

;; Transfer SRT tokens
(define-public (transfer-srt (amount uint) (sender principal) (recipient principal) (memo (optional (buff 34))))
    (begin
        (asserts! (is-eq tx-sender sender) ERR-UNAUTHORIZED)
        (try! (ft-transfer? synthetic-risk-token amount sender recipient))
        (match memo to-print (print to-print) 0x)
        (ok true)
    )
)

;; read only functions

;; Get risk assessment by ID
(define-read-only (get-risk-assessment (assessment-id uint))
    (map-get? risk-assessments assessment-id)
)

;; Get latest risk data for an asset
(define-read-only (get-asset-risk-data (asset-id (string-ascii 32)))
    (map-get? asset-risk-data asset-id)
)

;; Get oracle stats
(define-read-only (get-oracle-stats (oracle principal))
    (map-get? oracle-stats oracle)
)

;; Check if address is an authorized oracle
(define-read-only (is-authorized-oracle (oracle principal))
    (default-to false (map-get? authorized-oracles oracle))
)

;; Get synthetic position by ID
(define-read-only (get-synthetic-position (position-id uint))
    (map-get? synthetic-positions position-id)
)

;; Get user's position IDs
(define-read-only (get-user-positions (user principal))
    (default-to (list) (map-get? user-positions user))
)

;; Get total assessments count
(define-read-only (get-total-assessments)
    (var-get total-assessments)
)

;; Get RAT token balance
(define-read-only (get-rat-balance (account principal))
    (ft-get-balance risk-assessment-token account)
)

;; Get SRT token balance
(define-read-only (get-srt-balance (account principal))
    (ft-get-balance synthetic-risk-token account)
)

;; Check if assessment is still valid
(define-read-only (is-assessment-valid (assessment-id uint))
    (match (map-get? risk-assessments assessment-id)
        assessment (< stacks-block-height (get expires-at assessment))
        false
    )
)

;; Get protocol configuration
(define-read-only (get-protocol-config)
    {
        fee-rate: (var-get protocol-fee-rate),
        treasury: (var-get protocol-treasury),
        collateral-ratio: COLLATERAL-RATIO,
        assessment-validity-blocks: ASSESSMENT-VALIDITY-BLOCKS
    }
)

;; private functions

;; Calculate accuracy delta between predicted and actual risk scores
(define-private (calculate-accuracy-delta (predicted uint) (actual uint))
    (let (
        (diff (if (> predicted actual)
                  (- predicted actual)
                  (- actual predicted)))
    )
        ;; Return inverse of difference (higher accuracy = smaller diff)
        (- MAX-RISK-SCORE diff)
    )
)

;; Calculate new weighted accuracy score
(define-private (calculate-new-accuracy (current-accuracy uint) (new-delta uint))
    (/ (+ (* current-accuracy u9) new-delta) u10)
)

;; Calculate synthetic token amount from collateral
(define-private (calculate-synthetic-amount (collateral uint))
    (/ (* collateral BASIS-POINTS) COLLATERAL-RATIO)
)

;; Calculate profit/loss for closing a position
(define-private (calculate-pnl
    (position-type (string-ascii 8))
    (entry-score uint)
    (current-score uint)
    (collateral uint))
    (let (
        (score-diff (if (> current-score entry-score)
                        (- current-score entry-score)
                        (- entry-score current-score)))
        (is-gain (if (is-eq position-type "LONG")
                     (> current-score entry-score)
                     (< current-score entry-score)))
        (pnl-amount (/ (* collateral score-diff) MAX-RISK-SCORE))
    )
        (if is-gain
            (+ collateral pnl-amount)
            (if (> collateral pnl-amount)
                (- collateral pnl-amount)
                u0))
    )
)
