;; title: SatsFlow
;; version: 1.0.0
;; summary: AMM pool for synthetic micro-Bitcoin and STX token swaps
;; description: An AMM pool optimized for synthetic micro-Bitcoin transactions
;;              and instant swaps with Stacks tokens using constant product formula

;; traits
;;

;; token definitions
;; Synthetic micro-Bitcoin token (sBTC representation)
(define-fungible-token sats-token)
;; LP token for liquidity providers
(define-fungible-token lp-token)

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INSUFFICIENT-BALANCE (err u101))
(define-constant ERR-INVALID-AMOUNT (err u102))
(define-constant ERR-POOL-EMPTY (err u103))
(define-constant ERR-SLIPPAGE-TOO-HIGH (err u104))
(define-constant ERR-ZERO-LIQUIDITY (err u105))
(define-constant ERR-DEADLINE-PASSED (err u106))
(define-constant ERR-INSUFFICIENT-LIQUIDITY (err u107))
(define-constant ERR-TRANSFER-FAILED (err u108))

;; Fee constants (basis points - 30 = 0.3%)
(define-constant SWAP-FEE u30)
(define-constant FEE-DENOMINATOR u10000)

;; Minimum liquidity locked forever to prevent division by zero
(define-constant MINIMUM-LIQUIDITY u1000)

;; data vars
(define-data-var pool-sats-balance uint u0)
(define-data-var pool-stx-balance uint u0)
(define-data-var total-lp-supply uint u0)
(define-data-var pool-initialized bool false)
(define-data-var protocol-fee-recipient principal CONTRACT-OWNER)
(define-data-var accumulated-protocol-fees-sats uint u0)
(define-data-var accumulated-protocol-fees-stx uint u0)

;; data maps
(define-map liquidity-providers principal uint)

;; private functions

;; Note: sqrti is a built-in function in Clarity 2.0+

;; public functions

;; Initialize the pool with initial liquidity
(define-public (initialize-pool (sats-amount uint) (stx-amount uint))
    (let
        (
            (sender tx-sender)
            (initial-lp-tokens (sqrti (* sats-amount stx-amount)))
        )
        ;; Validations
        (asserts! (not (var-get pool-initialized)) ERR-NOT-AUTHORIZED)
        (asserts! (> sats-amount u0) ERR-INVALID-AMOUNT)
        (asserts! (> stx-amount u0) ERR-INVALID-AMOUNT)
        (asserts! (> initial-lp-tokens MINIMUM-LIQUIDITY) ERR-ZERO-LIQUIDITY)

        ;; Transfer STX to contract
        (try! (stx-transfer? stx-amount sender (as-contract tx-sender)))

        ;; Mint sats tokens to represent deposit (in real scenario, would be bridged)
        (try! (ft-mint? sats-token sats-amount sender))
        (try! (ft-transfer? sats-token sats-amount sender (as-contract tx-sender)))

        ;; Update pool balances
        (var-set pool-sats-balance sats-amount)
        (var-set pool-stx-balance stx-amount)

        ;; Mint LP tokens (minus minimum liquidity locked)
        (let
            (
                (lp-to-mint (- initial-lp-tokens MINIMUM-LIQUIDITY))
            )
            (try! (ft-mint? lp-token MINIMUM-LIQUIDITY (as-contract tx-sender)))
            (try! (ft-mint? lp-token lp-to-mint sender))
            (var-set total-lp-supply initial-lp-tokens)
            (map-set liquidity-providers sender lp-to-mint)
        )

        (var-set pool-initialized true)
        (ok initial-lp-tokens)
    )
)

