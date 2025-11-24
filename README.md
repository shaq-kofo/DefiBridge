# DefiBridge

A core Automated Market Maker (AMM) pool providing deep liquidity to enable generalized Bitcoin DeFi primitives on the Stacks blockchain.

## Overview

DefiBridge is a decentralized exchange protocol built on Stacks that enables trustless token swaps using the constant product market maker formula (x * y = k). It provides liquidity providers with LP tokens representing their share of the pool, while enabling traders to swap between STX and other tokens with minimal slippage.

## Features

### Core AMM Functionality
- **Constant Product Market Maker**: Implements the proven x * y = k formula for price discovery
- **Deep Liquidity Pools**: Supports large trades with predictable price impact
- **LP Token System**: Fungible LP tokens represent liquidity provider shares
- **Minimum Liquidity Lock**: 1000 units locked forever to prevent pool manipulation

### Trading Features
- **Bidirectional Swaps**: Swap STX for tokens or tokens for STX
- **Slippage Protection**: Minimum output amount parameters prevent unfavorable trades
- **Deadline Protection**: Transaction deadline prevents stale transactions from executing
- **Price Impact Calculation**: Real-time price impact quotes in basis points

### Liquidity Management
- **Proportional Liquidity**: Add/remove liquidity while maintaining pool ratio
- **LP Balance Tracking**: On-chain tracking of individual LP token balances
- **User History**: Tracks total STX and tokens provided by each user
- **Quote Functions**: Preview liquidity additions before committing

### Protocol Features
- **0.3% Protocol Fee**: 30 basis points fee on all swaps
- **Fee Accumulator**: Tracks cumulative fees collected
- **Emergency Pause**: Owner can pause pool operations
- **Comprehensive Error Handling**: Descriptive error codes for all failure cases

## Technical Specifications

