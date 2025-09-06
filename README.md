# Content Distribution Smart Contract

A comprehensive Clarity smart contract for decentralized content creation, distribution, and monetization on the Stacks blockchain.

## Overview

This contract enables creators to publish digital content, set prices, and earn revenue while allowing distributors to earn commissions for promoting content. The platform takes a 5% fee from all sales.

## Features

### Content Management
- **Create Content**: Publish content with title, description, and price
- **Price Updates**: Creators can modify content pricing
- **Content Status**: Toggle content active/inactive status
- **Sales Tracking**: Monitor total sales and revenue

### Distribution Network
- **Distributor Applications**: Apply to promote specific content
- **Commission System**: Earn 1-50% commission on sales
- **Authorization**: Creators approve/reject distributor applications
- **Performance Tracking**: Monitor distributor sales and earnings

### Revenue Sharing
- **Platform Fee**: 5% automatic platform fee on all sales
- **Creator Revenue**: 95% of sale price (minus distributor commission if applicable)
- **Distributor Commission**: Configurable percentage set per content
- **Transparent Calculations**: All revenue splits are clearly defined

### User Profiles
- **Creator Profiles**: Track content count, revenue, and reputation
- **Verification System**: Platform can verify trusted creators
- **Purchase History**: Complete buyer transaction records
- **Reputation Scoring**: Automatic reputation building through sales

## Core Functions

### Public Functions

#### Content Creation
```clarity
(create-content (title (string-ascii 128)) (description (string-ascii 512)) (price uint))
```
Create new content with validation for title length, description, and price bounds.

#### Direct Purchase
```clarity
(purchase-content (content-id uint))
```
Purchase content directly from creator with automatic revenue distribution.

#### Distributor Purchase
```clarity
(purchase-via-distributor (content-id uint) (distributor principal))
```
Purchase through authorized distributor with commission sharing.

#### Distributor Management
```clarity
(apply-as-distributor (content-id uint) (commission-percentage uint) (message (string-ascii 256)))
(approve-distributor (content-id uint) (distributor principal))
```
Apply to become distributor and approve applications.

#### Content Management
```clarity
(update-content-price (content-id uint) (new-price uint))
(toggle-content-status (content-id uint))
```
Update pricing and toggle content availability.

### Administrative Functions

#### Platform Management
```clarity
(withdraw-platform-revenue (amount uint))
(toggle-contract-pause)
(verify-creator (creator principal))
```
Owner-only functions for platform management and creator verification.

### Read-Only Functions

Query contract state without modifying data:
- `get-content-info`: Retrieve content details
- `get-creator-profile`: View creator statistics
- `get-distributor-info`: Check distributor status
- `has-purchased-content`: Verify purchase status
- `get-purchase-info`: View purchase details
- `get-contract-stats`: Platform-wide statistics

## Error Codes

- `u100`: Unauthorized access
- `u101`: Content not found
- `u102`: Insufficient payment
- `u103`: Invalid percentage (must be 1-50%)
- `u104`: Already exists
- `u105`: Invalid distributor
- `u106`: Content disabled
- `u107`: Invalid input data

## Security Features

### Input Validation
- Content ID bounds checking (1 to 1,000,000)
- Price limits (1 to 1,000,000,000 microSTX)
- String length validation for all text inputs
- Commission percentage limits (1-50%)

### Access Control
- Creator-only content management
- Owner-only administrative functions
- Distributor authorization requirements
- Purchase duplicate prevention

### Contract Safety
- Pausable contract functionality
- Comprehensive error handling
- Safe arithmetic operations
- Protected STX transfers

## Usage Examples

### For Creators
1. **Publish Content**: Call `create-content` with title, description, and price
2. **Manage Distributors**: Review applications with `get-distributor-application` and approve with `approve-distributor`
3. **Update Content**: Modify prices or disable content as needed
4. **Track Performance**: Monitor sales and revenue through read-only functions

### For Distributors
1. **Find Content**: Browse available content using `get-content-info`
2. **Apply for Authorization**: Submit application with `apply-as-distributor`
3. **Promote Content**: Direct buyers to purchase via `purchase-via-distributor`
4. **Track Earnings**: Monitor commission earnings and sales performance

### For Buyers
1. **Browse Content**: Use read-only functions to explore available content
2. **Purchase Directly**: Buy from creators using `purchase-content`
3. **Purchase via Distributor**: Support distributors using `purchase-via-distributor`
4. **View History**: Check purchase records and access rights

## Deployment

Deploy using Clarinet or Stacks CLI:
```bash
clarinet deploy --network testnet
```

## Contract Limits

- Maximum 1,000,000 content items
- Maximum price: 1 billion microSTX
- Title: 128 ASCII characters
- Description: 512 ASCII characters
- Application message: 256 ASCII characters
- Distributor commission: 1-50%

## Revenue Model

**Direct Purchase**: Creator (95%) + Platform (5%)
**Distributor Purchase**: Creator (95% - commission) + Distributor (commission) + Platform (5%)

Example with 100 STX sale and 10% distributor commission:
- Platform: 5 STX
- Distributor: 9.5 STX  
- Creator: 85.5 STX