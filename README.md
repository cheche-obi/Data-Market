# DataMarket Smart Contract

A privacy-preserving data monetization platform with consent management built on the Stacks blockchain using Clarity.

## Overview

DataMarket enables data providers to monetize their datasets while maintaining strict privacy controls and consent management. The platform facilitates secure data transactions between providers and consumers with built-in reputation systems and automated consent tracking.

## Features

### Core Functionality
- **Data Provider Registration**: Providers can register and build reputation scores
- **Dataset Management**: Upload, manage, and monetize datasets with privacy controls
- **Consent Management**: Time-bound consent with usage tracking and expiration
- **Access Control**: Multiple access models (direct purchase, request-approval)
- **Revenue Tracking**: Automated payment distribution with platform fees
- **Reputation System**: Provider reputation based on successful transactions

### Privacy & Security
- **Data Integrity**: Cryptographic hashing for data verification
- **Privacy Levels**: Configurable privacy settings (public, private, confidential)
- **Consent Expiration**: Time-based consent with automatic expiration
- **Usage Limits**: Configurable usage caps per consent grant
- **Access Revocation**: Provider control over consent revocation

## Smart Contract Architecture

### Data Structures

#### Data Providers Map
```clarity
data-providers: principal -> {
    reputation-score: uint,
    total-earnings: uint,
    active-datasets: uint,
    joined-at: uint
}
```

#### Data Sets Map
```clarity
data-sets: uint -> {
    provider: principal,
    title: string-ascii,
    description: string-ascii,
    category: string-ascii,
    price-per-access: uint,
    data-hash: buff,
    metadata-hash: buff,
    privacy-level: uint,
    created-at: uint,
    is-active: bool,
    total-purchases: uint,
    consent-duration: uint
}
```

#### Consent Records Map
```clarity
consent-records: {data-id: uint, buyer: principal} -> {
    granted-at: uint,
    expires-at: uint,
    usage-purpose: string-ascii,
    is-active: bool,
    usage-count: uint,
    max-usage: uint
}
```

### Constants and Error Codes

| Error Code | Description |
|------------|-------------|
| u100 | Owner only operation |
| u101 | Resource not found |
| u102 | Unauthorized access |
| u103 | Invalid price |
| u104 | Insufficient funds |
| u105 | Consent expired |
| u106 | Resource already exists |
| u107 | Invalid data |

## Public Functions

### Provider Management

#### `register-provider()`
Register as a data provider on the platform.

**Returns**: `(response bool uint)`

**Example**:
```clarity
(contract-call? .data-market register-provider)
```

#### `register-dataset(title description category price data-hash metadata-hash privacy-level consent-duration)`
Register a new dataset for monetization.

**Parameters**:
- `title`: Dataset title (max 100 characters)
- `description`: Dataset description (max 500 characters)
- `category`: Data category (max 50 characters)
- `price-per-access`: Price in microSTX
- `data-hash`: SHA256 hash of the data
- `metadata-hash`: SHA256 hash of metadata
- `privacy-level`: Privacy level (1=public, 2=private, 3=confidential)
- `consent-duration`: Consent validity in blocks

**Returns**: `(response uint uint)` - Dataset ID on success

### Data Access

#### `purchase-data-access(data-id purpose max-usage)`
Direct purchase of data access with immediate consent grant.

**Parameters**:
- `data-id`: ID of the dataset
- `purpose`: Intended usage purpose (max 200 characters)
- `max-usage`: Maximum number of times data can be accessed

**Returns**: `(response bool uint)`

#### `request-data-access(data-id purpose offered-price)`
Submit a request for data access (requires provider approval).

**Parameters**:
- `data-id`: ID of the dataset
- `purpose`: Intended usage purpose
- `offered-price`: Offered price in microSTX

**Returns**: `(response uint uint)` - Request ID on success

#### `approve-access-request(request-id max-usage)`
Approve a pending access request (provider only).

**Parameters**:
- `request-id`: ID of the access request
- `max-usage`: Maximum usage count for the consent

**Returns**: `(response bool uint)`

### Consent Management

#### `record-usage(data-id)`
Record usage of accessed data (increments usage counter).

**Parameters**:
- `data-id`: ID of the accessed dataset

**Returns**: `(response bool uint)`

#### `revoke-consent(data-id buyer)`
Revoke consent for a specific buyer (provider only).

**Parameters**:
- `data-id`: ID of the dataset
- `buyer`: Principal of the buyer

**Returns**: `(response bool uint)`

### Dataset Management

#### `deactivate-dataset(data-id)`
Deactivate a dataset (provider only).

**Parameters**:
- `data-id`: ID of the dataset

