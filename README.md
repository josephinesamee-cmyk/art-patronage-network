A decentralized crowdfunding platform enabling supporters to back artists and share in their financial success through royalty distribution.

## Overview

The Art Patronage Network transforms traditional art patronage by allowing fans and supporters to directly fund artists' careers while earning proportional royalties from the artist's future revenue streams. This creates a sustainable ecosystem where early supporters benefit alongside the artists they champion.

## Core Functionality

### Artist Registration
Artists register their profiles with biographical information, portfolio links, and funding goals. Each artist establishes their campaign parameters including minimum contribution thresholds and royalty percentages.

### Crowdfunding Campaigns
Supporters contribute STX tokens to artist campaigns. Contributions are tracked individually, establishing each patron's ownership stake in the artist's future earnings. Campaigns have configurable duration limits and funding targets.

### Royalty Distribution
When artists generate revenue from sales, performances, or licensing deals, they deposit earnings into the contract. The system automatically calculates and distributes royalties to all patrons based on their proportional contribution to the artist's total funding.

### Patron Benefits
Contributors receive patronage certificates representing their support level. These certificates determine royalty percentages and can track multiple artists simultaneously. Patrons can view their accumulated earnings and withdraw available funds.

### Artist Revenue Reporting
Artists submit revenue reports with transaction details. The contract validates submissions, calculates distribution amounts, and queues royalty payments. Transparent reporting ensures accountability and trust within the network.

## Technical Architecture

Built entirely in Clarity smart contract language for the Stacks blockchain. The contract manages artist profiles, patron contributions, royalty calculations, and fund distributions without external dependencies.

Data structures include:
- Artist registry with profile metadata
- Contribution ledger tracking patron investments
- Royalty distribution queues
- Revenue history logs
- Patronage certificate records

## Security Model

- Artists control their own profiles and revenue submissions
- Patrons maintain withdrawal rights for their earned royalties
- Time-locked campaign periods prevent premature fund access
- Mathematical verification ensures accurate royalty calculations
- Contribution minimums prevent spam attacks

## Usage Workflow

1. Artist creates profile and launches funding campaign
2. Supporters browse artists and contribute STX
3. Campaign reaches target or time limit
4. Artist generates revenue and reports earnings
5. Smart contract calculates royalty splits
6. Patrons claim their distributed earnings
7. Cycle continues with new revenue submissions

## Development

Built using Clarinet development environment for Clarity smart contracts on Stacks blockchain.

### Prerequisites
- Clarinet CLI installed
- Node.js for testing framework
- Basic understanding of Clarity language

### Testing
```bash
clarinet check
clarinet test
```

## Economic Model

Royalty percentages determined by:
- Total contribution amount relative to campaign goal
- Number of patrons supporting the artist
- Artist-defined base royalty rate
- Duration of patronage relationship

The model incentivizes early support while maintaining fairness for later contributors.

## License

MIT License - See LICENSE file for details
