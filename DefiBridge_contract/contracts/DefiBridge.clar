;; title: DefiBridge
;; version: 1.0.0
;; summary: Core AMM pool for Bitcoin DeFi on Stacks
;; description: A generalized AMM providing deep liquidity for Bitcoin DeFi primitives

;; traits
;;

;; token definitions
;; LP token representing liquidity provider shares
(define-fungible-token lp-token)

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-POOL-NOT-INITIALIZED (err u101))
(define-constant ERR-POOL-ALREADY-INITIALIZED (err u102))
(define-constant ERR-INSUFFICIENT-LIQUIDITY (err u103))
(define-constant ERR-INSUFFICIENT-BALANCE (err u104))
(define-constant ERR-INVALID-AMOUNT (err u105))
(define-constant ERR-SLIPPAGE-TOO-HIGH (err u106))
(define-constant ERR-ZERO-AMOUNT (err u107))
(define-constant ERR-SAME-TOKEN (err u108))
(define-constant ERR-DEADLINE-PASSED (err u109))
(define-constant ERR-MIN-LIQUIDITY (err u110))

;; Protocol fee: 0.3% (30 basis points)
(define-constant PROTOCOL-FEE u30)
(define-constant FEE-DENOMINATOR u10000)
;; Minimum liquidity locked forever to prevent manipulation
(define-constant MINIMUM-LIQUIDITY u1000)

;; data vars
(define-data-var pool-initialized bool false)
(define-data-var reserve-stx uint u0)
(define-data-var reserve-token uint u0)
(define-data-var total-lp-supply uint u0)
(define-data-var pool-paused bool false)
(define-data-var cumulative-fees uint u0)

;; data maps
;; Track LP token balances for providers
(define-map lp-balances principal uint)
;; Track user's provided liquidity history
(define-map user-liquidity-history
    principal
    {
        total-stx-provided: uint,
        total-token-provided: uint,
        last-action-block: uint
    }
)

;; private functions (defined before public functions that use them)

;; Integer square root iteration helper for fold
(define-private (sqrt-step (ignored uint) (state {n: uint, x: uint}))
    (let
        (
            (n (get n state))
            (x (get x state))
            (x1 (/ (+ x (/ n x)) u2))
        )
        (if (>= x1 x)
            state
            {n: n, x: x1}
        )
    )
)

;; Integer square root using Newton's method with fold
(define-private (sqrt-int (n uint))
    (if (<= n u1)
        n
        (let
            (
                (x0 (/ n u2))
                (iterations (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20))
                (result (fold sqrt-step iterations {n: n, x: x0}))
            )
            (get x result)
        )
    )
)

;; public functions

;; Initialize the pool with initial liquidity
(define-public (initialize-pool (stx-amount uint) (token-amount uint))
    (let
        (
            (initial-lp-tokens (sqrt-int (* stx-amount token-amount)))
        )
        ;; Validations
        (asserts! (not (var-get pool-initialized)) ERR-POOL-ALREADY-INITIALIZED)
        (asserts! (> stx-amount u0) ERR-ZERO-AMOUNT)
        (asserts! (> token-amount u0) ERR-ZERO-AMOUNT)
        (asserts! (> initial-lp-tokens MINIMUM-LIQUIDITY) ERR-MIN-LIQUIDITY)

        ;; Transfer STX to contract
        (try! (stx-transfer? stx-amount tx-sender (as-contract tx-sender)))

        ;; Update reserves
        (var-set reserve-stx stx-amount)
        (var-set reserve-token token-amount)

        ;; Mint LP tokens (minus minimum liquidity locked)
        (let
            (
                (lp-to-mint (- initial-lp-tokens MINIMUM-LIQUIDITY))
            )
            (try! (ft-mint? lp-token lp-to-mint tx-sender))
            (var-set total-lp-supply initial-lp-tokens)
            (map-set lp-balances tx-sender lp-to-mint)
        )

        ;; Update user history
        (map-set user-liquidity-history tx-sender {
            total-stx-provided: stx-amount,
            total-token-provided: token-amount,
            last-action-block: stacks-block-height
        })

        ;; Mark pool as initialized
        (var-set pool-initialized true)
        (ok initial-lp-tokens)
    )
)

