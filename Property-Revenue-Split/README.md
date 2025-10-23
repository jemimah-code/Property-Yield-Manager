# Real Estate Rental Income Distribution Contract

## Overview

This Clarity smart contract manages and distributes monthly rental payments in stablecoins to fractional property token holders. It enables real estate tokenization where property ownership is represented by fungible tokens, and rental income is automatically distributed proportionally to token holders.

## Key Features

- Multiple property management with unique identifiers
- Automated and manual yield claiming mechanisms
- Monthly rental income tracking by period (month/year)
- Proportional distribution based on token ownership
- Gas-optimized batch distribution processing
- Comprehensive validation and error handling
- Administrative controls for property and token management

## Contract Architecture

### Constants

**Operational Parameters:**
- `default-distribution-threshold`: 1,000,000 (default gas limit)
- `estimated-gas-per-holder`: 50,000 (gas estimation per holder)
- `max-gas-limit`: 10,000,000 (maximum allowed gas limit)

**Validation Boundaries:**
- `min-month` / `max-month`: 1-12 (valid month range)
- `min-year` / `max-year`: 2020-2100 (valid year range)
- `max-property-id`: 1,000,000 (maximum property identifier)
- `max-token-balance`: 1,000,000,000,000 (maximum token balance)

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 100 | ERR-UNAUTHORIZED-ACCESS | Caller is not authorized |
| 101 | ERR-INVALID-AMOUNT | Invalid amount specified |
| 102 | ERR-NO-YIELD-AVAILABLE | No yield available to claim |
| 103 | ERR-YIELD-ALREADY-CLAIMED | Yield already claimed for period |
| 104 | ERR-PROPERTY-NOT-FOUND | Property does not exist |
| 105 | ERR-INSUFFICIENT-GAS-BUDGET | Gas budget exceeded |
| 106 | ERR-PROPERTY-ALREADY-EXISTS | Property ID already registered |
| 107 | ERR-INVALID-MONTH | Month outside valid range |
| 108 | ERR-INVALID-YEAR | Year outside valid range |
| 109 | ERR-INVALID-ADDRESS | Invalid principal address |
| 110 | ERR-INVALID-GAS-LIMIT | Gas limit exceeds maximum |
| 111 | ERR-INVALID-PROPERTY-ID | Property ID outside valid range |
| 112 | ERR-INVALID-TOKEN-BALANCE | Token balance exceeds supply |

## Data Structures

### Property Registry

Stores core property information:
- `issued-token-supply`: Total number of tokens issued for the property
- `current-monthly-rental`: Most recent monthly rental amount
- `last-distribution-height`: Block height of last distribution
- `is-active`: Property active status

### Rental Yield Records

Tracks rental income by period (property, month, year):
- `total-rental-amount`: Total rental income for the period
- `rental-per-token-share`: Income allocated per token
- `has-been-distributed`: Distribution completion status
- `recorded-at-height`: Block height when recorded

### Holder Token Balances

Maps property and holder to token ownership:
- `token-amount`: Number of tokens held

### Claimed Rental Yields

Tracks yield claims by holder and period:
- `claimed-amount`: Amount claimed
- `is-claimed`: Claim status
- `claimed-at-height`: Block height when claimed

### Pending Rental Yields

Accumulates unclaimed yields per holder:
- `accumulated-unclaimed`: Total pending yield amount

## Administrative Functions

### register-new-property

Registers a new property in the system.

**Parameters:**
- `property-id` (uint): Unique property identifier
- `total-token-supply` (uint): Total tokens to be issued

**Access:** Contract administrator only

**Usage:**
```clarity
(contract-call? .rental-contract register-new-property u1 u1000000)
```

### record-monthly-rental-income

Records rental income for a specific period.

**Parameters:**
- `property-id` (uint): Property identifier
- `month` (uint): Month (1-12)
- `year` (uint): Year (2020-2100)
- `total-rental-income` (uint): Total rental amount

**Access:** Contract administrator only

**Usage:**
```clarity
(contract-call? .rental-contract record-monthly-rental-income u1 u10 u2024 u50000)
```

