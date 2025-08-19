# 🛒 DAO-Based Cooperative Store

A decentralized autonomous organization (DAO) smart contract built on Stacks where members collectively vote on product sourcing, pricing, and inventory management.

## 🏪 Features

- 👥 **Membership System**: Join the cooperative by paying a membership fee
- 🗳️ **Democratic Voting**: Members vote on product sourcing and pricing proposals
- 📦 **Product Management**: Add and update products based on community decisions
- 💰 **Decentralized Purchasing**: Members can purchase products directly from the cooperative
- 📊 **Transparent Governance**: All proposals and votes are recorded on-chain

## 🚀 Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- [Stacks CLI](https://docs.stacks.co/build-apps/references/stacks-cli) (optional)

### Installation

1. Clone this repository
```bash
git clone https://github.com/your-username/DAO-Based-Cooperative-Store.git
cd DAO-Based-Cooperative-Store
```

2. Check the contract
```bash
clarinet check
```

3. Run tests
```bash
clarinet test
```

## 📋 Usage

### 1. Join the Cooperative 👋

Pay the membership fee to become a member:
```clarity
(contract-call? .DAO-Based-Cooperative-Store join-cooperative)
```

### 2. Create a Proposal 📝

Propose new products or changes to existing ones:
```clarity
(contract-call? .DAO-Based-Cooperative-Store create-proposal 
  "Add Organic Coffee" 
  "Proposal to add organic coffee beans from local farmers"
  u0  ; new product (use existing product-id for updates)
  u500000  ; price in microSTX
  "Local Farmers Co-op"  ; supplier name
)
```

### 3. Vote on Proposals 🗳️

Members can vote for or against proposals:
```clarity
(contract-call? .DAO-Based-Cooperative-Store vote-on-proposal u0 true)  ; vote for
(contract-call? .DAO-Based-Cooperative-Store vote-on-proposal u0 false) ; vote against
```

### 4. Execute Proposals ✅

After voting period ends and proposal passes:
```clarity
(contract-call? .DAO-Based-Cooperative-Store execute-proposal u0)
```

### 5. Purchase Products 🛍️

Members can buy products from the cooperative:
```clarity
(contract-call? .DAO-Based-Cooperative-Store purchase-product u0 u2)  ; buy 2 units of product 0
```

## 📖 Contract Functions

### Public Functions

| Function | Description |
|----------|-------------|
| `join-cooperative` | 👥 Become a member by paying the fee |
| `create-proposal` | 📝 Create a new governance proposal |
| `vote-on-proposal` | 🗳️ Vote on an active proposal |
| `execute-proposal` | ✅ Execute a passed proposal |
| `update-stock` | 📦 Update product inventory (owner only) |
| `purchase-product` | 🛍️ Buy products from the store |

### Read-Only Functions

| Function | Description |
|----------|-------------|
| `get-member` | 👤 Check if address is a member |
| `get-proposal` | 📄 Get proposal details |
| `get-product` | 📦 Get product information |
| `get-membership-fee` | 💰 Get current membership fee |
| `has-voted` | ✓ Check if member voted on proposal |
| `get-contract-balance` | 💳 Get contract STX balance |

## 🔧 Configuration

- **Membership Fee**: 1 STX (1,000,000 microSTX)
- **Voting Period**: 144 blocks (~24 hours)
- **Minimum Votes**: 3 votes required to execute proposal
- **Approval Threshold**: Simple majority (more for than against)

## 🏗️ Contract Architecture

The contract uses several data structures:

- **Members Map**: Tracks cooperative membership
- **Proposals Map**: Stores all governance proposals
- **Products Map**: Contains product information
- **Member Votes Map**: Prevents double voting

## 🧪 Testing

Run the test suite:
```bash
clarinet test
```

## 🤝 Contributing

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add some amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## 📜 License

This project is licensed under the MIT License - see the LICENSE file for details.

## 🙏 Acknowledgments

- Built on the [Stacks](https://stacks.co) blockchain
- Powered by [Clarity](https://clarity-lang.org) smart contracts
- Developed with [Clarinet](https://github.com/hirosystems/clarinet)