| Specification | Value |
|--------------|-------|
| Blockchain | Stacks |
| Language | Clarity 3 |
| Protocol Fee | 0.3% (30 basis points) |
| Minimum Liquidity | 1000 units |
| Price Precision | 6 decimal places (1000000) |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller is not authorized for this action |
| u101 | ERR-POOL-NOT-INITIALIZED | Pool must be initialized first |
| u102 | ERR-POOL-ALREADY-INITIALIZED | Pool has already been initialized |
| u103 | ERR-INSUFFICIENT-LIQUIDITY | Not enough liquidity in pool |
| u104 | ERR-INSUFFICIENT-BALANCE | User has insufficient balance |
| u105 | ERR-INVALID-AMOUNT | Invalid amount provided |
| u106 | ERR-SLIPPAGE-TOO-HIGH | Output below minimum threshold |
| u107 | ERR-ZERO-AMOUNT | Amount cannot be zero |
| u108 | ERR-SAME-TOKEN | Cannot swap same token |
| u109 | ERR-DEADLINE-PASSED | Transaction deadline exceeded |
| u110 | ERR-MIN-LIQUIDITY | Below minimum liquidity requirement |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Stacks CLI](https://docs.stacks.co/understand-stacks/command-line-interface) (optional, for deployment)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/DefiBridge.git
cd DefiBridge
```

2. Install dependencies and verify setup:
```bash
cd DefiBridge_contract
clarinet check
```

3. Run tests:
```bash
clarinet test
```

4. Start local development console:
```bash
clarinet console
```

## Usage Examples

### Initialize Pool

Initialize the pool with initial liquidity (first-time setup only):

```clarity
(contract-call? .DefiBridge initialize-pool u1000000 u1000000)
```

This creates the initial pool with 1,000,000 STX and 1,000,000 tokens, minting LP tokens to the initializer.

### Add Liquidity

Add liquidity to receive LP tokens:

```clarity
;; Add 10000 STX with minimum 9500 LP tokens expected, deadline at block 100000
(contract-call? .DefiBridge add-liquidity u10000 u9500 u100000)
```

Returns: `{ lp-tokens: uint, token-amount: uint }`

### Remove Liquidity

Burn LP tokens to withdraw proportional assets:

```clarity
;; Remove 5000 LP tokens, expect at least 4800 STX and 4800 tokens
(contract-call? .DefiBridge remove-liquidity u5000 u4800 u4800 u100000)
```

Returns: `{ stx-amount: uint, token-amount: uint }`

### Swap STX for Tokens

Exchange STX for tokens:

```clarity
;; Swap 1000 STX for minimum 950 tokens
(contract-call? .DefiBridge swap-stx-for-token u1000 u950 u100000)
```

Returns: `{ token-out: uint, effective-price: uint }`

### Swap Tokens for STX

Exchange tokens for STX:

```clarity
;; Swap 1000 tokens for minimum 950 STX
(contract-call? .DefiBridge swap-token-for-stx u1000 u950 u100000)
```

Returns: `{ stx-out: uint, effective-price: uint }`

### Query Functions

Get pool information:

```clarity
(contract-call? .DefiBridge get-pool-info)
;; Returns: { stx-reserve, token-reserve, total-lp-supply, initialized, paused, cumulative-fees }
```

Get swap quotes:

```clarity
;; Quote for swapping 1000 STX to tokens
(contract-call? .DefiBridge quote-swap-stx-for-token u1000)
;; Returns: { token-out, fee, price-impact }

;; Quote for swapping 1000 tokens to STX
(contract-call? .DefiBridge quote-swap-token-for-stx u1000)
;; Returns: { stx-out, fee, price-impact }
```

Get user balances:

```clarity
(contract-call? .DefiBridge get-lp-balance 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
(contract-call? .DefiBridge get-user-history 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

## Contract Functions Documentation

### Public Functions

#### `initialize-pool`
```clarity
(define-public (initialize-pool (stx-amount uint) (token-amount uint)))
```
Initializes the AMM pool with initial liquidity. Can only be called once. LP tokens minted equal sqrt(stx-amount * token-amount) minus minimum liquidity.

**Parameters:**
- `stx-amount`: Initial STX to deposit
- `token-amount`: Initial tokens to deposit

**Returns:** `(ok uint)` - Initial LP tokens minted

---

#### `add-liquidity`
```clarity
(define-public (add-liquidity (stx-amount uint) (min-lp-tokens uint) (deadline uint)))
```
Adds liquidity to the pool in the current ratio. Token amount calculated automatically based on current reserves.

**Parameters:**
- `stx-amount`: STX amount to deposit
- `min-lp-tokens`: Minimum LP tokens to receive (slippage protection)
- `deadline`: Block height deadline

**Returns:** `(ok { lp-tokens: uint, token-amount: uint })`

---

#### `remove-liquidity`
```clarity
(define-public (remove-liquidity (lp-amount uint) (min-stx uint) (min-token uint) (deadline uint)))
```
Burns LP tokens and returns proportional STX and tokens to the caller.

**Parameters:**
- `lp-amount`: LP tokens to burn
- `min-stx`: Minimum STX to receive
- `min-token`: Minimum tokens to receive
- `deadline`: Block height deadline

**Returns:** `(ok { stx-amount: uint, token-amount: uint })`

---

#### `swap-stx-for-token`
```clarity
(define-public (swap-stx-for-token (stx-amount uint) (min-token-out uint) (deadline uint)))
```
Swaps STX for tokens using the constant product formula. Applies 0.3% protocol fee.

**Parameters:**
- `stx-amount`: STX to swap
- `min-token-out`: Minimum tokens to receive
- `deadline`: Block height deadline

**Returns:** `(ok { token-out: uint, effective-price: uint })`

---

#### `swap-token-for-stx`
```clarity
(define-public (swap-token-for-stx (token-amount uint) (min-stx-out uint) (deadline uint)))
```
Swaps tokens for STX using the constant product formula. Applies 0.3% protocol fee.

**Parameters:**
- `token-amount`: Tokens to swap
- `min-stx-out`: Minimum STX to receive
- `deadline`: Block height deadline

**Returns:** `(ok { stx-out: uint, effective-price: uint })`

---

#### `set-pool-paused`
```clarity
(define-public (set-pool-paused (paused bool)))
```
Admin function to pause or unpause the pool. Only callable by contract owner.

**Parameters:**
- `paused`: true to pause, false to unpause

**Returns:** `(ok bool)`

### Read-Only Functions

#### `get-pool-info`
Returns current pool state including reserves, LP supply, initialization status, pause status, and cumulative fees.

#### `get-lp-balance`
Returns LP token balance for a specific user.

#### `get-user-history`
Returns user's liquidity provision history including total STX and tokens provided.

#### `get-amount-out`
Calculates output amount using constant product formula given input amount and reserves.

#### `quote-add-liquidity`
Returns quote for adding liquidity including required tokens and expected LP tokens.

#### `quote-swap-stx-for-token`
Returns swap quote including output amount, fee, and price impact.

#### `quote-swap-token-for-stx`
Returns swap quote including output amount, fee, and price impact.

#### `get-exchange-rate`
Returns current exchange rate (STX per token with 6 decimal precision).

## Deployment Guide

### Local Development

1. Start local devnet:
```bash
clarinet devnet start
```

2. Deploy contracts:
```bash
clarinet deployments apply -p deployments/default.devnet-plan.yaml
```

### Testnet Deployment

1. Configure deployment plan in `deployments/default.testnet-plan.yaml`

2. Deploy to testnet:
```bash
clarinet deployments apply -p deployments/default.testnet-plan.yaml --no-dashboard
```

3. Verify deployment on [Stacks Explorer](https://explorer.stacks.co/?chain=testnet)

### Mainnet Deployment

1. Ensure thorough testing on testnet
2. Complete security audit
3. Configure mainnet deployment plan
4. Deploy with sufficient STX for transaction fees:
```bash
clarinet deployments apply -p deployments/default.mainnet-plan.yaml --no-dashboard
```

### Post-Deployment

1. Initialize the pool with initial liquidity
2. Verify all read-only functions return expected values
3. Test small swap to confirm functionality
4. Monitor cumulative-fees to ensure fee collection works

## Security Notes

### Security Considerations

1. **Minimum Liquidity Lock**: The first 1000 LP tokens are permanently locked to prevent manipulation attacks on empty pools.

2. **Slippage Protection**: All swap and liquidity functions include minimum output parameters. Always set reasonable slippage tolerances.

3. **Deadline Protection**: Include appropriate block height deadlines to prevent stale transactions from executing at unfavorable rates.

4. **Integer Division**: Clarity uses integer division which may result in small rounding losses. This is expected behavior.

5. **Owner Privileges**: The contract owner can pause the pool. Ensure the owner address is secure or implement multi-sig governance.

6. **No Reentrancy**: Clarity's execution model prevents reentrancy attacks by design.

### Best Practices

- Always use quote functions before executing swaps
- Set reasonable slippage tolerances (1-3% for normal conditions)
- Verify pool reserves before large trades
- Monitor price impact for large swaps
- Check pool pause status before transactions

### Audit Status

This contract should undergo a professional security audit before mainnet deployment with significant value.

### Known Limitations

- Single token pair per pool instance
- No flash loan functionality
- No oracle integration for external price feeds
- LP tokens must be managed through contract (no direct transfers between users without custom wrapper)

## License

This project is licensed under the MIT License.

## Contributing

Contributions are welcome. Please submit issues and pull requests to the project repository.

## Support

For questions and support, please open an issue in the project repository.
