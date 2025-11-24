# SatsFlow

An AMM (Automated Market Maker) pool optimized for synthetic micro-Bitcoin transactions and instant swaps with Stacks tokens. Built on the Stacks blockchain using Clarity smart contracts.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [License](#license)

## Overview

SatsFlow is a decentralized exchange protocol that enables seamless swapping between synthetic micro-Bitcoin (sats-token) and STX tokens. The protocol uses a constant product market maker formula (x * y = k) to determine exchange rates, ensuring liquidity is always available for trades.

The contract manages:
- A liquidity pool for sats-token and STX pairs
- LP (Liquidity Provider) tokens for tracking liquidity contributions
- Automated price discovery through the constant product formula
- Fee collection for liquidity providers

## Features

- **Constant Product AMM**: Implements the proven x * y = k formula for automated price discovery
- **Dual Token Support**: Facilitates swaps between synthetic sats tokens and native STX
- **Liquidity Provider Rewards**: LP token holders earn fees from all swaps (0.3% fee)
- **Slippage Protection**: Built-in minimum output checks to protect users from unfavorable trades
- **Deadline Protection**: Transaction deadline parameters prevent stale transactions from executing
- **Minimum Liquidity Lock**: Prevents pool manipulation by locking minimum liquidity permanently
- **Price Impact Calculation**: Read-only functions provide quotes with price impact estimates
- **Exchange Rate Queries**: Real-time exchange rate calculations

## Technical Specifications

| Specification | Value |
|--------------|-------|
| Blockchain | Stacks |
| Language | Clarity 3.0 |
| Epoch | Latest |
| Swap Fee | 0.3% (30 basis points) |
| Minimum Liquidity | 1,000 units (locked forever) |
| Fee Denominator | 10,000 |

### Token Definitions

- **sats-token**: Fungible token representing synthetic micro-Bitcoin
- **lp-token**: Fungible token representing liquidity provider shares

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller is not authorized for this action |
| u101 | ERR-INSUFFICIENT-BALANCE | Insufficient token balance |
| u102 | ERR-INVALID-AMOUNT | Invalid amount provided (zero or negative) |
| u103 | ERR-POOL-EMPTY | Pool has not been initialized |
| u104 | ERR-SLIPPAGE-TOO-HIGH | Output amount below minimum specified |
| u105 | ERR-ZERO-LIQUIDITY | Liquidity amount would be zero |
| u106 | ERR-DEADLINE-PASSED | Transaction deadline has passed |
| u107 | ERR-INSUFFICIENT-LIQUIDITY | Pool has insufficient liquidity |
| u108 | ERR-TRANSFER-FAILED | Token transfer failed |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2.0 or higher
- [Stacks CLI](https://docs.stacks.co/references/stacks-cli) (for deployment)
- Node.js v16+ (for testing)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-username/SatsFlow.git
cd SatsFlow
```

2. Install Clarinet (if not already installed):
```bash
# macOS
brew install clarinet

# Windows
winget install clarinet

# Linux
curl -L https://github.com/hirosystems/clarinet/releases/latest/download/clarinet-linux-x64.tar.gz | tar xz
```

3. Navigate to the contract directory:
```bash
cd SatsFlow_contract
```

4. Check the contract syntax:
```bash
clarinet check
```

5. Run the test console:
```bash
clarinet console
```

## Usage Examples

### Initialize the Pool

First-time setup with initial liquidity:

```clarity
;; Initialize pool with 1,000,000 sats and 1,000 STX
(contract-call? .SatsFlow initialize-pool u1000000 u1000000000)
```

### Add Liquidity

Provide liquidity to earn LP tokens:

```clarity
;; Add 100,000 sats worth of liquidity
;; min-lp-tokens: minimum LP tokens to receive (slippage protection)
;; deadline: block height deadline
(contract-call? .SatsFlow add-liquidity u100000 u9000 u150000)
```

### Remove Liquidity

Withdraw your liquidity:

```clarity
;; Remove liquidity by burning 5,000 LP tokens
;; min-sats: minimum sats to receive
;; min-stx: minimum STX to receive
;; deadline: block height deadline
(contract-call? .SatsFlow remove-liquidity u5000 u40000 u40000000 u150000)
```

### Swap STX for Sats

Exchange STX tokens for synthetic sats:

```clarity
;; Swap 100 STX for sats
;; min-sats-out: minimum sats to receive
;; deadline: block height deadline
(contract-call? .SatsFlow swap-stx-for-sats u100000000 u90000 u150000)
```

### Swap Sats for STX

Exchange synthetic sats for STX tokens:

```clarity
;; Swap 10,000 sats for STX
;; min-stx-out: minimum STX to receive
;; deadline: block height deadline
(contract-call? .SatsFlow swap-sats-for-stx u10000 u9000000 u150000)
```

### Get Swap Quotes

Query expected output before executing a swap:

```clarity
;; Get quote for swapping 100 STX to sats
(contract-call? .SatsFlow get-stx-to-sats-quote u100000000)
;; Returns: {sats-out: <amount>, price-impact: <basis-points>, fee: <amount>}

;; Get quote for swapping 10,000 sats to STX
(contract-call? .SatsFlow get-sats-to-stx-quote u10000)
;; Returns: {stx-out: <amount>, price-impact: <basis-points>, fee: <amount>}
```

### Query Pool State

```clarity
;; Get current pool reserves
(contract-call? .SatsFlow get-pool-reserves)
;; Returns: {sats-balance: <amount>, stx-balance: <amount>, lp-supply: <amount>}

;; Get current exchange rate (sats per STX, scaled by 1,000,000)
(contract-call? .SatsFlow get-exchange-rate)

;; Check if pool is initialized
(contract-call? .SatsFlow is-pool-initialized)

;; Get LP token balance for an address
(contract-call? .SatsFlow get-lp-balance 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)

;; Get sats token balance for an address
(contract-call? .SatsFlow get-sats-balance 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

## Contract Functions

### Public Functions

#### `initialize-pool`
```clarity
(define-public (initialize-pool (sats-amount uint) (stx-amount uint))
```
Initializes the AMM pool with initial liquidity. Can only be called once.

**Parameters:**
- `sats-amount`: Initial amount of sats tokens to deposit
- `stx-amount`: Initial amount of STX to deposit

**Returns:** Number of LP tokens minted

---

#### `add-liquidity`
```clarity
(define-public (add-liquidity (sats-amount uint) (min-lp-tokens uint) (deadline uint))
```
Adds liquidity to the pool and mints LP tokens.

**Parameters:**
- `sats-amount`: Amount of sats tokens to deposit
- `min-lp-tokens`: Minimum LP tokens to receive (slippage protection)
- `deadline`: Block height by which transaction must execute

**Returns:** Tuple with `{lp-tokens, sats-deposited, stx-deposited}`

---

#### `remove-liquidity`
```clarity
(define-public (remove-liquidity (lp-amount uint) (min-sats uint) (min-stx uint) (deadline uint))
```
Removes liquidity from the pool by burning LP tokens.

**Parameters:**
- `lp-amount`: Amount of LP tokens to burn
- `min-sats`: Minimum sats to receive (slippage protection)
- `min-stx`: Minimum STX to receive (slippage protection)
- `deadline`: Block height by which transaction must execute

**Returns:** Tuple with `{sats-returned, stx-returned}`

---

#### `swap-stx-for-sats`
```clarity
(define-public (swap-stx-for-sats (stx-amount uint) (min-sats-out uint) (deadline uint))
```
Swaps STX tokens for synthetic sats.

**Parameters:**
- `stx-amount`: Amount of STX to swap
- `min-sats-out`: Minimum sats to receive (slippage protection)
- `deadline`: Block height by which transaction must execute

**Returns:** Tuple with `{stx-in, sats-out}`

---

#### `swap-sats-for-stx`
```clarity
(define-public (swap-sats-for-stx (sats-amount uint) (min-stx-out uint) (deadline uint))
```
Swaps synthetic sats for STX tokens.

**Parameters:**
- `sats-amount`: Amount of sats to swap
- `min-stx-out`: Minimum STX to receive (slippage protection)
- `deadline`: Block height by which transaction must execute

**Returns:** Tuple with `{sats-in, stx-out}`

---

#### `mint-sats`
```clarity
(define-public (mint-sats (amount uint) (recipient principal))
```
Mints sats tokens (owner-only function for testing/demo purposes).

**Parameters:**
- `amount`: Amount of sats tokens to mint
- `recipient`: Address to receive the minted tokens

**Returns:** Success or error

---

### Read-Only Functions

#### `get-pool-reserves`
Returns current pool balances and LP supply.

#### `get-stx-to-sats-quote`
Returns expected output, price impact, and fee for STX to sats swap.

#### `get-sats-to-stx-quote`
Returns expected output, price impact, and fee for sats to STX swap.

#### `get-exchange-rate`
Returns current exchange rate (sats per STX, scaled by 1,000,000).

#### `get-lp-balance`
Returns LP token balance for a given address.

#### `get-sats-balance`
Returns sats token balance for a given address.

#### `is-pool-initialized`
Returns whether the pool has been initialized.

#### `calculate-lp-tokens`
Calculates LP tokens that would be minted for a given sats deposit.

## Deployment Guide

### Local Development (Devnet)

1. Start the local Stacks node:
```bash
clarinet devnet start
```

2. Deploy contracts:
```bash
clarinet deployments apply -p devnet
```

### Testnet Deployment

1. Configure your wallet in `Clarinet.toml`

2. Generate deployment plan:
```bash
clarinet deployments generate --testnet
```

3. Deploy to testnet:
```bash
clarinet deployments apply -p testnet
```

4. Verify deployment on [Stacks Explorer](https://explorer.stacks.co/?chain=testnet)

### Mainnet Deployment

1. Ensure thorough testing on testnet

2. Generate mainnet deployment plan:
```bash
clarinet deployments generate --mainnet
```

3. Review and apply deployment:
```bash
clarinet deployments apply -p mainnet
```

4. Verify on [Stacks Explorer](https://explorer.stacks.co/)

### Post-Deployment Steps

1. Initialize the pool with appropriate liquidity ratios
2. Verify all read-only functions return expected values
3. Test a small swap transaction
4. Monitor pool activity through events

## Security Notes

### Security Considerations

1. **Minimum Liquidity Lock**: The contract locks a minimum of 1,000 LP tokens permanently to prevent manipulation of an empty pool. This is standard AMM security practice.

2. **Slippage Protection**: All swap and liquidity functions include minimum output parameters to protect users from sandwich attacks and front-running.

3. **Deadline Protection**: Transactions include block height deadlines to prevent stale transactions from executing at unfavorable rates.

4. **Owner Privileges**: The `mint-sats` function is restricted to the contract owner. In production, this would be replaced with a proper bridging mechanism.

5. **Integer Overflow**: Clarity's native uint arithmetic prevents overflow issues inherent in other languages.

6. **Reentrancy**: Clarity's execution model prevents reentrancy attacks by design.

### Recommended Practices

- **Always set appropriate slippage tolerance**: Use the quote functions to determine reasonable minimums
- **Set realistic deadlines**: Account for network congestion when setting block height deadlines
- **Monitor pool ratios**: Large swaps can significantly impact price; consider splitting large trades
- **Verify pool state**: Check `is-pool-initialized` before attempting interactions

### Audit Status

This contract has not been audited. Use at your own risk. Before mainnet deployment, it is strongly recommended to:

1. Complete comprehensive unit and integration tests
2. Conduct a professional security audit
3. Deploy on testnet with extended testing period
4. Implement monitoring and alerting systems

### Known Limitations

- The `mint-sats` function is for demonstration purposes and should be replaced with a proper bridge mechanism in production
- No oracle integration for external price feeds
- No governance mechanism for fee adjustment
- Protocol fees are tracked but withdrawal mechanism not implemented

## License

This project is open source. Please review the license file for specific terms and conditions.

---

## Contributing

Contributions are welcome. Please ensure all changes pass Clarinet checks and include appropriate tests.

## Support

For questions and support, please open an issue in the repository.