;; Add liquidity to the pool
(define-public (add-liquidity (stx-amount uint) (min-lp-tokens uint) (deadline uint))
    (let
        (
            (current-stx-reserve (var-get reserve-stx))
            (current-token-reserve (var-get reserve-token))
            (current-lp-supply (var-get total-lp-supply))
            (token-amount (/ (* stx-amount current-token-reserve) current-stx-reserve))
            (lp-tokens-to-mint (/ (* stx-amount current-lp-supply) current-stx-reserve))
        )
        ;; Validations
        (asserts! (var-get pool-initialized) ERR-POOL-NOT-INITIALIZED)
        (asserts! (not (var-get pool-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (> stx-amount u0) ERR-ZERO-AMOUNT)
        (asserts! (<= stacks-block-height deadline) ERR-DEADLINE-PASSED)
        (asserts! (>= lp-tokens-to-mint min-lp-tokens) ERR-SLIPPAGE-TOO-HIGH)

        ;; Transfer STX to contract
        (try! (stx-transfer? stx-amount tx-sender (as-contract tx-sender)))

        ;; Update reserves
        (var-set reserve-stx (+ current-stx-reserve stx-amount))
        (var-set reserve-token (+ current-token-reserve token-amount))

        ;; Mint LP tokens
        (try! (ft-mint? lp-token lp-tokens-to-mint tx-sender))
        (var-set total-lp-supply (+ current-lp-supply lp-tokens-to-mint))

        ;; Update LP balance
        (map-set lp-balances tx-sender
            (+ (default-to u0 (map-get? lp-balances tx-sender)) lp-tokens-to-mint))

        ;; Update user history
        (let
            (
                (prev-history (default-to
                    { total-stx-provided: u0, total-token-provided: u0, last-action-block: u0 }
                    (map-get? user-liquidity-history tx-sender)))
            )
            (map-set user-liquidity-history tx-sender {
                total-stx-provided: (+ (get total-stx-provided prev-history) stx-amount),
                total-token-provided: (+ (get total-token-provided prev-history) token-amount),
                last-action-block: stacks-block-height
            })
        )

        (ok { lp-tokens: lp-tokens-to-mint, token-amount: token-amount })
    )
)

;; Remove liquidity from the pool
(define-public (remove-liquidity (lp-amount uint) (min-stx uint) (min-token uint) (deadline uint))
    (let
        (
            (current-stx-reserve (var-get reserve-stx))
            (current-token-reserve (var-get reserve-token))
            (current-lp-supply (var-get total-lp-supply))
            (user-lp-balance (default-to u0 (map-get? lp-balances tx-sender)))
            (stx-to-return (/ (* lp-amount current-stx-reserve) current-lp-supply))
            (token-to-return (/ (* lp-amount current-token-reserve) current-lp-supply))
        )
        ;; Validations
        (asserts! (var-get pool-initialized) ERR-POOL-NOT-INITIALIZED)
        (asserts! (> lp-amount u0) ERR-ZERO-AMOUNT)
        (asserts! (<= lp-amount user-lp-balance) ERR-INSUFFICIENT-BALANCE)
        (asserts! (<= stacks-block-height deadline) ERR-DEADLINE-PASSED)
        (asserts! (>= stx-to-return min-stx) ERR-SLIPPAGE-TOO-HIGH)
        (asserts! (>= token-to-return min-token) ERR-SLIPPAGE-TOO-HIGH)

        ;; Burn LP tokens
        (try! (ft-burn? lp-token lp-amount tx-sender))
        (var-set total-lp-supply (- current-lp-supply lp-amount))

        ;; Update LP balance
        (map-set lp-balances tx-sender (- user-lp-balance lp-amount))

        ;; Update reserves
        (var-set reserve-stx (- current-stx-reserve stx-to-return))
        (var-set reserve-token (- current-token-reserve token-to-return))

        ;; Transfer STX back to user
        (try! (as-contract (stx-transfer? stx-to-return tx-sender contract-caller)))

        (ok { stx-amount: stx-to-return, token-amount: token-to-return })
    )
)

;; Swap STX for tokens
(define-public (swap-stx-for-token (stx-amount uint) (min-token-out uint) (deadline uint))
    (let
        (
            (current-stx-reserve (var-get reserve-stx))
            (current-token-reserve (var-get reserve-token))
            (stx-with-fee (- stx-amount (/ (* stx-amount PROTOCOL-FEE) FEE-DENOMINATOR)))
            (token-out (get-amount-out stx-with-fee current-stx-reserve current-token-reserve))
        )
        ;; Validations
        (asserts! (var-get pool-initialized) ERR-POOL-NOT-INITIALIZED)
        (asserts! (not (var-get pool-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (> stx-amount u0) ERR-ZERO-AMOUNT)
        (asserts! (<= stacks-block-height deadline) ERR-DEADLINE-PASSED)
        (asserts! (>= token-out min-token-out) ERR-SLIPPAGE-TOO-HIGH)
        (asserts! (< token-out current-token-reserve) ERR-INSUFFICIENT-LIQUIDITY)

        ;; Transfer STX to contract
        (try! (stx-transfer? stx-amount tx-sender (as-contract tx-sender)))

        ;; Update reserves
        (var-set reserve-stx (+ current-stx-reserve stx-amount))
        (var-set reserve-token (- current-token-reserve token-out))

        ;; Track fees
        (var-set cumulative-fees (+ (var-get cumulative-fees) (/ (* stx-amount PROTOCOL-FEE) FEE-DENOMINATOR)))

        (ok { token-out: token-out, effective-price: (/ (* stx-amount u1000000) token-out) })
    )
)

;; Swap tokens for STX
(define-public (swap-token-for-stx (token-amount uint) (min-stx-out uint) (deadline uint))
    (let
        (
            (current-stx-reserve (var-get reserve-stx))
            (current-token-reserve (var-get reserve-token))
            (token-with-fee (- token-amount (/ (* token-amount PROTOCOL-FEE) FEE-DENOMINATOR)))
            (stx-out (get-amount-out token-with-fee current-token-reserve current-stx-reserve))
        )
        ;; Validations
        (asserts! (var-get pool-initialized) ERR-POOL-NOT-INITIALIZED)
        (asserts! (not (var-get pool-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (> token-amount u0) ERR-ZERO-AMOUNT)
        (asserts! (<= stacks-block-height deadline) ERR-DEADLINE-PASSED)
        (asserts! (>= stx-out min-stx-out) ERR-SLIPPAGE-TOO-HIGH)
        (asserts! (< stx-out current-stx-reserve) ERR-INSUFFICIENT-LIQUIDITY)

        ;; Update reserves
        (var-set reserve-stx (- current-stx-reserve stx-out))
        (var-set reserve-token (+ current-token-reserve token-amount))

        ;; Track fees
        (var-set cumulative-fees (+ (var-get cumulative-fees) (/ (* token-amount PROTOCOL-FEE) FEE-DENOMINATOR)))

        ;; Transfer STX to user
        (try! (as-contract (stx-transfer? stx-out tx-sender contract-caller)))

        (ok { stx-out: stx-out, effective-price: (/ (* token-amount u1000000) stx-out) })
    )
)

;; Admin function to pause/unpause the pool
(define-public (set-pool-paused (paused bool))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (var-set pool-paused paused)
        (ok paused)
    )
)

;; read only functions

;; Get current pool reserves
(define-read-only (get-pool-info)
    {
        stx-reserve: (var-get reserve-stx),
        token-reserve: (var-get reserve-token),
        total-lp-supply: (var-get total-lp-supply),
        initialized: (var-get pool-initialized),
        paused: (var-get pool-paused),
        cumulative-fees: (var-get cumulative-fees)
    }
)

;; Get user's LP balance
(define-read-only (get-lp-balance (user principal))
    (default-to u0 (map-get? lp-balances user))
)

;; Get user's liquidity history
(define-read-only (get-user-history (user principal))
    (map-get? user-liquidity-history user)
)

;; Calculate output amount using constant product formula (x * y = k)
(define-read-only (get-amount-out (amount-in uint) (reserve-in uint) (reserve-out uint))
    (let
        (
            (numerator (* amount-in reserve-out))
            (denominator (+ reserve-in amount-in))
        )
        (/ numerator denominator)
    )
)

;; Get quote for adding liquidity
(define-read-only (quote-add-liquidity (stx-amount uint))
    (let
        (
            (current-stx-reserve (var-get reserve-stx))
            (current-token-reserve (var-get reserve-token))
            (current-lp-supply (var-get total-lp-supply))
        )
        (if (is-eq current-stx-reserve u0)
            { token-required: u0, lp-tokens: u0 }
            {
                token-required: (/ (* stx-amount current-token-reserve) current-stx-reserve),
                lp-tokens: (/ (* stx-amount current-lp-supply) current-stx-reserve)
            }
        )
    )
)

;; Get quote for swap STX to token
(define-read-only (quote-swap-stx-for-token (stx-amount uint))
    (let
        (
            (current-stx-reserve (var-get reserve-stx))
            (current-token-reserve (var-get reserve-token))
            (stx-with-fee (- stx-amount (/ (* stx-amount PROTOCOL-FEE) FEE-DENOMINATOR)))
        )
        {
            token-out: (get-amount-out stx-with-fee current-stx-reserve current-token-reserve),
            fee: (/ (* stx-amount PROTOCOL-FEE) FEE-DENOMINATOR),
            price-impact: (calculate-price-impact stx-amount current-stx-reserve)
        }
    )
)

;; Get quote for swap token to STX
(define-read-only (quote-swap-token-for-stx (token-amount uint))
    (let
        (
            (current-stx-reserve (var-get reserve-stx))
            (current-token-reserve (var-get reserve-token))
            (token-with-fee (- token-amount (/ (* token-amount PROTOCOL-FEE) FEE-DENOMINATOR)))
        )
        {
            stx-out: (get-amount-out token-with-fee current-token-reserve current-stx-reserve),
            fee: (/ (* token-amount PROTOCOL-FEE) FEE-DENOMINATOR),
            price-impact: (calculate-price-impact token-amount current-token-reserve)
        }
    )
)

;; Get current exchange rate
(define-read-only (get-exchange-rate)
    (let
        (
            (stx-reserve (var-get reserve-stx))
            (token-reserve (var-get reserve-token))
        )
        (if (is-eq token-reserve u0)
            u0
            (/ (* stx-reserve u1000000) token-reserve)
        )
    )
)

;; Calculate price impact percentage (in basis points)
(define-private (calculate-price-impact (amount uint) (reserve uint))
    (if (is-eq reserve u0)
        u0
        (/ (* amount FEE-DENOMINATOR) reserve)
    )
)