### update-holder-token-balance

Updates token balance for a holder.

**Parameters:**
- `property-id` (uint): Property identifier
- `holder-address` (principal): Token holder address
- `new-balance` (uint): New token balance

**Access:** Contract administrator only

**Usage:**
```clarity
(contract-call? .rental-contract update-holder-token-balance u1 'SP... u1000)
```

### execute-batch-distribution

Processes yield distribution for multiple holders.

**Parameters:**
- `property-id` (uint): Property identifier
- `recipient-list` (list 100 principal): List of recipient addresses

**Access:** Contract administrator only

**Constraints:** Gas cost must not exceed configured limit

### adjust-gas-limit

Adjusts the gas limit for batch distributions.

**Parameters:**
- `new-limit` (uint): New gas limit (max 10,000,000)

**Access:** Contract administrator only

### transfer-contract-administration

Transfers administrative control to a new address.

**Parameters:**
- `new-administrator` (principal): New administrator address

**Access:** Current administrator only

## User Functions

### synchronize-pending-yields

Synchronizes pending yields for a property holder.

**Parameters:**
- `property-id` (uint): Property identifier

**Access:** Any token holder

**Returns:** Success boolean

### claim-rental-yield-for-period

Claims rental yield for a specific period.

**Parameters:**
- `property-id` (uint): Property identifier
- `month` (uint): Distribution month
- `year` (uint): Distribution year

**Access:** Any token holder

**Returns:** Claimable amount (uint)

**Usage:**
```clarity
(contract-call? .rental-contract claim-rental-yield-for-period u1 u10 u2024)
```

### claim-all-accumulated-yield

Claims all accumulated pending yields for a property.

**Parameters:**
- `property-id` (uint): Property identifier

**Access:** Any token holder

**Returns:** Total claimed amount (uint)

**Usage:**
```clarity
(contract-call? .rental-contract claim-all-accumulated-yield u1)
```

## Read-Only Functions

### get-pending-yield-amount

Returns pending yield amount for a holder.

**Parameters:**
- `property-id` (uint): Property identifier
- `holder-address` (principal): Holder address

**Returns:** Pending amount (uint)

### get-rental-record-for-period

Retrieves rental record for a specific period.

**Parameters:**
- `property-id` (uint): Property identifier
- `month` (uint): Month
- `year` (uint): Year

**Returns:** Optional rental yield record

### get-property-details

Retrieves detailed property information.

**Parameters:**
- `property-id` (uint): Property identifier

**Returns:** Optional property data

### get-holder-token-amount

Returns token balance for a holder.

**Parameters:**
- `property-id` (uint): Property identifier
- `holder-address` (principal): Holder address

**Returns:** Token amount (uint)

### check-yield-claim-status

Checks if yield has been claimed for a period.

**Parameters:**
- `property-id` (uint): Property identifier
- `holder-address` (principal): Holder address
- `month` (uint): Month
- `year` (uint): Year

**Returns:** Boolean claim status

### get-current-administrator

Returns the current contract administrator address.

**Returns:** Administrator principal

### get-total-registered-properties

Returns the total number of registered properties.

**Returns:** Property count (uint)

### get-current-gas-limit

Returns the current gas limit for batch distributions.

**Returns:** Gas limit (uint)

### get-stablecoin-contract-address

Returns the configured stablecoin token contract address.

**Returns:** Contract principal

## Workflow Example

### Property Registration and Income Distribution

1. **Register Property:**
   ```clarity
   (register-new-property u1 u1000000)
   ```

2. **Set Token Balances:**
   ```clarity
   (update-holder-token-balance u1 'SP1... u100000)
   (update-holder-token-balance u1 'SP2... u200000)
   ```

3. **Record Monthly Income:**
   ```clarity
   (record-monthly-rental-income u1 u1 u2024 u50000)
   ```

4. **Holder Claims Yield:**
   ```clarity
   (claim-rental-yield-for-period u1 u1 u2024)
   ```

### Batch Distribution

1. **Execute Batch:**
   ```clarity
   (execute-batch-distribution u1 (list 'SP1... 'SP2... 'SP3...))
   ```