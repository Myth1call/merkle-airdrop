# merkle-airdrop

`merkle-airdrop` is a Foundry-based Solidity project that implements an ERC20 airdrop gated by:
- Merkle proof verification (whitelisted address + amount),
- EIP-712 signature verification (claim authorization by the recipient),
- replay protection via one-time claim mapping.

The repository includes contracts, deployment/interaction scripts, Merkle input/output generators, and tests with revert-path coverage.

## Project Overview

The core flow is:
1. A whitelist `(address, amount)` is converted to Merkle leaves.
2. The Merkle root is set in `Airdrop`.
3. User (or relayer) submits `claim(...)` with:
   - `account`,
   - `amount`,
   - `merkleProof`,
   - EIP-712 signature components `v/r/s`.
4. Contract verifies:
   - not claimed before,
   - signature matches `account`,
   - Merkle proof is valid.
5. ERC20 tokens are transferred to the claimant.

## Repository Structure

- `src/Airdrop.sol` - main airdrop contract (Merkle + EIP-712 + claim logic)
- `src/RoflToken.sol` - ERC20 token used for distribution
- `test/Airdrop.t.sol` - unit tests (success + revert scenarios)
- `script/DeployAirdrop.s.sol` - deploy token and airdrop, fund airdrop pool
- `script/Interact.s.sol` - claim interaction script for a deployed instance
- `script/GenerateInput.s.sol` - builds `script/target/input.json` whitelist payload
- `script/MakeMerkle.s.sol` - builds Merkle output/proofs from input JSON
- `script/target/` - generated Merkle input/output artifacts
- `foundry.toml` - Foundry config, remappings, and fs permissions

## Smart Contracts

### `Airdrop.sol`

Key behavior:
- stores immutable Merkle root and token address;
- validates EIP-712 typed data hash using `ECDSA.tryRecover`;
- verifies Merkle proof with `MerkleProof.verify`;
- tracks claimed addresses via `s_hasClaimed`;
- emits `Claim(account, amount)` on success.

Custom errors:
- `Airdrop_InvalidProof()`
- `Airdrop_AlreadyClaimed()`
- `Airdrop_InvalidSignature()`

Public getters:
- `getMessageHash(address account, uint256 amount)`
- `getMerkleRoot()`
- `getAirdropToken()`

### `RoflToken.sol`

ERC20 token (`ROFL`) used for airdrop distribution.

> Note: current `mint(address,uint256)` is public and unrestricted. This is acceptable for local/testing purposes, but production usage usually requires access control.

## Requirements

- [Foundry](https://book.getfoundry.sh/getting-started/installation)
- `git`
- `make` (optional)
- `python3` (optional, for local static file serving)
- `lcov` (optional, for `genhtml` reports)

## Setup

```bash
git clone <your-repo-url>
cd merkle-airdrop
forge install
forge build
```

If dependencies are already committed as submodules, initialize them:

```bash
git submodule update --init --recursive
```

## Build and Test

Build contracts:

```bash
forge build
```

Run all tests:

```bash
forge test
```

Run tests with verbose traces:

```bash
forge test -vvv
```

Run a single test file:

```bash
forge test --match-path test/Airdrop.t.sol
```

## Coverage

Terminal summary:

```bash
forge coverage
```

LCOV output:

```bash
forge coverage --report lcov
```

Generate HTML from LCOV:

```bash
genhtml lcov.info --output-directory coverage-html
```

Then open `coverage-html/index.html` via a local server/IDE extension.

## Deployment

`script/DeployAirdrop.s.sol` deploys:
1. `RoflToken`
2. `Airdrop` with preconfigured Merkle root
3. mints and transfers initial token pool to the airdrop contract

Local (Anvil) example:

```bash
anvil
```

In another terminal:

```bash
forge script script/DeployAirdrop.s.sol:DeployAirdrop \
  --rpc-url http://127.0.0.1:8545 \
  --private-key <PRIVATE_KEY> \
  --broadcast
```

## Claim Interaction

`script/Interact.s.sol` demonstrates claiming against the most recently deployed `Airdrop` on the active chain.

Example:

```bash
forge script script/Interact.s.sol:ClaimAirdrop \
  --rpc-url <RPC_URL> \
  --private-key <PRIVATE_KEY> \
  --broadcast
```

## Merkle Data Pipeline

The repo contains utility scripts to generate Merkle inputs and proofs.

1) Generate input JSON:

```bash
forge script script/GenerateInput.s.sol:GenerateInput
```

2) Generate Merkle output/proofs:

```bash
forge script script/MakeMerkle.s.sol:MerkleScript
```

Artifacts are written under `script/target/`.

## Security Notes

- Do not commit sensitive values (`.env`, private keys, secrets).
- Use test keys on local/dev chains only.
- Review signer domain/typed-data assumptions before production use.
- Consider ownership/mint restrictions for token contracts in production.

## Useful Commands

Format code:

```bash
forge fmt
```

Gas snapshots:

```bash
forge snapshot
```

Help:

```bash
forge --help
cast --help
anvil --help
```

## Roadmap Ideas

- Add integration tests for scripts (`DeployAirdrop`, `ClaimAirdrop`)
- Add negative tests around malformed signatures/proofs edge-cases
- Harden token mint permissions
- Add CI for `forge test`, `forge fmt --check`, and coverage gate