;; Add liquidity to the pool
(define-public (add-liquidity (sats-amount uint) (min-lp-tokens uint) (deadline uint))
    (let
        (
            (sender tx-sender)
            (current-sats (var-get pool-sats-balance))
            (current-stx (var-get pool-stx-balance))
            (current-lp-supply (var-get total-lp-supply))
            ;; Calculate required STX based on current ratio
            (required-stx (/ (* sats-amount current-stx) current-sats))
            ;; Calculate LP tokens to mint proportionally
            (lp-to-mint (/ (* sats-amount current-lp-supply) current-sats))
        )
        ;; Validations
        (asserts! (var-get pool-initialized) ERR-POOL-EMPTY)
        (asserts! (<= stacks-block-height deadline) ERR-DEADLINE-PASSED)
        (asserts! (> sats-amount u0) ERR-INVALID-AMOUNT)
        (asserts! (>= lp-to-mint min-lp-tokens) ERR-SLIPPAGE-TOO-HIGH)

        ;; Transfer tokens to pool
        (try! (stx-transfer? required-stx sender (as-contract tx-sender)))
        (try! (ft-mint? sats-token sats-amount sender))
        (try! (ft-transfer? sats-token sats-amount sender (as-contract tx-sender)))

        ;; Update pool state
        (var-set pool-sats-balance (+ current-sats sats-amount))
        (var-set pool-stx-balance (+ current-stx required-stx))
        (var-set total-lp-supply (+ current-lp-supply lp-to-mint))

        ;; Mint LP tokens
        (try! (ft-mint? lp-token lp-to-mint sender))
        (map-set liquidity-providers sender
            (+ (default-to u0 (map-get? liquidity-providers sender)) lp-to-mint))

        (ok {lp-tokens: lp-to-mint, sats-deposited: sats-amount, stx-deposited: required-stx})
    )
)

;; Remove liquidity from the pool
(define-public (remove-liquidity (lp-amount uint) (min-sats uint) (min-stx uint) (deadline uint))
    (let
        (
            (sender tx-sender)
            (current-sats (var-get pool-sats-balance))
            (current-stx (var-get pool-stx-balance))
            (current-lp-supply (var-get total-lp-supply))
            ;; Calculate tokens to return proportionally
            (sats-to-return (/ (* lp-amount current-sats) current-lp-supply))
            (stx-to-return (/ (* lp-amount current-stx) current-lp-supply))
        )
        ;; Validations
        (asserts! (var-get pool-initialized) ERR-POOL-EMPTY)
        (asserts! (<= stacks-block-height deadline) ERR-DEADLINE-PASSED)
        (asserts! (> lp-amount u0) ERR-INVALID-AMOUNT)
        (asserts! (>= sats-to-return min-sats) ERR-SLIPPAGE-TOO-HIGH)
        (asserts! (>= stx-to-return min-stx) ERR-SLIPPAGE-TOO-HIGH)
        (asserts! (>= (ft-get-balance lp-token sender) lp-amount) ERR-INSUFFICIENT-BALANCE)

        ;; Burn LP tokens
        (try! (ft-burn? lp-token lp-amount sender))

        ;; Update pool state
        (var-set pool-sats-balance (- current-sats sats-to-return))
        (var-set pool-stx-balance (- current-stx stx-to-return))
        (var-set total-lp-supply (- current-lp-supply lp-amount))

        ;; Transfer tokens back to user
        (try! (as-contract (ft-transfer? sats-token sats-to-return tx-sender sender)))
        (try! (as-contract (stx-transfer? stx-to-return tx-sender sender)))

        ;; Update LP provider mapping
        (map-set liquidity-providers sender
            (- (default-to u0 (map-get? liquidity-providers sender)) lp-amount))

        (ok {sats-returned: sats-to-return, stx-returned: stx-to-return})
    )
)

;; Swap STX for synthetic sats (micro-Bitcoin)
(define-public (swap-stx-for-sats (stx-amount uint) (min-sats-out uint) (deadline uint))
    (let
        (
            (sender tx-sender)
            (current-sats (var-get pool-sats-balance))
            (current-stx (var-get pool-stx-balance))
            ;; Calculate output using constant product formula with fees
            (stx-with-fee (- stx-amount (/ (* stx-amount SWAP-FEE) FEE-DENOMINATOR)))
            (sats-out (/ (* stx-with-fee current-sats) (+ current-stx stx-with-fee)))
        )
        ;; Validations
        (asserts! (var-get pool-initialized) ERR-POOL-EMPTY)
        (asserts! (<= stacks-block-height deadline) ERR-DEADLINE-PASSED)
        (asserts! (> stx-amount u0) ERR-INVALID-AMOUNT)
        (asserts! (>= sats-out min-sats-out) ERR-SLIPPAGE-TOO-HIGH)
        (asserts! (< sats-out current-sats) ERR-INSUFFICIENT-LIQUIDITY)

        ;; Transfer STX to pool
        (try! (stx-transfer? stx-amount sender (as-contract tx-sender)))

        ;; Transfer sats to user
        (try! (as-contract (ft-transfer? sats-token sats-out tx-sender sender)))

        ;; Update pool balances
        (var-set pool-stx-balance (+ current-stx stx-amount))
        (var-set pool-sats-balance (- current-sats sats-out))

        (ok {stx-in: stx-amount, sats-out: sats-out})
    )
)

