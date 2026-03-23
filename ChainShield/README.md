# ChainShield ⚡🛡️

## What is ChainShield?

**ChainShield** is an AI-powered smart contract auditor for the Stacks ecosystem. It combines off-chain AI analysis with an on-chain Clarity contract that acts as a tamper-proof registry of audit submissions, findings, and reports — all secured by Bitcoin.

Developers submit their Clarity contracts, an approved AI agent analyses them for vulnerabilities, and the results (severity score, vuln breakdown, IPFS report link) are stored immutably on-chain.

---

## Features

- 📝 **On-chain audit registry** — every submitted contract and its findings are recorded on Stacks
- 🤖 **AI agent integration** — only approved AI auditor principals can submit reports
- 🔢 **Severity scoring** — 0–100 score with a breakdown of critical / high / medium / low findings
- 📦 **IPFS report storage** — full AI-generated reports stored off-chain via IPFS; CID anchored on-chain
- ⚡ **Dispute mechanism** — contract submitters can dispute findings; owner can resolve
- 🔗 **Bitcoin-secured** — every transaction settles on Bitcoin via Stacks PoX

---

## Contract Overview (`chainshield.clar`)

| Function | Access | Description |
|---|---|---|
| `shield-submit-contract` | Public | Submit a contract hash for auditing |
| `shield-submit-audit-report` | Approved auditor | Record AI audit results on-chain |
| `shield-raise-dispute` | Contract submitter | Dispute an audit finding |
| `shield-resolve-dispute` | Contract owner | Resolve an open dispute |
| `shield-add-auditor` | Contract owner | Whitelist an AI auditor agent |
| `shield-remove-auditor` | Contract owner | Remove an AI auditor agent |
| `shield-get-contract` | Read-only | Fetch a contract's registry entry |
| `shield-get-audit-report` | Read-only | Fetch the audit report for a contract |
| `shield-get-severity-score` | Read-only | Get the severity score for a contract |
| `shield-get-dispute` | Read-only | Fetch dispute details |
| `shield-get-total-contracts` | Read-only | Total contracts submitted |
| `shield-get-total-audits` | Read-only | Total audits completed |

---

## How It Works

```
Developer                AI Agent (ChainShield Backend)       Stacks Blockchain
    |                             |                                   |
    |-- shield-submit-contract() ->|                                  |
    |                             |-- Analyse contract off-chain      |
    |                             |-- Generate report + IPFS upload   |
    |                             |-- shield-submit-audit-report() -->|
    |                             |                                   |-- Store on-chain
    |<-- Audit result (on-chain) -|-----------------------------------|
    |
    | (optional) shield-raise-dispute() if findings are contested
```

---

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) — Stacks smart contract development tool
- [Hiro Web Wallet](https://wallet.hiro.so/) — for testnet deployment
- STX Testnet tokens — from the [Stacks faucet](https://explorer.hiro.so/sandbox/faucet?chain=testnet)

### Local Development

```bash
# Clone the repo
git clone https://github.com/AmyPRE/chainshield
cd chainshield

# Create a new Clarinet project
clarinet new chainshield && cd chainshield

# Copy the contract
cp ../chainshield.clar contracts/chainshield.clar

# Run the Clarinet console
clarinet console
```

### Interacting in the Clarinet Console

```clarity
;; Submit a contract for audit
(contract-call? .chainshield shield-submit-contract "my-defi-contract" 0x<sha256-hash>)

;; Add an AI auditor agent (owner only)
(contract-call? .chainshield shield-add-auditor 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)

;; Submit an audit report (approved auditor only)
(contract-call? .chainshield shield-submit-audit-report u0 u72 u5 u1 u2 u1 u1 "ipfs://QmXyz...")

;; Read the audit result
(contract-call? .chainshield shield-get-audit-report u0)
```

### Deploy to Testnet

```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

---

## Audit Severity Scale

| Score Range | Level | Meaning |
|---|---|---|
| 0 | ✅ Clean | No vulnerabilities found |
| 1–25 | 🟡 Low | Minor issues, low risk |
| 26–50 | 🟠 Medium | Moderate risk, should be fixed |
| 51–75 | 🔴 High | Serious vulnerabilities present |
| 76–100 | 🚨 Critical | Exploit-ready, do not deploy |

---

## Project Structure

```
chainshield/
├── contracts/
│   └── chainshield.clar        # Core audit registry contract
├── tests/
│   └── chainshield_test.ts     # Clarinet unit tests
├── settings/
│   └── Devnet.toml
├── Clarinet.toml
└── README.md
```

---

## Roadmap

- [ ] AI backend service (Node.js + Claude API) for off-chain analysis
- [ ] Frontend dashboard (React + Stacks.js) to browse audits
- [ ] SIP-009 NFT badge for audited contracts
- [ ] sBTC payment integration for audit fees
- [ ] Multi-auditor consensus (require 2-of-3 agents to agree)

---

## Contributing

Pull requests are welcome. For major changes, please open an issue first to discuss what you'd like to change.