**Returns**: `(response bool uint)`

## Read-Only Functions

### `get-provider-info(provider)`
Get information about a data provider.

### `get-data-set(data-id)`
Get dataset information.

### `is-consent-valid(data-id buyer)`
Check if consent is currently valid for a buyer.

### `get-consent(data-id buyer)`
Get detailed consent information.

### `can-access-data(data-id user)`
Check if a user can access specific data.

### `get-platform-fee()`
Get current platform fee in basis points.

## Usage Examples

### Register as a Provider
```clarity
;; Register as a data provider
(contract-call? .data-market register-provider)
```

### Register a Dataset
```clarity
;; Register a new dataset
(contract-call? .data-market register-dataset
    "Weather Data 2024"
    "Hourly weather measurements from Lagos, Nigeria"
    "Weather"
    u1000000  ;; 1 STX per access
    0x1234567890abcdef1234567890abcdef12345678  ;; data hash
    0xabcdef1234567890abcdef1234567890abcdef12  ;; metadata hash
    u2        ;; private data
    u1000     ;; consent valid for 1000 blocks
)
```

### Purchase Data Access
```clarity
;; Purchase access to dataset #1
(contract-call? .data-market purchase-data-access
    u1
    "Market analysis research"
    u5  ;; Can access 5 times
)
```

### Check Access Permissions
```clarity
;; Check if user can access data
(contract-call? .data-market can-access-data u1 tx-sender)

;; Check consent validity
(contract-call? .data-market is-consent-valid u1 tx-sender)
```

## Privacy Levels

| Level | Description | Use Cases |
|-------|-------------|-----------|
| 1 | Public | Open datasets, research data |
| 2 | Private | Business data, customer insights |
| 3 | Confidential | Sensitive data, personal information |

## Fee Structure

- **Platform Fee**: Configurable percentage (default: 2.5%)
- **Provider Revenue**: Price minus platform fee
- **Fee Distribution**: Automatic during purchase transactions

## Security Considerations

### Access Control
- Only dataset owners can approve requests and revoke consent
- Only contract owner can modify platform settings
- Consent expiration is automatically enforced

### Data Integrity
- All datasets must include cryptographic hashes
- Hash verification ensures data integrity
- Immutable record of all transactions

### Privacy Protection
- No actual data is stored on-chain
- Only hashes and metadata are recorded
- Consent is explicitly tracked and time-bound

## Deployment

### Prerequisites
- Stacks blockchain development environment
- Clarinet CLI tool
- STX tokens for deployment

### Deploy Contract
```bash
# Check contract syntax
clarinet check

# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet
clarinet deploy --mainnet
```

### Configuration
After deployment, the contract owner should:
1. Set appropriate platform fees
2. Configure any additional parameters
3. Test core functionality with sample data

## Integration Examples

### Frontend Integration
```javascript
// Purchase data access
const purchaseData = async (dataId, purpose, maxUsage) => {
    const functionArgs = [
        uintCV(dataId),
        stringAsciiCV(purpose),
        uintCV(maxUsage)
    ];
    
    return await makeContractCall({
        contractAddress: CONTRACT_ADDRESS,
        contractName: 'data-market',
        functionName: 'purchase-data-access',
        functionArgs,
        senderKey: PRIVATE_KEY
    });
};
```

### Backend Integration
```python
# Check consent validity before serving data
def can_serve_data(data_id, user_address):
    result = call_read_only_function(
        CONTRACT_ADDRESS,
        'data-market',
        'is-consent-valid',
        [uint_cv(data_id), principal_cv(user_address)]
    )
    return result['okay']
```

## Testing

### Unit Tests
```bash
npm install
npm test
```

### Integration Tests
Test scenarios include:
- Provider registration and dataset creation
- Direct purchase workflows
- Request-approval workflows
- Consent expiration and usage tracking
- Revenue distribution
- Access control validation

## Contributing

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request

## License

This project is licensed under the MIT License. See LICENSE file for details.

## Support

For questions and support:
- GitHub Issues: Report bugs and feature requests
- Documentation: Check the Stacks documentation for Clarity development
- Community: Join the Stacks community forums

## Roadmap

### Phase 1 (Current)
- ✅ Core contract functionality
- ✅ Basic consent management
- ✅ Payment processing

### Phase 2 (Planned)
- [ ] Advanced analytics and reporting
- [ ] Multi-token payment support
- [ ] Enhanced reputation algorithms
- [ ] Dispute resolution mechanisms

### Phase 3 (Future)
- [ ] Cross-chain data access
- [ ] AI/ML model monetization
- [ ] Federated learning integration
- [ ] Advanced privacy features (zero-knowledge proofs)