;; Swap synthetic sats for STX
(define-public (swap-sats-for-stx (sats-amount uint) (min-stx-out uint) (deadline uint))
    (let
        (
            (sender tx-sender)
            (current-sats (var-get pool-sats-balance))
            (current-stx (var-get pool-stx-balance))
            ;; Calculate output using constant product formula with fees
            (sats-with-fee (- sats-amount (/ (* sats-amount SWAP-FEE) FEE-DENOMINATOR)))
            (stx-out (/ (* sats-with-fee current-stx) (+ current-sats sats-with-fee)))
        )
        ;; Validations
        (asserts! (var-get pool-initialized) ERR-POOL-EMPTY)
        (asserts! (<= stacks-block-height deadline) ERR-DEADLINE-PASSED)
        (asserts! (> sats-amount u0) ERR-INVALID-AMOUNT)
        (asserts! (>= stx-out min-stx-out) ERR-SLIPPAGE-TOO-HIGH)
        (asserts! (< stx-out current-stx) ERR-INSUFFICIENT-LIQUIDITY)

        ;; Transfer sats to pool
        (try! (ft-transfer? sats-token sats-amount sender (as-contract tx-sender)))

        ;; Transfer STX to user
        (try! (as-contract (stx-transfer? stx-out tx-sender sender)))

        ;; Update pool balances
        (var-set pool-sats-balance (+ current-sats sats-amount))
        (var-set pool-stx-balance (- current-stx stx-out))

        (ok {sats-in: sats-amount, stx-out: stx-out})
    )
)

;; Mint sats tokens (for testing/demo - in production would be bridged)
(define-public (mint-sats (amount uint) (recipient principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (ft-mint? sats-token amount recipient)
    )
)

;; read only functions

;; Get current pool reserves
(define-read-only (get-pool-reserves)
    {
        sats-balance: (var-get pool-sats-balance),
        stx-balance: (var-get pool-stx-balance),
        lp-supply: (var-get total-lp-supply)
    }
)

;; Get quote for swapping STX to sats
(define-read-only (get-stx-to-sats-quote (stx-amount uint))
    (let
        (
            (current-sats (var-get pool-sats-balance))
            (current-stx (var-get pool-stx-balance))
            (stx-with-fee (- stx-amount (/ (* stx-amount SWAP-FEE) FEE-DENOMINATOR)))
            (sats-out (/ (* stx-with-fee current-sats) (+ current-stx stx-with-fee)))
        )
        {
            sats-out: sats-out,
            price-impact: (/ (* sats-out u10000) current-sats),
            fee: (/ (* stx-amount SWAP-FEE) FEE-DENOMINATOR)
        }
    )
)

;; Get quote for swapping sats to STX
(define-read-only (get-sats-to-stx-quote (sats-amount uint))
    (let
        (
            (current-sats (var-get pool-sats-balance))
            (current-stx (var-get pool-stx-balance))
            (sats-with-fee (- sats-amount (/ (* sats-amount SWAP-FEE) FEE-DENOMINATOR)))
            (stx-out (/ (* sats-with-fee current-stx) (+ current-sats sats-with-fee)))
        )
        {
            stx-out: stx-out,
            price-impact: (/ (* stx-out u10000) current-stx),
            fee: (/ (* sats-amount SWAP-FEE) FEE-DENOMINATOR)
        }
    )
)

;; Get current exchange rate (sats per STX)
(define-read-only (get-exchange-rate)
    (let
        (
            (current-sats (var-get pool-sats-balance))
            (current-stx (var-get pool-stx-balance))
        )
        (if (> current-stx u0)
            (/ (* current-sats u1000000) current-stx)
            u0
        )
    )
)

;; Get LP token balance for an address
(define-read-only (get-lp-balance (account principal))
    (ft-get-balance lp-token account)
)

;; Get sats token balance for an address
(define-read-only (get-sats-balance (account principal))
    (ft-get-balance sats-token account)
)

;; Check if pool is initialized
(define-read-only (is-pool-initialized)
    (var-get pool-initialized)
)

;; Calculate LP tokens for given deposit amounts
(define-read-only (calculate-lp-tokens (sats-amount uint))
    (let
        (
            (current-sats (var-get pool-sats-balance))
            (current-lp-supply (var-get total-lp-supply))
        )
        (if (> current-sats u0)
            (/ (* sats-amount current-lp-supply) current-sats)
            u0
        )
    )
)

