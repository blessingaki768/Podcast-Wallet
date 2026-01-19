# Decentralized Podcast Monetization Platform Contract

A blockchain-based platform built on the Stacks blockchain that enables podcast creators to monetize their content through tiered subscription models and programmatic advertising campaigns.

## Overview

This smart contract provides a complete solution for podcast monetization, handling subscription management, advertising campaign execution, revenue tracking, and automated payment distribution. All transactions are transparent and immutable on the blockchain.

## Core Features

### Podcast Management
- Register new podcasts with metadata (title, description, pricing)
- Create multiple subscription tiers with custom pricing and durations
- Track subscriber counts and cumulative revenue
- Active/inactive status management

### Subscription System
- Tiered subscription model with customizable benefits
- Automated expiration tracking based on block height
- Subscription renewal and extension capabilities
- Protection against duplicate subscriptions

### Advertising Platform
- Launch targeted or network-wide ad campaigns
- Budget-based campaign management
- Cost-per-thousand-impressions (CPM) pricing model
- Real-time impression tracking and revenue distribution
- Campaign performance analytics

### Revenue Management
- Separate tracking for subscription and advertising revenue
- 5% platform fee on all transactions
- Automated revenue distribution to creators
- Withdrawal system for accumulated earnings

## Technical Specifications

### Platform Constants

**Fee Structure:**
- Platform fee: 5% of all transactions

**Validation Limits:**
- Podcast title: Maximum 100 characters
- Podcast description: Maximum 500 characters
- Tier name: Maximum 50 characters
- Tier benefits: Maximum 200 characters

**Pricing Boundaries:**
- Minimum subscription price: 1,000 microSTX
- Maximum subscription price: 1,000,000,000 microSTX
- Maximum campaign budget: 1,000,000,000,000 microSTX

**Duration Constraints:**
- Minimum subscription duration: 144 blocks (approximately 1 day)
- Maximum subscription duration: 525,600 blocks (approximately 1 year)

**Advertising Limits:**
- Maximum impressions per recording: 1,000,000

## Data Structures

### Podcast Registry
Stores podcast metadata and statistics:
- Content creator principal
- Title and description
- Default subscription price
- Total subscribers
- Cumulative revenue
- Creation block height
- Active status

### Tier Configurations
Defines subscription tiers for each podcast:
- Display name
- Subscription price
- Access duration in blocks
- Benefits description

### User Subscriptions
Tracks active subscriptions:
- Subscribed tier ID
- Start and expiry blocks
- Cumulative payment amount
- Auto-renewal status

### Advertising Campaigns
Manages campaign details:
- Advertiser address
- Campaign title
- Optional podcast targeting
- Budget allocation and consumption
- CPM pricing
- Campaign duration
- Active status

### Revenue Ledger
Tracks creator earnings:
- Subscription-based revenue
- Advertisement-based revenue
- Available withdrawal balance
- Last withdrawal block height

## Public Functions

### Podcast Creation

**register-new-podcast**
```clarity
(register-new-podcast 
  (podcast-title (string-ascii 100))
  (podcast-description (string-ascii 500))
  (initial-base-price uint))
```
Creates a new podcast with a default "Basic" tier.

**create-new-subscription-tier**
```clarity
(create-new-subscription-tier
  (podcast-identifier uint)
  (tier-identifier uint)
  (tier-name (string-ascii 50))
  (tier-price uint)
  (tier-duration-blocks uint)
  (tier-benefits (string-ascii 200)))
```
Adds a new subscription tier to an existing podcast. Only callable by the podcast creator.

### Subscription Management

**purchase-podcast-subscription**
```clarity
(purchase-podcast-subscription
  (podcast-identifier uint)
  (tier-identifier uint))
```
Purchases a new subscription to a podcast at the specified tier.

**extend-podcast-subscription**
```clarity
(extend-podcast-subscription
  (podcast-identifier uint))
```
Extends an existing subscription for an additional period at the current tier price.

### Advertising

**launch-advertising-campaign**
```clarity
(launch-advertising-campaign
  (campaign-title (string-ascii 100))
  (optional-podcast-target (optional uint))
  (total-budget uint)
  (cost-per-mille uint)
  (campaign-duration-blocks uint))
```
Creates a new advertising campaign with specified budget and targeting parameters.

**log-advertisement-impressions**
```clarity
(log-advertisement-impressions
  (campaign-identifier uint)
  (podcast-identifier uint)
  (number-of-impressions uint))
```
Records ad impressions and distributes revenue to the podcast creator. Only callable by the podcast creator.

### Revenue Withdrawal

**process-earnings-withdrawal**
```clarity
(process-earnings-withdrawal)
```
Withdraws all accumulated earnings for the calling creator.

## Read-Only Functions

**verify-active-subscription**
```clarity
(verify-active-subscription (user-address principal) (podcast-identifier uint))
```
Returns true if the user has an active, non-expired subscription.

**get-subscription-access-status**
```clarity
(get-subscription-access-status (user-address principal) (podcast-identifier uint))
```
Returns detailed subscription status including access rights, tier ID, and expiration block.

**fetch-podcast-details**
```clarity
(fetch-podcast-details (podcast-identifier uint))
```
Retrieves complete podcast information.

**fetch-user-subscription**
```clarity
(fetch-user-subscription (user-address principal) (podcast-identifier uint))
```
Retrieves subscription details for a specific user and podcast.

**fetch-tier-configuration**
```clarity
(fetch-tier-configuration (podcast-identifier uint) (tier-identifier uint))
```
Retrieves tier configuration details.

**fetch-campaign-details**
```clarity
(fetch-campaign-details (campaign-identifier uint))
```
Retrieves advertising campaign information.

**fetch-creator-earnings**
```clarity
(fetch-creator-earnings (creator-address principal))
```
Retrieves creator earnings summary.

**fetch-campaign-performance**
```clarity
(fetch-campaign-performance
  (campaign-identifier uint)
  (podcast-identifier uint)
  (metrics-block-height uint))
```
Retrieves ad performance metrics for a specific campaign and podcast.

**get-current-block-height**
```clarity
(get-current-block-height)
```
Returns the current blockchain block height.

## Error Codes

- `u100` - Unauthorized access
- `u101` - Podcast not found
- `u102` - Subscription not found
- `u103` - Invalid amount
- `u104` - Already subscribed
- `u105` - Insufficient balance
- `u106` - Invalid duration
- `u107` - Subscription expired
- `u108` - Ad campaign not found
- `u109` - Invalid percentage
- `u110` - Campaign ended
- `u111` - Invalid tier
- `u112` - Invalid input
- `u113` - Empty string

## Usage Examples

### Creating a Podcast
```clarity
(contract-call? .podcast-platform register-new-podcast 
  "My Tech Podcast"
  "Weekly discussions about technology and innovation"
  u50000)
```

### Adding a Premium Tier
```clarity
(contract-call? .podcast-platform create-new-subscription-tier
  u1
  u2
  "Premium"
  u100000
  u4320
  "Ad-free episodes plus bonus content")
```

### Subscribing to a Podcast
```clarity
(contract-call? .podcast-platform purchase-podcast-subscription u1 u1)
```

### Launching an Ad Campaign
```clarity
(contract-call? .podcast-platform launch-advertising-campaign
  "New Product Launch"
  (some u1)
  u1000000
  u5000
  u1440)
```