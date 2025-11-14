# Carbon Footprint Offsetting Subscription Contract

A decentralized subscription-based smart contract for purchasing and managing carbon offset credits on the Stacks blockchain.

## Overview

This Clarity smart contract enables users to subscribe to carbon offsetting services, purchase carbon credits, and track their environmental impact through blockchain technology. The contract supports multiple subscription tiers and provides transparent tracking of all carbon offset transactions.

## Features

### Subscription Tiers

- **Basic**: 1 STX/month - Entry-level carbon offsetting
- **Standard**: 2.5 STX/month - Enhanced offsetting capacity  
- **Premium**: 5 STX/month - Maximum offset commitment

### Core Functionality

1. **Subscription Management**
   - Subscribe to a tier with automatic 30-day duration (~4,320 blocks)
   - Renew subscriptions manually or enable auto-renewal
   - Upgrade to higher tiers (pays price difference)
   - Cancel subscriptions at any time

2. **Carbon Offset Purchases**
   - Purchase carbon credits measured in tons
   - Default price: 0.1 STX per ton (adjustable by admin)
   - Transaction history tracking for each user
   - Requires active subscription to purchase

3. **Provider Management**
   - Register verified carbon offset providers
   - Track provider statistics and supply
   - Deactivate non-compliant providers

## Contract Functions

### Public Functions (User)

```clarity
(subscribe (tier-name))              ;; Subscribe to basic/standard/premium
(renew-subscription)                 ;; Manually renew subscription
(cancel-subscription)                ;; Cancel active subscription
(toggle-auto-renew)                  ;; Enable/disable auto-renewal
(purchase-offset (tons))             ;; Buy carbon credits in tons
(upgrade-subscription (new-tier))    ;; Upgrade to higher tier
```

### Read-Only Functions

```clarity
(get-subscription (user))            ;; Get user subscription details
(is-subscription-active (user))      ;; Check if subscription is valid
(get-total-offset)                   ;; Total tons offset by all users
(get-total-subscribers)              ;; Current subscriber count
(get-treasury-balance)               ;; Contract balance
(get-offset-price)                   ;; Current price per ton
(get-user-offset-history (user tx-id)) ;; User transaction details
(get-user-tx-count (user))           ;; Number of user transactions
(calculate-subscription-cost (tier)) ;; Get tier pricing
```

### Admin Functions (Owner Only)

```clarity
(register-provider (provider name))  ;; Add verified provider
(update-offset-price (new-price))    ;; Adjust ton pricing
(withdraw-treasury (amount recipient)) ;; Withdraw funds
(deactivate-provider (provider))     ;; Disable provider
```

## Data Structures

### Subscription Data
```clarity
{
  tier: string,           ;; Subscription tier name
  cost: uint,            ;; Monthly cost in micro-STX
  start-block: uint,     ;; Subscription start block
  expiry-block: uint,    ;; Expiration block height
  total-offset: uint,    ;; Total tons offset by user
  auto-renew: bool,      ;; Auto-renewal status
  active: bool           ;; Subscription active status
}
```

### Offset Transaction Data
```clarity
{
  amount-tons: uint,     ;; Carbon tons purchased
  timestamp: uint,       ;; Block height of purchase
  cost: uint            ;; Total cost in micro-STX
}
```

## Error Codes

- `u100` - Owner-only function
- `u101` - Subscription not found
- `u102` - Subscription already exists
- `u103` - Insufficient balance
- `u104` - Subscription expired
- `u105` - Invalid amount
- `u106` - Unauthorized access
- `u107` - Invalid tier
- `u108` - Already active

## Usage Examples

### Subscribe to a Tier
```clarity
(contract-call? .carbon-offset subscribe "basic")
```

### Purchase Carbon Offsets
```clarity
;; Buy 10 tons of carbon credits (costs 1 STX at default price)
(contract-call? .carbon-offset purchase-offset u10)
```

### Check Subscription Status
```clarity
(contract-call? .carbon-offset is-subscription-active tx-sender)
```

### Upgrade Subscription
```clarity
(contract-call? .carbon-offset upgrade-subscription "premium")
```

## Security Features

- ✅ Owner-only administrative functions
- ✅ Subscription validation before offset purchases
- ✅ Balance checks on all transfers
- ✅ Comprehensive error handling
- ✅ Protection against double subscriptions
- ✅ Expiration checking for active subscriptions

## Token Economics

- All payments made in STX
- Funds held in contract treasury
- Owner can withdraw for carbon offset project funding
- Transparent tracking of all transactions

## Deployment

1. Deploy contract to Stacks blockchain
2. Contract owner is set to deploying address
3. Initialize with default offset price (0.1 STX/ton)
4. Register verified carbon offset providers
5. Users can begin subscribing

## Future Enhancements

- Multi-signature treasury withdrawals
- Dynamic pricing based on market rates
- NFT certificates for offset milestones
- Integration with real-world carbon registries
- Governance token for decentralized management
