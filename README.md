# Context-Doc-Whisperer

> Writes the doc you wish existed before you asked.

## Overview

Context-Doc-Whisperer is a decentralized documentation management system built on the Stacks blockchain using Clarity smart contracts. This system transforms organizational tribal knowledge into stable, version-controlled documentation while maintaining accountability through automated ownership tracking and update notifications.

## Problem Statement

Organizations often struggle with:
- **Knowledge Silos**: Critical information trapped in chat threads and informal conversations
- **Documentation Drift**: Docs quickly becoming outdated as reality changes
- **Accountability Gaps**: No clear ownership or update responsibility
- **Information Loss**: Tribal knowledge disappearing when team members leave

## Solution

Context-Doc-Whisperer provides two core smart contracts that work together to solve documentation challenges:

### 1. Tribal Knowledge Extractor
Converts ephemeral tribal knowledge (Slack threads, conversations, informal notes) into permanent, blockchain-backed documentation entries with:
- Immutable audit trail of knowledge submissions
- Source attribution and context preservation
- Version tracking and history
- Validation and approval workflows

### 2. Update Nag Sprite
Ensures documentation stays current through:
- Owner assignment and responsibility tracking
- Automated drift detection and alerts
- Update cycle management
- Reputation scoring for maintainers

## Architecture

```
┌─────────────────────────────────────────────────┐
│         Context-Doc-Whisperer System            │
├─────────────────────────────────────────────────┤
│                                                 │
│  ┌────────────────────────────────────────┐   │
│  │  Tribal Knowledge Extractor            │   │
│  │  - Submit knowledge entries            │   │
│  │  - Track sources & context             │   │
│  │  - Version management                  │   │
│  │  - Approval workflow                   │   │
│  └────────────────────────────────────────┘   │
│                    ↕                            │
│  ┌────────────────────────────────────────┐   │
│  │  Update Nag Sprite                     │   │
│  │  - Assign doc owners                   │   │
│  │  - Track freshness                     │   │
│  │  - Send update reminders               │   │
│  │  - Monitor compliance                  │   │
│  └────────────────────────────────────────┘   │
│                                                 │
└─────────────────────────────────────────────────┘
```

## Smart Contracts

### tribal-knowledge-extractor.clar
Manages the lifecycle of knowledge entries from submission to stable documentation.

**Key Features:**
- Knowledge entry submission with metadata
- Source tracking (Slack, meetings, emails, etc.)
- Version control and history
- Approval and validation system
- Search and retrieval by tags/categories

### update-nag-sprite.clar
Maintains documentation freshness through ownership and automated reminders.

**Key Features:**
- Document ownership assignment
- Staleness detection based on time thresholds
- Update reminder system
- Compliance tracking
- Owner reputation scoring

## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Stacks wallet for deployment
- Node.js for running tests

### Installation

```bash
# Clone the repository
git clone <repository-url>
cd Context-Doc-Whisperer

# Check contract syntax
clarinet check

# Run tests
npm test
```

### Usage

#### Submitting Knowledge
```clarity
(contract-call? .tribal-knowledge-extractor submit-knowledge 
  "How to deploy to production"
  "slack://channel/thread-id"
  u1734567890
  (list "deployment" "production" "ops"))
```

#### Assigning Document Owner
```clarity
(contract-call? .update-nag-sprite assign-owner
  u1  ;; doc-id
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM  ;; owner principal
  u2592000)  ;; update-interval (30 days in seconds)
```

#### Checking Document Staleness
```clarity
(contract-call? .update-nag-sprite check-staleness u1)
```

## Project Structure

```
Context-Doc-Whisperer/
├── contracts/
│   ├── tribal-knowledge-extractor.clar
│   └── update-nag-sprite.clar
├── tests/
│   ├── tribal-knowledge-extractor.test.ts
│   └── update-nag-sprite.test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

## Use Cases

1. **Onboarding Documentation**: Capture and maintain onboarding knowledge that evolves with the team
2. **Incident Response**: Document lessons learned from incidents with clear ownership
3. **API Documentation**: Keep technical docs synchronized with actual implementations
4. **Process Documentation**: Maintain living documentation of team processes and workflows
5. **Compliance Records**: Create auditable trails for compliance-critical documentation

## Benefits

- **Transparency**: All documentation actions recorded on-chain
- **Accountability**: Clear ownership and update responsibilities
- **Freshness**: Automated detection of outdated documentation
- **Decentralization**: No single point of failure for critical knowledge
- **Incentivization**: Reputation system rewards good documentation practices

## Development

### Running Tests
```bash
clarinet test
```

### Deploying Contracts
```bash
clarinet deploy --testnet
```

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

## License

MIT License

## Contact

For questions and support, please open an issue in the GitHub repository.

---

Built with ❤️ using Clarity on Stacks blockchain
